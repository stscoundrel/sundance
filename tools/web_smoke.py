"""Rides into every town of the web build in a real browser, one fresh page each, and
fails on what the desktop suite can't see: a town that never comes up in WebGL, one
over the video memory budget, a script error in the browser's console, or a game that
stops drawing once the stranger is in town. And once in the whole ride, a page that
can't keep what he's told: user:// lives in the browser's IndexedDB there, and the first
hint he's given (hints.json) has to reach it. Not every town gives one in its first
seconds (the funeral opens in the coffin), so one town's proof does for all.

    godot --headless --path . --export-release "Web" build/web/index.html
    tools/.venv/bin/python tools/web_smoke.py                  # every town
    tools/.venv/bin/python tools/web_smoke.py funeral train    # some of them

Needs Playwright and its Chromium (tools/web-requirements.txt, then
`tools/.venv/bin/python -m playwright install chromium-headless-shell`). Headless
Chromium draws WebGL in software (SwiftShader), so its frame rate says nothing about a
player's: frames are only checked to be coming, not counted against 60.
"""

import functools
import http.server
import json
import re
import sys
import threading
import time
from pathlib import Path

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parent.parent
BUILD = ROOT / "build" / "web"
BUDGET_MB = 2000      # the same per-town budget as tests/test_ride.gd
UP_LIMIT_S = 300      # software WebGL is slow to take 1.7 GB of sprites
RUN_S = 10            # how long the stranger stands in town once he's in
TOWN_UP = re.compile(r"Town up: (\w+) on .*?([\d.]+) MB of video memory in all, built in (\d+) ms")


def towns() -> list[str]:
    levels = json.loads((ROOT / "data" / "levels.json").read_text())["levels"]
    return [l["id"] for l in levels if not l.get("hidden", False)]


def serve() -> http.server.ThreadingHTTPServer:
    handler = functools.partial(_QuietHandler, directory=str(BUILD))
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    return srv


class _QuietHandler(http.server.SimpleHTTPRequestHandler):
    extensions_map = {**http.server.SimpleHTTPRequestHandler.extensions_map, ".wasm": "application/wasm"}

    def log_message(self, *args):
        pass


KEPT = """() => new Promise(r => { const q = indexedDB.open('/userfs');
    q.onerror = () => r(false);
    q.onsuccess = () => { const db = q.result;
      if (!db.objectStoreNames.contains('FILE_DATA')) return r(false);
      const k = db.transaction('FILE_DATA').objectStore('FILE_DATA').getAllKeys();
      k.onsuccess = () => r(k.result.some(s => String(s).endsWith('/app_userdata/Sundance/hints.json'))); }; })"""


def ride(browser, base: str, town: str) -> tuple[list[str], bool]:
    """One town in a fresh page: what went wrong (nothing, if all's well), and whether
    the hints file reached IndexedDB."""
    fails: list[str] = []
    errors: list[str] = []
    up: dict = {}
    ctx = browser.new_context(viewport={"width": 1280, "height": 720})
    page = ctx.new_page()

    # The page's Godot config carries the command line: the same --level and
    # --skip-title the desktop game takes, after the "--" that marks them as the game's.
    args = json.dumps(["--", f"--level={town}", "--skip-title"])

    def with_args(route):
        body = route.fetch().text().replace('"args":[]', f'"args":{args}', 1)
        route.fulfill(body=body, content_type="text/html")

    page.route("**/index.html", with_args)

    def on_console(msg):
        text = msg.text
        m = TOWN_UP.search(text)
        if m:
            up.update(town=m[1], mb=float(m[2]), ms=int(m[3]))
        if msg.type == "error" or "SCRIPT ERROR" in text or text.startswith("ERROR:"):
            errors.append(text.splitlines()[0][:300])

    page.on("console", on_console)
    page.on("pageerror", lambda e: errors.append(f"page error: {e}"))
    kept = False

    t0 = time.monotonic()
    page.goto(f"{base}/index.html")
    while not up and time.monotonic() - t0 < UP_LIMIT_S and not errors:
        page.wait_for_timeout(500)
    if not up:
        fails.append(f"never came up in {UP_LIMIT_S} s")
    else:
        if up["town"] != town:
            fails.append(f"asked for {town}, got {up['town']}")
        if up["mb"] > BUDGET_MB:
            fails.append(f"{up['mb']:.0f} MB of video memory, over the {BUDGET_MB} MB budget")
        # He's in town: the frames should keep coming for a while.
        frames = page.evaluate(
            """ms => new Promise(r => { let n = 0; const t = performance.now();
                const f = () => { n++; performance.now() - t < ms ? requestAnimationFrame(f) : r(n); };
                requestAnimationFrame(f); })""",
            RUN_S * 1000,
        )
        if frames < RUN_S * 2:   # even software WebGL manages a few a second
            fails.append(f"only {frames} frames in {RUN_S} s")
        kept = page.evaluate(KEPT)
    fails += [f"console: {e}" for e in errors]
    took = time.monotonic() - t0
    if up:
        print(f"  {town}: up in {up['ms']} ms (page {took:.0f} s), {up['mb']:.0f} MB of video memory")
    ctx.close()
    return fails, kept


def main() -> int:
    if not (BUILD / "index.pck").exists():
        print(f"No web build in {BUILD}: export the Web preset first.")
        return 2
    want = sys.argv[1:] or towns()
    srv = serve()
    base = f"http://127.0.0.1:{srv.server_address[1]}"
    failed: dict[str, list[str]] = {}
    kept_any = False
    with sync_playwright() as p:
        browser = p.chromium.launch(args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
        for town in want:
            print(f"Riding into {town}...", flush=True)
            fails, kept = ride(browser, base, town)
            kept_any = kept_any or kept
            if fails:
                failed[town] = fails
                for f in fails:
                    print(f"FAIL: {town}: {f}")
        browser.close()
    srv.shutdown()
    if not kept_any:
        print("FAIL: no town got hints.json into the browser's IndexedDB: user:// isn't kept")
        failed["user://"] = ["not kept"]
    if failed:
        print(f"web smoke test: FAILED ({', '.join(failed)})")
        return 1
    print(f"web smoke test: OK ({len(want)} towns)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
