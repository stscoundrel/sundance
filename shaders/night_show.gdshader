shader_type canvas_item;
render_mode blend_mul, unshaded;

// The night over the town (Night): one rectangle over the view, multiplied into
// everything beneath it, its colour looked up for each of the art's pixels in the
// light map (worked out there once a world pixel: see night.gdshader).

uniform sampler2D lightmap : filter_nearest, repeat_disable;
uniform vec2 origin = vec2(0.0);   // the light map's corner in the town (world px, whole)
uniform vec2 size = vec2(1.0);     // and how big it is

varying vec2 wpos;

void vertex() {
	wpos = VERTEX;   // (drawn at the world's origin: its vertices are where they are in the town)
}

void fragment() {
	vec2 px = floor(wpos);   // the art's pixel this is
	COLOR = vec4(texture(lightmap, (px - origin + 0.5) / size).rgb, 1.0);
}
