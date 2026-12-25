shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Terrain surface shader for 64 km streamed chunks.
// Inputs: 5 PBR texture sets (albedo, OpenGL normal, ARM), vertex COLOR (mud, leaf, rock, wet),
// UV2 (ash, myco), CUSTOM0 (asphalt, gravel, signed highway offset, reserved), snow_cover,
// rain_wetness, rain_ripple_strength.
// Outputs: ALBEDO, NORMAL_MAP, NORMAL_MAP_DEPTH, AO, ROUGHNESS, METALLIC, SPECULAR, CLEARCOAT,
// EMISSION (bioluminescent rot accent and snow glint).
// Stability: uses quintic-interpolated hash fBM to avoid trigonometric stripes and cell steps,
// triplanar rock projection on steep slopes, clamps all weights/roughness, and avoids negative pow().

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
uniform float rain_wetness : hint_range(0.0, 1.0) = 0.35;
uniform float rain_ripple_strength : hint_range(0.0, 1.0) = 0.0;

varying vec4 terrain_extra;
varying vec3 v_chunk_pos;
varying vec3 v_world_nrm;
varying float v_world_ny;

void vertex() {
	terrain_extra = CUSTOM0;
	v_chunk_pos = VERTEX;
	v_world_nrm = normalize(NORMAL);
	v_world_ny = clamp(v_world_nrm.y, 0.0, 1.0);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	// Quintic-interpolated lattice value noise (C2 continuous, zero trigonometric stripes)
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm3(vec2 p) {
	float v = 0.0;
	float amp = 0.52;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int k = 0; k < 3; k++) {
		v += amp * value_noise(p);
		p = rot * p * 2.07 + vec2(17.3, 31.7);
		amp *= 0.48;
	}
	return clamp(v, 0.0, 1.0);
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
	// Dual-octave anti-tiling stochastic blend across albedo, normal, and ARM
	vec2 uv_fine = UV * 1.85;
	vec2 uv_rot = vec2(UV.x * 0.866 - UV.y * 0.5, UV.x * 0.5 + UV.y * 0.866) * 1.29 + vec2(0.37, 0.61);
	vec2 uv_macro = UV * 0.22;
	float break_n = fbm3(uv_macro * 2.1);
	float fine_var = value_noise(UV * 1.7 + vec2(11.3, 4.9));
	float tile_mix = smoothstep(0.24, 0.76, fbm3(UV * 0.52 + vec2(3.7, 9.1)));

	float w_mud = clamp(COLOR.r + (break_n - 0.5) * 0.28 * step(0.04, COLOR.r), 0.0, 1.0);
	float w_leaf = clamp(COLOR.g + (break_n - 0.5) * 0.36 * step(0.05, COLOR.g), 0.0, 1.0);
	float w_rock = clamp(COLOR.b + (break_n - 0.5) * 0.30 * step(0.05, COLOR.b), 0.0, 1.0);
	float dry_gate = mix(0.24, 1.0, rain_wetness);
	float w_wet = clamp(max(COLOR.a * dry_gate, rain_wetness * 0.64), 0.0, 1.0);
	float w_ash = clamp(UV2.x, 0.0, 1.0);
	float w_myco = clamp(UV2.y, 0.0, 1.0);
	float w_asphalt = clamp(terrain_extra.x, 0.0, 1.0);
	float w_gravel = clamp(terrain_extra.y, 0.0, 1.0);

	float t_m = tile_mix * 0.55;
	vec3 a_floor = mix(texture(floor_albedo, uv_fine).rgb, texture(floor_albedo, uv_rot).rgb, t_m) * 0.82;
	vec3 n_floor = mix(texture(floor_normal, uv_fine).rgb, texture(floor_normal, uv_rot).rgb, t_m);
	vec3 arm_floor = mix(texture(floor_arm, uv_fine).rgb, texture(floor_arm, uv_rot).rgb, t_m);

	vec3 a_leaf = mix(texture(leaf_albedo, uv_fine * 1.12).rgb, texture(leaf_albedo, uv_rot * 1.08).rgb, t_m) * 0.80;
	vec3 n_leaf = mix(texture(leaf_normal, uv_fine * 1.12).rgb, texture(leaf_normal, uv_rot * 1.08).rgb, t_m);
	vec3 arm_leaf = mix(texture(leaf_arm, uv_fine * 1.12).rgb, texture(leaf_arm, uv_rot * 1.08).rgb, t_m);

	vec3 a_mud = mix(texture(mud_albedo, uv_fine * 1.25).rgb, texture(mud_albedo, uv_rot * 1.18).rgb, t_m) * 0.78;
	vec3 n_mud = mix(texture(mud_normal, uv_fine * 1.25).rgb, texture(mud_normal, uv_rot * 1.18).rgb, t_m);
	vec3 arm_mud = mix(texture(mud_arm, uv_fine * 1.25).rgb, texture(mud_arm, uv_rot * 1.18).rgb, t_m);

	vec3 a_rock = mix(texture(rock_albedo, uv_fine * 0.72).rgb, texture(rock_albedo, uv_rot * 0.58).rgb, t_m * 0.8) * 0.86;
	vec3 n_rock = mix(texture(rock_normal, uv_fine * 0.72).rgb, texture(rock_normal, uv_rot * 0.58).rgb, t_m * 0.8);
	vec3 arm_rock = mix(texture(rock_arm, uv_fine * 0.72).rgb, texture(rock_arm, uv_rot * 0.58).rgb, t_m * 0.8);

	// Triplanar rock projection on steep cliffs and cutbanks (zero vertical UV stretching)
	float tri_slope = smoothstep(0.84, 0.62, v_world_ny);
	if (tri_slope > 0.02) {
		vec3 tri_w = pow(max(abs(v_world_nrm), vec3(0.0001)), vec3(4.0));
		tri_w /= max(0.0001, tri_w.x + tri_w.y + tri_w.z);
		vec2 uv_x = v_chunk_pos.zy * 0.125;
		vec2 uv_y = v_chunk_pos.xz * 0.125;
		vec2 uv_z = v_chunk_pos.xy * 0.125;
		vec3 r_ax = texture(rock_albedo, uv_x).rgb;
		vec3 r_ay = texture(rock_albedo, uv_y).rgb;
		vec3 r_az = texture(rock_albedo, uv_z).rgb;
		vec3 r_tri_a = (r_ax * tri_w.x + r_ay * tri_w.y + r_az * tri_w.z) * 0.84;
		vec3 r_tri_n = texture(rock_normal, uv_x).rgb * tri_w.x + texture(rock_normal, uv_y).rgb * tri_w.y + texture(rock_normal, uv_z).rgb * tri_w.z;
		vec3 r_tri_arm = texture(rock_arm, uv_x).rgb * tri_w.x + texture(rock_arm, uv_y).rgb * tri_w.y + texture(rock_arm, uv_z).rgb * tri_w.z;
		a_rock = mix(a_rock, r_tri_a, tri_slope);
		n_rock = mix(n_rock, r_tri_n, tri_slope);
		arm_rock = mix(arm_rock, r_tri_arm, tri_slope);
	}

	vec3 a_asph = mix(texture(asphalt_albedo, uv_fine * 1.35).rgb, texture(asphalt_albedo, uv_rot * 1.21).rgb, t_m * 0.35) * 0.64;
	vec3 n_asph = mix(texture(asphalt_normal, uv_fine * 1.35).rgb, texture(asphalt_normal, uv_rot * 1.21).rgb, t_m * 0.35);
	vec3 arm_asph = mix(texture(asphalt_arm, uv_fine * 1.35).rgb, texture(asphalt_arm, uv_rot * 1.21).rgb, t_m * 0.35);

	float leaf_m = clamp(w_leaf * (1.0 - w_mud * 0.65) * (1.0 - w_rock * 0.70), 0.0, 1.0);
	float rock_blend = max(w_rock, max(w_gravel * 0.80, tri_slope * 0.85));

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

	// Weather-driven standing rain-puddles + animated concentric raindrop ripples
	float puddle_n = fbm3(UV * 1.65 + vec2(5.2, 2.7));
	float flat_mask = smoothstep(0.84, 0.97, v_world_ny);
	float damp_driver = max(w_wet, asph_m * rain_wetness);
	float puddle = clamp((smoothstep(0.54, 0.74, puddle_n) * smoothstep(0.42, 0.82, damp_driver) * flat_mask + tire_rut * rain_wetness * 0.75) * (1.0 - snow_cover * 0.88), 0.0, 1.0);

	// Subtle mossy Pacific Northwest ground tone breakup + physically accurate wet darkening
	float moss_mask = (1.0 - asph_m) * (1.0 - rock_blend * 0.65) * (1.0 - w_ash * 0.85) * smoothstep(0.32, 0.78, break_n);
	vec3 macro_tint = mix(vec3(0.90, 0.92, 0.86), vec3(1.04, 1.02, 0.95), break_n);
	albedo_mix = mix(albedo_mix, albedo_mix * vec3(0.76, 0.96, 0.68), moss_mask * 0.42);
	albedo_mix *= macro_tint * mix(1.0, 0.64, max(w_wet * 0.80, puddle));
	albedo_mix *= mix(1.0, 0.80, puddle);
	float macro_var = mix(0.86, 1.12, fbm3(UV * 0.58 + vec2(19.1, 7.3)) * 0.7 + fine_var * 0.3);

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

	// Smooth view-dependent snow frost sheen (replaces chunky pixel grid dots)
	float gl_base = max(0.0001, 1.0 - abs(dot(NORMAL, VIEW)));
	float view_glint = gl_base * gl_base;
	float glint_n = value_noise(UV * 22.0 + VIEW.xz * 0.35) * value_noise(UV * 47.0 - VIEW.xz * 0.25);
	float snow_sparkle = smoothstep(0.56, 0.88, glint_n) * frost_w * (0.015 + view_glint * 0.06);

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
	SPECULAR = mix(mix(0.34, 0.42, asph_m * rain_wetness + w_wet * 0.65), mix(0.58, 0.84, asph_m), puddle);
	CLEARCOAT = clamp(puddle * mix(0.42, 0.78, asph_m) + w_wet * 0.12 * (1.0 - frost_w), 0.0, 1.0);
	CLEARCOAT_ROUGHNESS = mix(0.32, 0.06, puddle);
	float myco_glow = smoothstep(0.60, 0.94, w_myco) * smoothstep(0.62, 0.88, break_n) * (1.0 - frost_w);
	EMISSION = vec3(0.06, 0.24, 0.20) * myco_glow * 0.42 + vec3(0.82, 0.88, 1.0) * snow_sparkle;
}
