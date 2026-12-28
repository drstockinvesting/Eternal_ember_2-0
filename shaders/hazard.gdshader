shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// One quad over a whole room for every room-wide hazard (data/hazards.gd names the modes).
uniform int mode = 0;            // 0 fire 1 poison 2 lightning 3 shadow 4 frost 5 blood 6 hands 7 water
uniform vec4 color : source_color = vec4(1.0);
uniform vec2 size = vec2(20.0);  // metres
uniform float power = 1.0;       // fades the hazard in and out
uniform vec4 spots[8];           // safe circles: x, z from the room's corner, radius
uniform int spot_count = 0;
uniform int pattern = 0;         // fire: which vents are next (RoomHazard.vent_on has the same rule)
uniform float warn = 0.0;
uniform float hot = 0.0;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { return n(p) * 0.55 + n(p * 2.1 + 7.3) * 0.3 + n(p * 4.3 + 3.1) * 0.15; }

void fragment() {
	vec2 p = UV * size;
	float border = smoothstep(0.0, 1.2, min(min(p.x, p.y), min(size.x - p.x, size.y - p.y)));
	float safe = 0.0;
	float rim = 0.0;
	for (int i = 0; i < spot_count; i++) {
		float d = distance(p, spots[i].xy) - spots[i].z;
		safe = max(safe, 1.0 - smoothstep(-0.7, 0.25, d));
		rim = max(rim, 1.0 - smoothstep(0.0, 0.16, abs(d)));
	}
	vec3 c = color.rgb;
	float a = 0.0;
	if (mode == 0) {
		ivec2 cell = ivec2(floor(p / 4.0));
		int k = pattern < 2 ? cell.x : (pattern < 4 ? cell.y : cell.x + cell.y);
		float on = (k + pattern) % 2 == 0 ? 1.0 : 0.0;
		vec2 q = fract(p / 4.0) - 0.5;
		float r = length(q) * 2.0;
		float slots = step(0.5, fract(r * 5.0)) * (1.0 - step(0.62, r));
		float glow = 0.6 + 0.4 * n(p * 2.0 + TIME);
		a = slots * 0.35 * glow + (1.0 - smoothstep(0.5, 0.95, r)) * 0.12;
		a += on * warn * ((1.0 - smoothstep(warn * 0.9 - 0.05, warn * 0.9 + 0.02, r)) * 0.4 + (smoothstep(0.82, 0.88, r) - smoothstep(0.9, 0.95, r)) * 0.9);
		a += on * hot * (1.0 - smoothstep(0.6, 1.0, r)) * 0.85;
		c = mix(c, vec3(1.0, 0.85, 0.45), on * hot * (1.0 - r));
		border = 1.0;
	} else if (mode == 1) {
		float f = fbm(p * 0.35 + vec2(TIME * 0.12, -TIME * 0.09));
		a = mix(0.28 + 0.5 * f, 0.0, safe) ;
		c *= 0.35 + 0.8 * f;
		c = mix(c, vec3(0.85, 1.0, 0.9), rim * 0.8);
		a = max(a, rim * 0.6);
	} else if (mode == 2) {
		float t = floor(TIME * 9.0);
		float l = abs(fbm(p * 0.6 + h(vec2(t, 1.0)) * 40.0) - 0.5);
		a = 0.1 + (1.0 - smoothstep(0.0, 0.018, l)) * step(0.55, h(vec2(t, 4.0))) * 0.8;
	} else if (mode == 3) {
		float f = fbm(p * 0.5 + vec2(-TIME * 0.15, TIME * 0.1));
		a = (0.86 + 0.12 * f) * (1.0 - safe);
		c = mix(vec3(0.004, 0.002, 0.012), c * 0.35, smoothstep(0.55, 0.85, f) * 0.5);
		float lit = max(safe * 0.14, rim * (1.0 - step(0.99, safe)) * 0.55);       // warm ground marks how far the torches reach
		c = mix(c, vec3(1.0, 0.66, 0.3), lit / max(a + lit, 0.001));
		a = max(a, lit);
	} else if (mode == 4) {
		float f = fbm(p * 0.7);
		float crack = 1.0 - smoothstep(0.0, 0.03, abs(fbm(p * 1.4 + 9.0) - 0.5));
		a = 0.18 + 0.35 * f + crack * 0.4;
		c = mix(c * 0.7, vec3(0.95, 1.0, 1.0), crack);
	} else if (mode == 5) {
		float vein = 1.0 - smoothstep(0.0, 0.05, abs(fbm(p * 0.8) - 0.5));
		float beat = 0.55 + 0.45 * pow(abs(sin(TIME * 1.7)), 6.0);
		a = 0.22 + vein * 0.7 * beat;
		c *= 0.35 + vein * beat;
	} else if (mode == 6) {
		float f = fbm(p * 0.9);
		a = smoothstep(0.35, 0.75, f) * 0.7;
		c *= 0.22 + 0.25 * n(p * 5.0);
	} else {
		float w = fbm(p * 0.6 + vec2(TIME * 0.25, TIME * 0.17)) + fbm(p * 0.9 - vec2(TIME * 0.2, TIME * 0.28));
		float crest = 1.0 - smoothstep(0.0, 0.05, abs(w - 1.0));
		a = 0.6 + crest * 0.25;
		c = mix(c * 0.4, vec3(0.75, 0.95, 1.0), crest * 0.5);
		border = 1.0;
	}
	ALBEDO = c;
	ALPHA = clamp(a * border * power, 0.0, 1.0);
}
