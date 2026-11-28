shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D floor_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D floor_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D floor_arm : filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D leaf_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_arm : filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D mud_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_arm : filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_arm : filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D asphalt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_arm : filter_linear_mipmap_anisotropic, repeat_enable;

uniform float snow_cover : hint_range(0.0, 1.0) = 0.0;

varying vec4 terrain_extra;
varying float v_world_ny;

void vertex() {
	terrain_extra = CUSTOM0;
	v_world_ny = clamp(NORMAL.y, 0.0, 1.0);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	// Dual-octave anti-tiling stochastic blend (8m period -> zero seams & zero macro grid repetition)
	vec2 uv_fine = UV * 2.0;
	vec2 uv_rot = vec2(UV.x * 0.866 - UV.y * 0.5, UV.x * 0.5 + UV.y * 0.866) * 1.42 + vec2(0.37, 0.61);
	vec2 uv_macro = UV * 0.45;
	float break_n = value_noise(uv_macro * 2.4) * 0.55 + value_noise(uv_macro * 6.3) * 0.45;
	float tile_mix = smoothstep(0.25, 0.78, value_noise(UV * 0.85));

	float w_mud = clamp(COLOR.r + (break_n - 0.5) * 0.24 * step(0.04, COLOR.r), 0.0, 1.0);
	float w_leaf = clamp(COLOR.g + (break_n - 0.5) * 0.34 * step(0.05, COLOR.g), 0.0, 1.0);
	float w_rock = clamp(COLOR.b + (break_n - 0.5) * 0.28 * step(0.05, COLOR.b), 0.0, 1.0);
	float w_wet = clamp(COLOR.a, 0.0, 1.0);
	float w_ash = clamp(UV2.x, 0.0, 1.0);
	float w_myco = clamp(UV2.y, 0.0, 1.0);
	float w_asphalt = clamp(terrain_extra.x, 0.0, 1.0);
	float w_gravel = clamp(terrain_extra.y, 0.0, 1.0);

	vec3 a_floor = mix(texture(floor_albedo, uv_fine).rgb, texture(floor_albedo, uv_rot).rgb, tile_mix * 0.45) * 0.78;
	vec3 n_floor = mix(texture(floor_normal, uv_fine).rgb, texture(floor_normal, uv_rot).rgb, tile_mix * 0.45);
	vec3 arm_floor = texture(floor_arm, uv_fine).rgb;

	vec3 a_leaf = mix(texture(leaf_albedo, uv_fine * 1.12).rgb, texture(leaf_albedo, uv_rot * 1.08).rgb, tile_mix * 0.42) * 0.76;
	vec3 n_leaf = texture(leaf_normal, uv_fine * 1.12).rgb;
	vec3 arm_leaf = texture(leaf_arm, uv_fine * 1.12).rgb;

	vec3 a_mud = mix(texture(mud_albedo, uv_fine * 1.25).rgb, texture(mud_albedo, uv_rot * 1.18).rgb, tile_mix * 0.45) * 0.74;
	vec3 n_mud = texture(mud_normal, uv_fine * 1.25).rgb;
	vec3 arm_mud = texture(mud_arm, uv_fine * 1.25).rgb;

	vec3 a_rock = texture(rock_albedo, uv_fine * 0.72).rgb * 0.85;
	vec3 n_rock = texture(rock_normal, uv_fine * 0.72).rgb;
	vec3 arm_rock = texture(rock_arm, uv_fine * 0.72).rgb;

	vec3 a_asph = texture(asphalt_albedo, uv_fine * 1.35).rgb * 0.58;
	vec3 n_asph = texture(asphalt_normal, uv_fine * 1.35).rgb;
	vec3 arm_asph = texture(asphalt_arm, uv_fine * 1.35).rgb;

	float leaf_m = clamp(w_leaf * (1.0 - w_mud * 0.65) * (1.0 - w_rock * 0.70), 0.0, 1.0);
	float rock_blend = max(w_rock, w_gravel * 0.82);

	vec3 albedo_mix = mix(a_floor, a_leaf, leaf_m);
	albedo_mix = mix(albedo_mix, a_mud, w_mud * (1.0 - rock_blend * 0.55));
	albedo_mix = mix(albedo_mix, a_rock, rock_blend);

	vec3 normal_mix = mix(n_floor, n_leaf, leaf_m);
	normal_mix = mix(normal_mix, n_mud, w_mud * (1.0 - rock_blend * 0.55));
	normal_mix = mix(normal_mix, n_rock, rock_blend);

	vec3 arm_mix = mix(arm_floor, arm_leaf, leaf_m);
	arm_mix = mix(arm_mix, arm_mud, w_mud * (1.0 - rock_blend * 0.55));
	arm_mix = mix(arm_mix, arm_rock, rock_blend);

	// Blend cracked wet 2K asphalt cleanly onto paved highways and site pads
	float asph_m = clamp(w_asphalt * (1.0 - w_mud * 0.30), 0.0, 1.0);
	albedo_mix = mix(albedo_mix, a_asph, asph_m);
	normal_mix = mix(normal_mix, n_asph, asph_m);
	arm_mix = mix(arm_mix, arm_asph, asph_m);

	// Painted 2-lane forest highway stripes + rain-filled wheel tire track channels
	float road_signed = terrain_extra.z;
	float tire_rut = 0.0;
	if (asph_m > 0.42 && abs(road_signed) < 5.6) {
		float lane_wear = smoothstep(0.18, 0.75, break_n);
		float dbl_yellow = (smoothstep(0.16, 0.11, abs(abs(road_signed) - 0.14))) * asph_m;
		float white_edge = (smoothstep(0.11, 0.06, abs(abs(road_signed) - 4.35))) * asph_m;
		albedo_mix = mix(albedo_mix, vec3(0.76, 0.56, 0.10), dbl_yellow * lane_wear * 0.88);
		albedo_mix = mix(albedo_mix, vec3(0.78, 0.80, 0.82), white_edge * lane_wear * 0.80);
		float track_l = exp(-pow((abs(road_signed - 1.85)) / 0.36, 2.0)) + exp(-pow((abs(road_signed - 3.15)) / 0.36, 2.0));
		float track_r = exp(-pow((abs(road_signed + 1.85)) / 0.36, 2.0)) + exp(-pow((abs(road_signed + 3.15)) / 0.36, 2.0));
		tire_rut = clamp((track_l + track_r) * asph_m, 0.0, 1.0);
	}

	// Burn Scar & Pale Bonewood ash desaturation + charcoal variation (exclude fresh paved asphalt)
	float ash_eff = w_ash * (1.0 - asph_m * 0.72);
	float luma = dot(albedo_mix, vec3(0.299, 0.587, 0.114));
	vec3 ash_tone = mix(vec3(luma * 0.42), vec3(luma * 0.92, luma * 0.88, luma * 0.80), smoothstep(0.35, 0.78, break_n));
	albedo_mix = mix(albedo_mix, ash_tone, ash_eff * 0.85);

	// Mycorrhizal rot / sulfur taint shift + eerie fungal subsurface glow in deep sinkholes
	vec3 myco_tone = vec3(luma * 0.78 + 0.04, luma * 0.48 + 0.01, luma * 0.58 + 0.03);
	albedo_mix = mix(albedo_mix, myco_tone, w_myco * (1.0 - asph_m * 0.65) * 0.72);

	// Standing rain-puddle mask + highway tire tracks -> mirror SSR reflections!
	float puddle_n = value_noise(UV * 1.9) * 0.58 + value_noise(UV * 5.1) * 0.42;
	float flat_mask = smoothstep(0.84, 0.97, v_world_ny);
	float damp_driver = max(w_wet, asph_m * 0.92);
	float puddle = clamp(smoothstep(0.53, 0.72, puddle_n) * smoothstep(0.42, 0.80, damp_driver) * flat_mask + tire_rut * 0.78, 0.0, 1.0);

	// Rain-slick darkening and micro-macro tone breakup
	albedo_mix *= mix(1.0, 0.64, max(w_wet, puddle));
	albedo_mix *= mix(1.0, 0.76, puddle);
	float macro_var = mix(0.82, 1.15, value_noise(UV * 1.15));

	// Flatten normal map in standing rain puddles so Forward+ SSR produces clean beam/beacon reflections
	normal_mix = mix(normal_mix, vec3(0.5, 0.5, 1.0), puddle * 0.92);

	// Seasonal December snowpack settling cleanly on slopes with icy subsurface shade & snow sparkles
	float frost_w = snow_cover * smoothstep(0.64, 0.92, v_world_ny) * (0.58 + break_n * 0.42);
	frost_w = clamp(frost_w * (1.0 - max(asph_m * 0.42, tire_rut * 0.65)) * (1.0 - puddle * 0.75), 0.0, 0.90);
	vec3 snow_col = mix(vec3(0.66, 0.74, 0.84), vec3(0.84, 0.88, 0.93), v_world_ny * break_n);
	albedo_mix = mix(albedo_mix, snow_col, frost_w);

	float snow_sparkle = step(0.996, hash21(floor(UV * 420.0))) * frost_w * 0.18;
	ALBEDO = albedo_mix * macro_var;
	NORMAL_MAP = normal_mix;
	NORMAL_MAP_DEPTH = mix(mix(1.18, 1.48, max(rock_blend, w_ash)), 0.42, max(puddle * 0.85, frost_w * 0.55));
	AO = arm_mix.r;
	AO_LIGHT_AFFECT = 0.72;
	float base_rough = mix(arm_mix.g, 0.96, ash_eff * 0.45);
	base_rough = mix(base_rough, 0.22, w_wet * 0.75);
	base_rough = mix(base_rough, 0.76, frost_w);
	ROUGHNESS = clamp(mix(base_rough, 0.04, puddle), 0.035, 0.98);
	METALLIC = mix(0.0, 0.08, puddle);
	SPECULAR = mix(mix(0.40, 0.65, max(w_wet, asph_m)), 0.96, puddle);
	float myco_glow = smoothstep(0.60, 0.94, w_myco) * smoothstep(0.62, 0.88, break_n) * (1.0 - frost_w);
	EMISSION = vec3(0.06, 0.24, 0.20) * myco_glow * 0.45 + vec3(0.75, 0.85, 1.0) * snow_sparkle;
}
