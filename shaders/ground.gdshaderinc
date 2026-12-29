// Open country (scripts/story/outdoors.gd). COLOR says what lies here: r = trodden path, g = bare rock, b = paving, a = shade (1 = open sky).
uniform sampler2DArray albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray normal_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 grass_a : source_color = vec3(0.25, 0.31, 0.13);
uniform vec3 grass_b : source_color = vec3(0.4, 0.4, 0.19);
uniform vec3 earth : source_color = vec3(0.62, 0.52, 0.4);

varying vec3 v_world;
varying vec3 v_up;

void vertex() {
	v_world = VERTEX;            // the ground is never moved or turned
	v_up = NORMAL;
}

void fragment() {
	float big = texture(normal_tex, vec3(v_world.xz * 0.013, 10.0)).b;
	float small = texture(normal_tex, vec3(v_world.zx * 0.09 + 0.3, 10.0)).b;
	vec3 dirt = texture(albedo_tex, vec3(v_world.xz * 0.28, 3.0)).rgb;
	float lum = dot(dirt, vec3(0.3, 0.5, 0.2));
	vec3 c = mix(grass_a, grass_b, smoothstep(0.3, 0.7, big * 0.6 + small * 0.4)) * (0.45 + 2.6 * lum);
	float ragged = (small - 0.5) * 0.7 + (lum - 0.2) * 0.8;       // breaks up the edges between one ground and the next
	float path = smoothstep(0.4, 0.62, COLOR.r + ragged * 0.6);
	c = mix(c, dirt * earth * 2.3, path);
	float rough = 0.95;
#ifndef LOW
	vec3 rock = texture(albedo_tex, vec3(v_world.xz * 0.16 + v_world.yy * 0.16, 9.0)).rgb;
#else
	vec3 rock = vec3(0.17) * (0.7 + 2.0 * lum);
#endif
	float steep = 1.0 - smoothstep(0.62, 0.8, normalize(v_up).y);
	c = mix(c, rock * vec3(0.92, 0.88, 0.82), clamp(smoothstep(0.42, 0.6, COLOR.g + ragged * 0.5) + steep, 0.0, 1.0));
	float paved = smoothstep(0.35, 0.6, COLOR.b + ragged * 0.4);
	if (paved > 0.0) c = mix(c, texture(albedo_tex, vec3(v_world.xz * 0.25, 2.0)).rgb * 0.85, paved);
	ALBEDO = c * COLOR.a * (0.8 + 0.4 * big);
	ROUGHNESS = rough;
	SPECULAR = 0.2;
}
