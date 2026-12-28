// One PBR surface for the whole game. The mesh carries everything (see tools/bake_art.gd):
//   UV = box-projected metres, COLOR.rgb = colour x ambient occlusion (0.5 = neutral), COLOR.a = material layer (0 to 15),
//   UV2.x = how brightly it glows in its own colour (candle flames, fungi, molten metal); most meshes have no UV2, which reads as 0.
// Two samples per pixel (three for world geometry), so it stays affordable on phones.
uniform sampler2DArray albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray normal_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 glow : source_color = vec4(0.0);
uniform vec4 rim : source_color = vec4(0.0);
uniform vec4 dye : source_color = vec4(1.0, 1.0, 1.0, 0.0);      // actors only: colour of cloth and leather, a = how much it covers their own
uniform vec4 moss : source_color = vec4(0.1, 0.12, 0.05, 0.0);   // world only: growth colour, a = coverage
uniform float wet = 0.0;                                         // world only: puddles on floors
uniform float dirt = 1.0;                                        // world only: how much earth drifts over the floor
uniform vec4 snow : source_color = vec4(1.0, 1.0, 1.0, 0.0);     // world only: lies on whatever faces up, a = coverage

varying flat float v_layer;
varying vec3 v_col;
varying vec3 v_world;
varying vec3 v_up;
varying float v_glow;

void vertex() {
	v_layer = floor(COLOR.a * 16.0);
	v_col = pow(COLOR.rgb, vec3(2.2)) * 4.595;       // sRGB 0.5 -> 1.0
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_up = mat3(MODEL_MATRIX) * NORMAL;
	v_glow = UV2.x;
}

void fragment() {
	vec3 a = texture(albedo_tex, vec3(UV, v_layer)).rgb;
#ifndef LOW
	vec3 n = texture(normal_tex, vec3(UV, v_layer)).rgb;
#else
	vec3 n = vec3(0.5, 0.5, 0.75);
#endif
	bool metal = v_layer == 5.0;
	float ember = v_layer == 15.0 ? smoothstep(0.03, 0.45, a.r - a.b) : 0.0;       // the cracks in black glass
#ifdef WORLD
	// Large-scale variation hides tiling: grime gathers low on walls, dirt and growth creep over joints.
	float floorness = smoothstep(0.6, 0.9, v_up.y);
	vec2 muv = mix(v_world.xy + v_world.zz, v_world.xz, floorness);
	float macro = texture(normal_tex, vec3(muv * 0.043, 10.0)).b;
	a *= 0.72 + 0.5 * macro;
	ember *= smoothstep(0.3, 0.62, macro);           // whole stretches have gone cold, which also hides the repeat
#ifndef LOW
	// Dirt drifts over the flagstones and settles in the joints instead of stopping at tile edges.
	float drift = floorness * smoothstep(0.56, 0.74, texture(normal_tex, vec3(v_world.zx * 0.031 + 0.37, 10.0)).b + (0.1 - a.g) * 0.9) * dirt;
	a = mix(a, texture(albedo_tex, vec3(v_world.xz * 0.3, 3.0)).rgb, drift);
	n = mix(n, vec3(0.5, 0.5, 0.93), drift * 0.7);
#endif
	float low = 1.0 - smoothstep(0.0, 1.5, v_world.y);
	a *= 1.0 - 0.5 * low * (1.0 - floorness);
	float g = smoothstep(0.36, 0.14, macro + (n.b - 0.7) * -0.6) * max(low, floorness * 0.55) * moss.a;
	a = mix(a, moss.rgb * (0.3 + dot(a, vec3(2.2))), g);
	float pool = wet * floorness * smoothstep(0.42, 0.2, macro);
	a *= 1.0 - 0.55 * pool;
	n = mix(n, vec3(0.5, 0.5, 0.1), pool * 0.9);
	float s = snow.a * smoothstep(0.35, 0.8, v_up.y) * smoothstep(0.62, 0.34, macro * (0.4 + 0.6 * floorness));
	a = mix(a, snow.rgb * (0.75 + 0.5 * macro), s);
	n = mix(n, vec3(0.5, 0.5, 0.8), s * 0.8);
#endif
	vec3 col = v_col;
#ifdef ACTOR
	if (v_layer == 6.0 || v_layer == 7.0) col = mix(col, dye.rgb * (0.35 + 2.2 * dot(col, vec3(0.3, 0.5, 0.2))), dye.a);
#endif
	ALBEDO = a * col * tint.rgb;
	METALLIC = metal ? 0.8 : 0.0;
	SPECULAR = 0.4;
	ROUGHNESS = clamp(n.b, 0.08, 1.0);
#ifndef LOW
	NORMAL_MAP = vec3(n.rg, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
#endif
	EMISSION = glow.rgb + ALBEDO * v_glow + vec3(1.9, 0.5, 0.1) * ember * ember;
#ifdef ACTOR
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION += rim.rgb * f * f * f * (0.3 + 0.7 * clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y + 0.3, 0.0, 1.0));
#endif
}
