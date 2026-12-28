shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Ground telegraphs, shockwave rings and magic circles on a single quad.
uniform vec4 color : source_color = vec4(1.0, 0.3, 0.1, 1.0);
uniform float progress = 1.0;   // telegraph fill 0..1, or ring radius 0..1
uniform float alpha = 1.0;
uniform int mode = 0;           // 0 telegraph, 1 shockwave, 2 rune circle, 3 telegraphed lane
uniform vec2 size = vec2(1.0, 1.0);  // half width and length of a lane in metres
uniform float arc_cos = -1.0;   // cone half-angle (cos) for frontal attacks

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = 0.0;
	float edge = 1.0 - smoothstep(0.985, 1.0, r);
	if (mode == 0) {
		float rim = smoothstep(0.93, 0.97, r) * edge;
		float fill = (1.0 - smoothstep(progress - 0.02, progress, r)) * 0.42;
		a = (rim + fill + 0.12) * edge;
		if (arc_cos > -0.99) {
			float c = p.y / max(r, 0.001);
			a *= smoothstep(arc_cos - 0.02, arc_cos, c);
		}
	} else if (mode == 1) {
		float w = 0.22 * (1.0 - progress) + 0.03;
		a = smoothstep(progress - w, progress, r) * (1.0 - smoothstep(progress, progress + 0.02, r)) * edge;
	} else if (mode == 3) {
		vec2 d = (1.0 - abs(p)) * size;               // metres to the edges
		float rim = 1.0 - smoothstep(0.1, 0.18, min(d.x, d.y));
		float fill = (1.0 - smoothstep(progress - 0.01, progress, UV.y)) * 0.42;
		a = rim + fill + 0.12;
	} else {
		float ang = atan(p.y, p.x) + TIME * 0.4;
		a = smoothstep(0.90, 0.93, r) * edge + smoothstep(0.62, 0.64, r) * (1.0 - smoothstep(0.65, 0.67, r));
		a += step(0.5, fract(ang * 12.0 / 6.28318)) * smoothstep(0.68, 0.70, r) * (1.0 - smoothstep(0.86, 0.88, r)) * 0.5;
		a += (1.0 - r) * 0.25 * edge;
	}
	ALBEDO = color.rgb;
	ALPHA = clamp(a * alpha * color.a, 0.0, 1.0);
}
