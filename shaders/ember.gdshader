shader_type spatial;
render_mode unshaded, cull_back;
// The Ember before anyone had a name for it: a coal that breathes. `life` runs from 0 (a sulk in the rock) to 1 (awake).
uniform float life = 0.0;

varying vec3 v_p;

void vertex() { v_p = VERTEX; }

void fragment() {
	float veins = sin(v_p.y * 31.0 + TIME * 2.0 + sin(v_p.x * 40.0)) * sin(v_p.x * 27.0 - TIME * 1.3 + v_p.z * 22.0);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float beat = 0.85 + 0.15 * sin(TIME * mix(1.6, 5.0, life));
	vec3 deep = vec3(0.75, 0.1, 0.015);
	vec3 hot = vec3(1.0, 0.62, 0.2);
	vec3 c = mix(deep, hot, clamp(0.35 + 0.5 * veins + 0.6 * life, 0.0, 1.0));
	ALBEDO = (c + vec3(1.0, 0.45, 0.12) * edge) * beat * mix(0.5, 2.6, life);
}
