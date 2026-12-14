"""The README's back cover: a 90s game box's back, made from the real game.

Takes a screenshot in each town (tools/cover_shot.gd, the game in a 960x540 window,
staged with its own debug flags), the stare-down's eyes, and lays them out under the
title on a dark, sun-warmed board: the big one straight, the rest as photos tacked
on askew, a few lines of blurb. Saved as a JPEG small enough for a phone on a slow
line (the weight is printed; keep it under ~400 KB: quality 74 does it, with six shots).

The moments come out different each run (the shots are taken on the wall clock, the
fights go how they go): look at the result before keeping it, and run again, or
retake one shot, till it's a good one.

    tools/.venv/bin/python tools/back_cover.py                  # shoot all, compose
    tools/.venv/bin/python tools/back_cover.py --shots DIR      # keep the shots there
    tools/.venv/bin/python tools/back_cover.py --shots DIR --reuse          # compose only
    tools/.venv/bin/python tools/back_cover.py --shots DIR --retake cruz_verde
"""

import argparse
import math
import os
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "docs", "back-cover.jpg")
GODOT = os.environ.get("GODOT", "godot")

# name, caption, the game's flags for it (after --skip-title)
SHOTS = [
    ("san_miguel", "San Miguel", ["--level=san_miguel", "--at=31,39.5", "--bot", "--shot-time=7"]),
    ("cruz_verde", "Cruz Verde", ["--level=cruz_verde", "--at=31,31.5", "--bot", "--shot-time=22"]),
    ("train", "Paso Esperanza", ["--level=train", "--bot", "--shot-time=30"]),
    ("silencio", "Silencio", ["--level=silencio", "--at=34,40", "--shot-time=3.5"]),
    ("puente", "Puente de Plata", ["--level=puente", "--at=31,44", "--blow=3", "--shot-time=3.12"]),   # (the bridge going up)
    ("funeral", "A Good Man Never Dies", ["--level=funeral", "--shot-time=12"]),
    ("eyes", "", ["--level=cruz_verde", "--alert", "--shot-time=1.8"]),
]

BLURB = [
    "A hanging at noon, a fort asleep, a train full of rifles, a snowbound truce, "
    "a bridge to blow while the company dances, and your own funeral.",
    "Go quiet with the knife, or go loud and live with it.",
    "Colts and coach guns, a Winchester, a Sharps: each one loads the way it did.",
    "Every sprite, every sound and every note of the score is made by code.",
]

W, H = 1600, 1590
BOARD = (30, 21, 16)
CREAM = (238, 222, 190)
SAND = (214, 168, 96)
RUST = (200, 60, 30)
GOLD = (236, 196, 88)


def font(size, bold=True):
    """Rockwell, the title's own face (macOS); the default face elsewhere."""
    path = "/System/Library/Fonts/Supplemental/Rockwell.ttc"
    for idx in range(6):
        try:
            f = ImageFont.truetype(path, size, index=idx)
        except Exception:
            break
        name = " ".join(f.getname())
        if ("Bold" in name) == bold and "Italic" not in name:
            return f
    return ImageFont.load_default(size)


def shoot(name, flags, shots):
    out = os.path.join(shots, name + ".png")
    cmd = [GODOT, "--path", ROOT, "-s", "tools/cover_shot.gd", "--", "--skip-title", *flags, "--shot=" + out]
    print("shooting", name, file=sys.stderr)
    subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
    if not os.path.exists(out):
        sys.exit("no shot came out for %s (%s)" % (name, " ".join(cmd)))


def title(text, size):
    """SUNDANCE as the title card has it: sun-gold to rust, a dark drop shadow."""
    f = font(size)
    tmp = Image.new("L", (int(size * len(text)), int(size * 1.6)), 0)
    d = ImageDraw.Draw(tmp)
    d.fontmode = "1"
    d.text((10, 10), text, font=f, fill=255)
    mask = np.array(tmp.crop(tmp.getbbox())) > 128
    h, w = mask.shape
    sd = max(3, size // 24)
    out = np.zeros((h + 3 * sd, w + 3 * sd, 4), np.uint8)
    grad = np.linspace(0, 1, h)[:, None, None]
    col = np.array(GOLD) * (1 - grad) + np.array(RUST) * grad
    col = np.broadcast_to(col, (h, w, 3)).astype(np.uint8)
    out[2 * sd:2 * sd + h, 2 * sd:2 * sd + w][mask] = (70, 14, 10, 255)
    region = out[sd // 2:sd // 2 + h, sd // 2:sd // 2 + w]
    region[mask] = np.dstack([col, np.full((h, w), 255, np.uint8)])[mask]
    return Image.fromarray(out, "RGBA")


def board():
    """Dark wood-brown, a warm glow of sun from the top, grain, darker edges."""
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    glow = np.exp(-(((xx - W / 2) / (W * 0.55)) ** 2 + ((yy - 60) / (H * 0.45)) ** 2))
    edge = np.clip(1.0 - 0.55 * (((xx - W / 2) / (W / 2)) ** 2 * 0.5 + ((yy - H / 2) / (H / 2)) ** 2 * 0.5), 0, 1)
    rng = np.random.default_rng(1)
    grain = rng.normal(0, 4.0, (H, W))
    base = np.array(BOARD, np.float32)
    warm = np.array([92, 52, 28], np.float32)
    img = base[None, None] * edge[..., None] + warm[None, None] * glow[..., None] * 0.9 + grain[..., None]
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB")


def photo(img, caption, width, angle):
    """A print tacked on askew: a cream border, wider at the foot for its caption."""
    img = img.convert("RGB").resize((width, width * img.height // img.width), Image.LANCZOS)
    b, foot = 10, 34
    card = Image.new("RGB", (img.width + 2 * b, img.height + b + foot), (236, 228, 210))
    card.paste(img, (b, b))
    d = ImageDraw.Draw(card)
    f = font(20, bold=False)
    d.text((card.width // 2, img.height + b + foot // 2), caption.upper(), font=f, fill=(60, 44, 34), anchor="mm")
    card = card.convert("RGBA").rotate(angle, resample=Image.BICUBIC, expand=True)
    shadow = Image.new("RGBA", card.size, (0, 0, 0, 0))
    shadow.paste((0, 0, 0, 150), mask=card.split()[3])
    shadow = shadow.filter(ImageFilter.GaussianBlur(6))
    out = Image.new("RGBA", (card.width + 12, card.height + 12), (0, 0, 0, 0))
    out.alpha_composite(shadow, (10, 10))
    out.alpha_composite(card, (0, 0))
    return out


def eyes_band(img):
    """The stare-down's letterboxed eyes, cut out of their black and set across the
    board edge to edge, black bars and all."""
    a = np.array(img.convert("RGB")).astype(int)
    rows = np.where(a.sum(axis=2).max(axis=1) > 60)[0]
    cols = np.where(a.sum(axis=2).max(axis=0) > 60)[0]
    eyes = img.convert("RGB").crop((cols[0], rows[0], cols[-1] + 1, rows[-1] + 1))
    band = Image.new("RGB", (W, eyes.height + 24), (8, 6, 5))
    band.paste(eyes, ((W - eyes.width) // 2, 12))
    return band


def wrap(d, text, f, width):
    lines, line = [], ""
    for word in text.split():
        t = (line + " " + word).strip()
        if d.textlength(t, font=f) <= width:
            line = t
        else:
            lines.append(line)
            line = word
    lines.append(line)
    return lines


def compose(shots):
    im = {n: Image.open(os.path.join(shots, n + ".png")) for n, _, _ in SHOTS}
    cap = {n: c for n, c, _ in SHOTS}
    out = board().convert("RGBA")
    d = ImageDraw.Draw(out)

    t = title("SUNDANCE", 120)
    out.alpha_composite(t, ((W - t.width) // 2, 34))
    y = 34 + t.height + 8
    d.text((W // 2, y + 18), "ONE STRANGER.  FIVE TOWNS.  WHOEVER PAYS.", font=font(30), fill=CREAM, anchor="mm")
    y += 54

    band = eyes_band(im["eyes"])
    out.paste(band, (0, y))
    y += band.height + 34

    # the big one, straight, with a thin cream rule round it
    main = im["san_miguel"].convert("RGB")
    mx = 48
    d.rectangle((mx - 4, y - 4, mx + main.width + 3, y + main.height + 3), fill=(236, 228, 210))
    out.paste(main, (mx, y))
    d.text((mx + 12, y + main.height + 14), cap["san_miguel"].upper(), font=font(20, bold=False), fill=SAND)

    # down the right: two prints, the second over the first's foot a little
    px = mx + main.width + 40
    for i, (n, angle) in enumerate([("cruz_verde", 3.0), ("train", -2.5)]):
        p = photo(im[n], cap[n], 440, angle)
        out.alpha_composite(p, (px + (14 if i else 0), y - 22 + i * 312))

    # along the foot: three more, and the blurb under them in two columns
    y2 = y + main.height + 56
    tallest = 0
    for i, (n, angle) in enumerate([("silencio", -2.0), ("puente", 1.5), ("funeral", 2.5)]):
        p = photo(im[n], cap[n], 440, angle)
        out.alpha_composite(p, (mx - 8 + i * 510, y2 + (10 if i == 1 else 0)))
        tallest = max(tallest, p.height + (10 if i == 1 else 0))
    fb = font(22, bold=False)
    bw = (W - 2 * mx - 40) // 2
    top = y2 + tallest + 26
    for k in range(0, len(BLURB), 2):   # (a row as deep as its longer item)
        pair = [wrap(d, line, fb, bw - 24) for line in BLURB[k:k + 2]]
        for j, rows in enumerate(pair):
            bx = mx + j * (bw + 40)
            d.text((bx, top), "•", font=fb, fill=GOLD)
            for i, row in enumerate(rows):
                d.text((bx + 24, top + i * 28), row, font=fb, fill=CREAM)
        top += max(len(rows) for rows in pair) * 28 + 16

    foot = "AN ISOMETRIC SPAGHETTI-WESTERN STEALTH SHOOTER  •  WINDOWS  •  MACOS  •  LINUX"
    d.text((W // 2, H - 36), foot, font=font(20), fill=SAND, anchor="mm")
    return out.convert("RGB")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--shots", help="where the screenshots go (kept); a temporary folder if not given")
    ap.add_argument("--reuse", action="store_true", help="compose from the shots already there")
    ap.add_argument("--retake", nargs="*", default=[], help="retake only these shots (by name)")
    ap.add_argument("--out", default=OUT)
    args = ap.parse_args()
    shots = args.shots or tempfile.mkdtemp(prefix="sundance-cover-")
    os.makedirs(shots, exist_ok=True)
    for name, _, flags in SHOTS:
        have = os.path.exists(os.path.join(shots, name + ".png"))
        if args.retake:
            if name in args.retake:
                shoot(name, flags, shots)
        elif not (args.reuse and have):
            shoot(name, flags, shots)
    img = compose(shots)
    os.makedirs(os.path.dirname(args.out), exist_ok=True)
    img.save(args.out, "JPEG", quality=74, optimize=True, progressive=True, subsampling="4:2:0")
    print("%s: %dx%d, %d KB" % (os.path.relpath(args.out, ROOT), img.width, img.height,
                                os.path.getsize(args.out) // 1024))


if __name__ == "__main__":
    main()
