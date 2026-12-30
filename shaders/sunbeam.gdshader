shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A shaft of light standing on the ground: brightest low down and in the middle, gone at its edges.
uniform vec3 colour : source_color = vec3(1.0, 0.78, 0.42);
uniform float strength = 0.5;

void vertex() {            // turns about its own height to face the camera
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to = normalize(vec3(INV_VIEW_MATRIX[3].x - at.x, 0.0, INV_VIEW_MATRIX[3].z - at.z) + vec3(0.0001, 0.0, 0.0));
	vec3 side = vec3(to.z, 0.0, -to.x);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(to, 0.0), vec4(at, 1.0));
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float up = 1.0 - UV.y;
	ALBEDO = colour * strength * smoothstep(0.0, 1.0, across) * smoothstep(1.0, 0.1, up) * (0.9 + 0.1 * sin(TIME * 1.7));
}
