shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Terrain surface shader for 64 km streamed chunks.
// Inputs: 5 PBR texture sets (albedo, OpenGL normal, ARM), vertex COLOR (mud, leaf, rock, wet),
// UV2 (ash, myco), CUSTOM0 (asphalt, gravel, signed highway offset, reserved), snow_cover,
// rain_wetness, rain_ripple_strength.
// Outputs: ALBEDO, NORMAL_MAP, NORMAL_MAP_DEPTH, AO, ROUGHNESS, METALLIC, SPECULAR, CLEARCOAT,
// EMISSION (bioluminescent rot accent and snow glint).
// Stability: uses rotated trigonometric fBM to avoid cell-edge hash steps, clamps all weights
// and roughness values, and avoids negative bases in pow().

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
uniform float rain_wetness : hint_range(0.0, 1.0) = 0.65;
uniform float rain_ripple_strength : hint_range(0.0, 1.0) = 0.55;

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
	// Continuous rotated trigonometric fBM without floor() grid discontinuities
	vec2 q = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80)) * p;
	float n = sin(q.x * 1.73 + 0.41) * cos(q.y * 1.91 - 0.37) * 0.42;
	vec2 q2 = mat2(vec2(0.54, 0.84), vec2(-0.84, 0.54)) * p;
	n += sin(q2.x * 3.47 + 1.13) * cos(q2.y * 3.13 + 0.67) * 0.28;
	vec2 q3 = mat2(vec2(-0.42, 0.91), vec2(-0.91, -0.42)) * p;
	n += sin(q3.x * 6.81 - 0.82) * cos(q3.y * 6.19 + 1.94) * 0.14;
	return clamp(0.5 + n * 0.62, 0.0, 1.0);
}

// Procedural concentric raindrop ripple normal perturbation for puddles (smoothly windowed inside cell)
vec2 compute_rain_ripples(vec2 uv, float t) {
	vec2 total = vec2(0.0);
	for (int layer = 0; layer < 2; layer++) {
		vec2 p = uv * (layer == 0 ? 1.0 : 1.73) + vec2(float(layer) * 3.17, float(layer) * 7.41);
		vec2 cell = floor(p);
		vec2 f = fract(p) - 0.5;
		float cell_fade = 1.0 - smoothstep(0.28, 0.49, max(abs(f.x), abs(f.y)));
		float rnd = hash21(cell);
		float phase = fract(t * (0.85 + rnd * 0.45) + rnd * 6.2831);
		vec2 center = (vec2(hash21(cell + 19.1), hash21(cell + 47.7)) - 0.5) * 0.34;
		vec2 dvec = f - center;
		float dist = length(dvec);
		float radius = phase * 0.36;
		float dr = (dist - radius) * 28.0;
		float ring = exp(-(dr * dr)) * sin((dist - radius) * 48.0);
		float fade = (1.0 - phase) * smoothstep(0.0, 0.08, phase) * cell_fade;
		total += normalize(dvec + vec2(0.0001)) * ring * fade * 0.12;
	}
	return total;
}

void fragment() {
	// Dual-octave anti-tiling stochastic blend
	vec2 uv_fine = UV * 2.0;
	vec2 uv_rot = vec2(UV.x * 0.866 - UV.y * 0.5, UV.x * 0.5 + UV.y * 0.866) * 1.42 + vec2(0.37, 0.61);
	vec2 uv_macro = UV * 0.45;
	float break_n = value_noise(uv_macro * 2.4) * 0.55 + value_noise(uv_macro * 6.3) * 0.45;
	float tile_mix = smoothstep(0.25, 0.78, value_noise(UV * 0.85));

	float w_mud = clamp(COLOR.r + (break_n - 0.5) * 0.24 * step(0.04, COLOR.r), 0.0, 1.0);
	float w_leaf = clamp(COLOR.g + (break_n - 0.5) * 0.34 * step(0.05, COLOR.g), 0.0, 1.0);
	float w_rock = clamp(COLOR.b + (break_n - 0.5) * 0.28 * step(0.05, COLOR.b), 0.0, 1.0);
	float w_wet = clamp(max(COLOR.a, rain_wetness * 0.72), 0.0, 1.0);
	float w_ash = clamp(UV2.x, 0.0, 1.0);
	float w_myco = clamp(UV2.y, 0.0, 1.0);
	float w_asphalt = clamp(terrain_extra.x, 0.0, 1.0);
	float w_gravel = clamp(terrain_extra.y, 0.0, 1.0);

	vec3 a_floor = mix(texture(floor_albedo, uv_fine).rgb, texture(floor_albedo, uv_rot).rgb, tile_mix * 0.45) * 0.82;
	vec3 n_floor = mix(texture(floor_normal, uv_fine).rgb, texture(floor_normal, uv_rot).rgb, tile_mix * 0.45);
	vec3 arm_floor = texture(floor_arm, uv_fine).rgb;

	vec3 a_leaf = mix(texture(leaf_albedo, uv_fine * 1.12).rgb, texture(leaf_albedo, uv_rot * 1.08).rgb, tile_mix * 0.42) * 0.80;
	vec3 n_leaf = texture(leaf_normal, uv_fine * 1.12).rgb;
	vec3 arm_leaf = texture(leaf_arm, uv_fine * 1.12).rgb;

	vec3 a_mud = mix(texture(mud_albedo, uv_fine * 1.25).rgb, texture(mud_albedo, uv_rot * 1.18).rgb, tile_mix * 0.45) * 0.78;
	vec3 n_mud = texture(mud_normal, uv_fine * 1.25).rgb;
	vec3 arm_mud = texture(mud_arm, uv_fine * 1.25).rgb;

	vec3 a_rock = mix(texture(rock_albedo, uv_fine * 0.72).rgb, texture(rock_albedo, uv_rot * 0.58).rgb, tile_mix * 0.35) * 0.88;
	vec3 n_rock = texture(rock_normal, uv_fine * 0.72).rgb;
	vec3 arm_rock = texture(rock_arm, uv_fine * 0.72).rgb;

	vec3 a_asph = texture(asphalt_albedo, uv_fine * 1.35).rgb * 0.62;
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

	// Cracked 2K highway asphalt
	float asph_m = clamp(w_asphalt * (1.0 - w_mud * 0.30), 0.0, 1.0);
	albedo_mix = mix(albedo_mix, a_asph, asph_m);
	normal_mix = mix(normal_mix, n_asph, asph_m);
	arm_mix = mix(arm_mix, arm_asph, asph_m);

	// Painted 2-lane forest highway stripes + rain-filled wheel tire track channels
	float road_signed = terrain_extra.z;
	float tire_rut = 0.0;
	if (asph_m > 0.42 && abs(road_signed) < 5.6) {
		float lane_wear = smoothstep(0.18, 0.75, break_n);
		float dbl_yellow = (1.0 - smoothstep(0.11, 0.16, abs(abs(road_signed) - 0.14))) * asph_m;
		float white_edge = (1.0 - smoothstep(0.06, 0.11, abs(abs(road_signed) - 4.35))) * asph_m;
		albedo_mix = mix(albedo_mix, vec3(0.76, 0.56, 0.10), dbl_yellow * lane_wear * 0.88);
		albedo_mix = mix(albedo_mix, vec3(0.78, 0.80, 0.82), white_edge * lane_wear * 0.80);
		float tl0 = (abs(road_signed - 1.85)) / 0.36;
		float tl1 = (abs(road_signed - 3.15)) / 0.36;
		float tr0 = (abs(road_signed + 1.85)) / 0.36;
		float tr1 = (abs(road_signed + 3.15)) / 0.36;
		float track_l = exp(-(tl0 * tl0)) + exp(-(tl1 * tl1));
		float track_r = exp(-(tr0 * tr0)) + exp(-(tr1 * tr1));
		tire_rut = clamp((track_l + track_r) * asph_m, 0.0, 1.0);
	}

	// Burn Scar & Pale Bonewood ash desaturation
	float ash_eff = w_ash * (1.0 - asph_m * 0.72);
	float luma = dot(albedo_mix, vec3(0.299, 0.587, 0.114));
	vec3 ash_tone = mix(vec3(luma * 0.42), vec3(luma * 0.92, luma * 0.88, luma * 0.80), smoothstep(0.35, 0.78, break_n));
	albedo_mix = mix(albedo_mix, ash_tone, ash_eff * 0.85);

	// Mycorrhizal rot shift
	vec3 myco_tone = vec3(luma * 0.78 + 0.04, luma * 0.48 + 0.01, luma * 0.58 + 0.03);
	albedo_mix = mix(albedo_mix, myco_tone, w_myco * (1.0 - asph_m * 0.65) * 0.72);

	// Weather-driven standing rain-puddles + animated concentric raindrop ripples -> mirror SSR reflections!
	float puddle_n = value_noise(UV * 1.9) * 0.58 + value_noise(UV * 5.1) * 0.42;
	float flat_mask = smoothstep(0.84, 0.97, v_world_ny);
	float damp_driver = max(w_wet, asph_m * (0.25 + rain_wetness * 0.75));
	float puddle = clamp((smoothstep(0.52, 0.72, puddle_n) * smoothstep(0.35, 0.78, damp_driver) * flat_mask + tire_rut * (0.20 + rain_wetness * 0.68)) * (1.0 - snow_cover * 0.85), 0.0, 1.0);

	// Physically accurate wet darkening (porous stone/asphalt darkens when wet)
	albedo_mix *= mix(1.0, 0.62, max(w_wet * 0.85, puddle));
	albedo_mix *= mix(1.0, 0.78, puddle);
	float macro_var = mix(0.84, 1.14, value_noise(UV * 1.15));

	// Flatten normal in puddles + layer live raindrop ripple rings
	vec3 puddle_nrm = vec3(0.5, 0.5, 1.0);
	if (puddle > 0.08 && rain_ripple_strength > 0.02) {
		vec2 rip = compute_rain_ripples(UV * 12.0, TIME) * rain_ripple_strength;
		puddle_nrm = normalize(vec3(rip.x, rip.y, 1.0)) * 0.5 + 0.5;
	}
	normal_mix = mix(normal_mix, puddle_nrm, puddle * 0.92);

	// Seasonal snowpack with crisp slope accumulation and subtle view-dependent glint
	float frost_w = snow_cover * smoothstep(0.60, 0.92, v_world_ny) * (0.58 + break_n * 0.42);
	frost_w = clamp(frost_w * (1.0 - max(asph_m * 0.42, tire_rut * 0.65)) * (1.0 - puddle * 0.75), 0.0, 0.92);
	vec3 snow_col = mix(vec3(0.72, 0.78, 0.86), vec3(0.90, 0.92, 0.96), v_world_ny * break_n);
	albedo_mix = mix(albedo_mix, snow_col, frost_w);

	// View-dependent snow ice-crystal micro-glint (only glints at grazing/lit angles)
	float gl_base = max(0.0001, 1.0 - abs(dot(NORMAL, VIEW)));
	float view_glint = gl_base * gl_base;
	float snow_sparkle = step(0.995, hash21(floor(UV * 460.0 + floor(VIEW.xz * 6.0)))) * frost_w * (0.08 + view_glint * 0.22);

	ALBEDO = albedo_mix * macro_var;
	NORMAL_MAP = normal_mix;
	NORMAL_MAP_DEPTH = mix(mix(1.22, 1.55, max(rock_blend, w_ash)), 0.45, max(puddle * 0.85, frost_w * 0.50));
	AO = clamp(arm_mix.r * mix(0.88, 1.0, v_world_ny), 0.15, 1.0);
	AO_LIGHT_AFFECT = 0.78;
	float base_rough = mix(arm_mix.g, 0.95, ash_eff * 0.45);
	base_rough = mix(base_rough, 0.34, w_wet * 0.65);
	base_rough = mix(base_rough, 0.72, frost_w);
	ROUGHNESS = clamp(mix(base_rough, mix(0.14, 0.05, asph_m), puddle), 0.045, 0.98);
	METALLIC = mix(0.0, 0.04, puddle * asph_m);
	SPECULAR = mix(mix(0.36, 0.56, max(w_wet, asph_m)), mix(0.60, 0.85, asph_m), puddle);
	CLEARCOAT = clamp(puddle * mix(0.42, 0.78, asph_m) + w_wet * 0.12 * (1.0 - frost_w), 0.0, 1.0);
	CLEARCOAT_ROUGHNESS = mix(0.32, 0.06, puddle);
	float myco_glow = smoothstep(0.60, 0.94, w_myco) * smoothstep(0.62, 0.88, break_n) * (1.0 - frost_w);
	EMISSION = vec3(0.06, 0.24, 0.20) * myco_glow * 0.42 + vec3(0.82, 0.88, 1.0) * snow_sparkle;
}
