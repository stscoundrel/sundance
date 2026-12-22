shader_type canvas_item;

// A character hidden behind a building, drawn as a flat tinted silhouette on top.
uniform vec4 tint : source_color = vec4(1.0, 0.35, 0.25, 0.5);
// After dark, how much of it shows: 0 none .. 1 all (Actor._sync_ghost). The node's own
// modulate can't do it: the colour written below takes its place.
uniform float fade = 1.0;

void fragment() {
	float a = texture(TEXTURE, UV).a;
	COLOR = vec4(tint.rgb, tint.a * fade * step(0.5, a));   // the body only, not the shadow
}
