shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Blades and flowers: lit like the ground they stand on, and moved by the wind.
uniform vec3 tint : source_color = vec3(1.0);
uniform float sway = 0.09;

varying vec3 v_col;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float up = VERTEX.y * VERTEX.y * 6.0;
	VERTEX.x += up * sway * (sin(TIME * 1.7 + w.x * 0.6 + w.z * 0.35) + 0.5 * sin(TIME * 3.9 + w.z * 1.7));
	VERTEX.z += up * sway * 0.6 * cos(TIME * 1.3 + w.x * 0.45);
	NORMAL = vec3(0.0, 1.0, 0.0);
	v_col = pow(COLOR.rgb, vec3(2.2)) * (2.2 + 2.6 * VERTEX.y);
}

void fragment() {
	ALBEDO = v_col * tint;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
