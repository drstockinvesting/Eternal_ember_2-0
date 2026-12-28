shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.5, 0.15, 1.0);
uniform float barrier = 0.0;   // 1 = wide wall of fire (sealed doors)
uniform float cold = 0.0;      // 1 = no orange in it: the flame is its own colour, paler at the heart

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	if (barrier < 0.5) { // Y-billboard
		vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
		mat4 m = mat4(vec4(right, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(normalize(cross(right, vec3(0.0, 1.0, 0.0))), 0.0), MODEL_MATRIX[3]);
		m[0] *= length(MODEL_MATRIX[0]); m[1] *= length(MODEL_MATRIX[1]);
		MODELVIEW_MATRIX = VIEW_MATRIX * m;
	}
}
void fragment() {
	float y = 1.0 - UV.y;
	float a;
	if (barrier > 0.5) {
		float f = n(vec2(UV.x * 14.0, y * 5.0 - TIME * 2.4)) * 0.6 + n(vec2(UV.x * 30.0, y * 10.0 - TIME * 4.0)) * 0.4;
		a = smoothstep(y * 0.95, y * 0.95 + 0.35, f + 0.12) * (1.0 - y);
	} else {
		float f = n(vec2(UV.x * 4.0, y * 3.0 - TIME * 3.0) + MODEL_MATRIX[3].xz) * 0.35;
		float w = (0.5 - abs(UV.x - 0.5 + (f - 0.17) * y * 0.8)) * 2.0;
		a = smoothstep(0.35 + y * 0.6, 0.75 + y * 0.6, w + f) * smoothstep(0.0, 0.08, y);
	}
	vec3 warm = mix(color.rgb, vec3(1.0, 0.62, 0.22), clamp(a - y * 1.1, 0.0, 1.0) * (1.0 - barrier)) * vec3(1.0, 0.72, 0.5);
	ALBEDO = mix(warm, mix(color.rgb, vec3(1.0), clamp(a - y * 1.3, 0.0, 1.0) * 0.45) * 0.85, cold);
	ALPHA = clamp(a, 0.0, 1.0) * color.a * (1.0 - barrier * 0.4);
}
