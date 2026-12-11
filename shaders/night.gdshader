shader_type canvas_item;
render_mode unshaded;

// The night over the town (Night): everything in the world under it is multiplied
// by the moonlight, a cold blue, except where a lantern, a torch, a fire or a muzzle
// flash throws its warm pool. The pools are ellipses on the ground, as wide again as
// they are deep (the ground is drawn at 2:1), and they come in a few hard steps,
// dithered at the edges on the art's own pixels (a world pixel each), the way the
// old games drew a light: not a smooth glow. A lamp behind a building (further up the
// town than the building's middle, by the buildings' map) doesn't light it. A light
// up off the ground (a lantern on its post or a porch, one in a man's hand, the
// flames) lights the air up to its height as it does the ground under it, so the
// post, the lantern and whoever stands by it catch it, not only the dirt. As the
// dawn comes up the blue goes grey-pink and then to nothing at all. A lantern's pool
// is even, falling off only toward its edge; a torch's is white-hot round the flame
// and thins out into a long weak tail (shapes[i] 1: see Night.falloff).
//
// It's worked out once for each of the art's pixels, into a picture the size of the
// view (Night's light map: a SubViewport of world pixels, `origin` its corner in the
// town), and the night over the town (night_show.gdshader) multiplies that in: a
// world pixel is three screen pixels across or more, and the light's the same all
// over it, so working it out for each screen pixel was the same sum many times.

const int MAX_LIGHTS = 48;
const float STEPS = 4.0;
uniform vec4 lights[MAX_LIGHTS];   // x, y in the world, radius (px across the ground), strength
uniform vec3 tints[MAX_LIGHTS];    // the colour of each
uniform float heights[MAX_LIGHTS]; // and how high it hangs (px up the screen from its spot on the ground)
uniform float shapes[MAX_LIGHTS];  // 0 an even pool (a lantern, a fire), 1 a hot core and a thin tail (a torch), 2 from the sky (a rocket's: even, and over the buildings)
uniform int count = 0;
uniform float dark = 1.0;          // 1 the dead of night .. 0 day
uniform vec3 moon = vec3(0.30, 0.36, 0.56);
uniform vec3 dawn = vec3(0.86, 0.66, 0.64);
// Where the buildings stand: each pixel the y of its building's middle, 0 none.
uniform sampler2D occ : filter_nearest, repeat_disable;
uniform bool occ_on = false;
uniform vec2 occ_origin = vec2(0.0);
uniform float occ_scale = 0.5;
uniform vec2 occ_size = vec2(1.0);
uniform vec2 origin = vec2(0.0);   // the light map's corner in the town (world px, whole)

varying vec2 wpos;

void vertex() {
	wpos = VERTEX + origin;   // (a pixel of the light map is a pixel of the town)
}

// An ordered dither, 4x4: where the steps of a pool break up into each other.
float bayer(vec2 px) {
	int x = int(mod(px.x, 4.0));
	int y = int(mod(px.y, 4.0));
	int i = x + y * 4;
	const float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

void fragment() {
	vec2 px = floor(wpos);   // the art's pixel this is
	float front = 0.0;
	if (occ_on) {
		vec2 uv = ((px - occ_origin) * occ_scale + 0.5) / occ_size;
		if (uv.x >= 0.0 && uv.y >= 0.0 && uv.x <= 1.0 && uv.y <= 1.0) {
			front = texture(occ, uv).r;
		}
	}
	float dither = bayer(px);
	vec3 lit = vec3(0.0);
	for (int i = 0; i < MAX_LIGHTS; i++) {
		if (i >= count) {
			break;
		}
		if (front > 0.0 && lights[i].y < front && shapes[i] < 1.5) {
			continue;   // a building between the lamp and the eye (not the rocket's: it's over them all)
		}
		vec2 rel = px + 0.5 - lights[i].xy;
		if (rel.y < 0.0) {
			rel.y = min(0.0, rel.y + heights[i]);   // (up the post to the lantern: as lit as the ground under it)
		}
		vec2 d = rel * vec2(1.0, 2.0);
		float t = length(d) / lights[i].z;
		float f;
		if (shapes[i] > 0.5 && shapes[i] < 1.5) {   // (the same curve as Night.falloff)
			f = max(1.3 * (1.0 - smoothstep(0.05, 0.5, t)), 0.3 * (1.0 - smoothstep(0.35, 1.0, t)));
		} else {
			f = 1.0 - smoothstep(0.3, 1.0, t);
		}
		f *= lights[i].w;
		f = floor(f * STEPS + dither) / STEPS;
		lit = max(lit, tints[i] * f);
	}
	vec3 sky = mix(dawn, moon, smoothstep(0.25, 1.0, dark));
	vec3 night = min(sky + lit, vec3(1.25));
	COLOR = vec4(mix(vec3(1.0), night, dark), 1.0);
}
