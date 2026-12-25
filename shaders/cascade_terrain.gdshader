shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Photorealistic Pacific Northwest terrain shader for 64 km streamed chunks.
// Texture sets (2K CC0 Poly Haven photogrammetry, matched to real-world scan dimensions):
//   floor   = forrest_ground_01 (2.0 m mossy conifer soil & twigs)
//   leaf    = forest_leaves_02  (3.0 m pillowy moss, cedar twigs & autumn leaves)
//   mud     = brown_mud_rocks_01 (1.3-1.9 m damp rocky forest mud & grit)
//   rock    = aerial_rocks_02   (triplanar mossy cliff rock strata + close detail)
//   asphalt = asphalt_01        (2.08 m coarse weathered dark highway tarmac)
// Uses sharp single-sample photogrammetry up close (0..14 m) transitioning to rotated
// anti-tiling breakup at mid/far distance (14..55 m), plus AO/height-aware splat blending.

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
varying float v_cam_dist;

void vertex() {
	terrain_extra = CUSTOM0;
	v_chunk_pos = VERTEX;
	v_world_nrm = normalize(NORMAL);
	v_world_ny = clamp(v_world_nrm.y, 0.0, 1.0);
	vec3 view_pos = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_cam_dist = length(view_pos);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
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

// Height-biased blend using AO/crevice channel so mud/leaves collect naturally in hollows
float height_weight(float w, float h_base, float h_top, float sharpness) {
	float w_c = clamp(w, 0.0, 1.0);
	if (w_c <= 0.001) return 0.0;
	if (w_c >= 0.999) return 1.0;
	float d = (h_top + w_c) - (h_base + (1.0 - w_c));
	return clamp(smoothstep(-sharpness, sharpness, d), 0.0, 1.0);
}

// Concentric raindrop ripple normal perturbation for puddles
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
	// True physical scan scale up close; rotated anti-tiling ONLY blends in beyond 14m
	// so twigs, pine needles, stones, and moss tufts stay razor-sharp underfoot!
	vec2 uv_rot_base = vec2(UV.x * 0.866 - UV.y * 0.5, UV.x * 0.5 + UV.y * 0.866) + vec2(0.37, 0.61);
	float far_fade = smoothstep(14.0, 56.0, v_cam_dist);
	float tile_break = smoothstep(0.25, 0.75, fbm3(UV * 0.42 + vec2(3.7, 9.1)));
	float far_m = far_fade * tile_break * 0.72;

	float break_n = fbm3(UV * 0.46);
	float macro_n = fbm3(UV * 0.11 + vec2(12.7, 5.4));
	float fine_var = value_noise(UV * 1.9 + vec2(11.3, 4.9));

	float w_mud = clamp(COLOR.r + (break_n - 0.5) * 0.28 * step(0.04, COLOR.r), 0.0, 1.0);
	float w_leaf = clamp(COLOR.g + (break_n - 0.5) * 0.38 * step(0.04, COLOR.g), 0.0, 1.0);
	float w_rock = clamp(COLOR.b + (break_n - 0.5) * 0.30 * step(0.04, COLOR.b), 0.0, 1.0);
	float dry_gate = mix(0.18, 1.0, rain_wetness);
	float w_wet = clamp(max(COLOR.a * dry_gate, rain_wetness * 0.62), 0.0, 1.0);
	float w_ash = clamp(UV2.x, 0.0, 1.0);
	float w_myco = clamp(UV2.y, 0.0, 1.0);
	float w_asphalt = clamp(terrain_extra.x, 0.0, 1.0);
	float w_gravel = clamp(terrain_extra.y, 0.0, 1.0);

	// 1. Forest floor (~2.0m scan -> UV * 4.0)
	vec2 uv_fl = UV * 4.0;
	vec2 uv_fl_far = uv_rot_base * 1.45;
	vec3 a_floor = mix(texture(floor_albedo, uv_fl).rgb, texture(floor_albedo, uv_fl_far).rgb, far_m);
	vec3 n_floor = mix(texture(floor_normal, uv_fl).rgb, texture(floor_normal, uv_fl_far).rgb, far_m);
	vec3 arm_floor = mix(texture(floor_arm, uv_fl).rgb, texture(floor_arm, uv_fl_far).rgb, far_m);

	// 2. Pillowy moss & autumn leaves (~3.0m scan -> UV * 2.67)
	vec2 uv_lf = UV * 2.67;
	vec2 uv_lf_far = uv_rot_base * 1.15;
	vec3 a_leaf = mix(texture(leaf_albedo, uv_lf).rgb, texture(leaf_albedo, uv_lf_far).rgb, far_m);
	vec3 n_leaf = mix(texture(leaf_normal, uv_lf).rgb, texture(leaf_normal, uv_lf_far).rgb, far_m);
	vec3 arm_leaf = mix(texture(leaf_arm, uv_lf).rgb, texture(leaf_arm, uv_lf_far).rgb, far_m);

	// 3. Wet muddy forest soil & gravel (~1.9m -> UV * 4.2)
	vec2 uv_md = UV * 4.2;
	vec2 uv_md_far = uv_rot_base * 1.65;
	vec3 a_mud = mix(texture(mud_albedo, uv_md).rgb, texture(mud_albedo, uv_md_far).rgb, far_m);
	vec3 n_mud = mix(texture(mud_normal, uv_md).rgb, texture(mud_normal, uv_md_far).rgb, far_m);
	vec3 arm_mud = mix(texture(mud_arm, uv_md).rgb, texture(mud_arm, uv_md_far).rgb, far_m);

	// 4. Mossy cliff rock (macro + sharp detail triplanar on slopes!)
	vec2 uv_rk = UV * 1.8;
	vec2 uv_rk_far = uv_rot_base * 0.55;
	vec3 a_rock = mix(texture(rock_albedo, uv_rk).rgb, texture(rock_albedo, uv_rk_far).rgb, far_m);
	vec3 n_rock = mix(texture(rock_normal, uv_rk).rgb, texture(rock_normal, uv_rk_far).rgb, far_m);
	vec3 arm_rock = mix(texture(rock_arm, uv_rk).rgb, texture(rock_arm, uv_rk_far).rgb, far_m);

	float tri_slope = smoothstep(0.86, 0.64, v_world_ny);
	if (tri_slope > 0.02) {
		vec3 tri_w = pow(max(abs(v_world_nrm), vec3(0.0001)), vec3(5.0));
		tri_w /= max(0.0001, tri_w.x + tri_w.y + tri_w.z);
		vec2 uv_x_d = v_chunk_pos.zy * 0.22;
		vec2 uv_y_d = v_chunk_pos.xz * 0.22;
		vec2 uv_z_d = v_chunk_pos.xy * 0.22;
		vec2 uv_x_m = v_chunk_pos.zy * 0.055;
		vec2 uv_y_m = v_chunk_pos.xz * 0.055;
		vec2 uv_z_m = v_chunk_pos.xy * 0.055;
		float det_fade = 1.0 - smoothstep(18.0, 75.0, v_cam_dist) * 0.55;
		vec3 r_da = texture(rock_albedo, uv_x_d).rgb * tri_w.x + texture(rock_albedo, uv_y_d).rgb * tri_w.y + texture(rock_albedo, uv_z_d).rgb * tri_w.z;
		vec3 r_ma = texture(rock_albedo, uv_x_m).rgb * tri_w.x + texture(rock_albedo, uv_y_m).rgb * tri_w.y + texture(rock_albedo, uv_z_m).rgb * tri_w.z;
		vec3 r_tri_a = mix(r_ma, r_da, det_fade * 0.68);
		vec3 r_dn = texture(rock_normal, uv_x_d).rgb * tri_w.x + texture(rock_normal, uv_y_d).rgb * tri_w.y + texture(rock_normal, uv_z_d).rgb * tri_w.z;
		vec3 r_mn = texture(rock_normal, uv_x_m).rgb * tri_w.x + texture(rock_normal, uv_y_m).rgb * tri_w.y + texture(rock_normal, uv_z_m).rgb * tri_w.z;
		vec3 r_tri_n = mix(r_mn, r_dn, det_fade * 0.72);
		vec3 r_tri_arm = texture(rock_arm, uv_x_d).rgb * tri_w.x + texture(rock_arm, uv_y_d).rgb * tri_w.y + texture(rock_arm, uv_z_d).rgb * tri_w.z;
		a_rock = mix(a_rock, r_tri_a, tri_slope);
		n_rock = mix(n_rock, r_tri_n, tri_slope);
		arm_rock = mix(arm_rock, r_tri_arm, tri_slope);
	}

	// 5. Coarse weathered highway asphalt (~2.08m scan -> UV * 3.85)
	vec2 uv_as = UV * 3.85;
	vec2 uv_as_far = uv_rot_base * 1.85;
	vec3 a_asph = mix(texture(asphalt_albedo, uv_as).rgb, texture(asphalt_albedo, uv_as_far).rgb, far_m * 0.65) * 0.78;
	vec3 n_asph = mix(texture(asphalt_normal, uv_as).rgb, texture(asphalt_normal, uv_as_far).rgb, far_m * 0.65);
	vec3 arm_asph = mix(texture(asphalt_arm, uv_as).rgb, texture(asphalt_arm, uv_as_far).rgb, far_m * 0.65);

	// Height-biased realistic material layering (symmetric AO weights so mud/rock don't smother forest floor)
	float forest_patch = smoothstep(0.32, 0.72, fbm3(UV * 0.24 + vec2(4.3, 11.9))) * (1.0 - w_rock * 0.85) * (1.0 - w_asphalt);
	float leaf_eff = clamp(max(w_leaf, forest_patch * 0.62) * (1.0 - w_mud * 0.46) * (1.0 - w_rock * 0.72), 0.0, 1.0);
	float leaf_m = height_weight(leaf_eff, arm_floor.r * 0.35, arm_leaf.r * 0.35, 0.28);
	vec3 albedo_mix = mix(a_floor, a_leaf, leaf_m);
	vec3 normal_mix = mix(n_floor, n_leaf, leaf_m);
	vec3 arm_mix = mix(arm_floor, arm_leaf, leaf_m);

	float rock_w_raw = max(w_rock, max(w_gravel * 0.75, tri_slope * 0.90));
	float mud_eff = w_mud * (1.0 - rock_w_raw * 0.55) * mix(0.68, 1.0, smoothstep(0.28, 0.76, break_n));
	float mud_m = height_weight(mud_eff, arm_mix.r * 0.35, arm_mud.r * 0.35, 0.26);
	albedo_mix = mix(albedo_mix, a_mud, mud_m);
	normal_mix = mix(normal_mix, n_mud, mud_m);
	arm_mix = mix(arm_mix, arm_mud, mud_m);

	float rock_m = height_weight(rock_w_raw, arm_mix.r * 0.35, arm_rock.r * 0.35, 0.22);
	albedo_mix = mix(albedo_mix, a_rock, rock_m);
	normal_mix = mix(normal_mix, n_rock, rock_m);
	arm_mix = mix(arm_mix, arm_rock, rock_m);

	float asph_m = clamp(w_asphalt * (1.0 - w_mud * 0.24), 0.0, 1.0);
	albedo_mix = mix(albedo_mix, a_asph, asph_m);
	normal_mix = mix(normal_mix, n_asph, asph_m);
	arm_mix = mix(arm_mix, arm_asph, asph_m);

	// Painted 2-lane forest highway stripes + wheel tire track channels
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
	vec3 ash_tone = mix(vec3(luma * 0.40), vec3(luma * 0.90, luma * 0.86, luma * 0.78), smoothstep(0.35, 0.78, break_n));
	albedo_mix = mix(albedo_mix, ash_tone, ash_eff * 0.85);

	// Mycorrhizal rot shift
	vec3 myco_tone = vec3(luma * 0.78 + 0.04, luma * 0.48 + 0.01, luma * 0.58 + 0.03);
	albedo_mix = mix(albedo_mix, myco_tone, w_myco * (1.0 - asph_m * 0.65) * 0.72);

	// Standing rain puddles + concentric ripples (strictly gated on rain_wetness!)
	float puddle_n = fbm3(UV * 1.45 + vec2(5.2, 2.7));
	float flat_mask = smoothstep(0.87, 0.98, v_world_ny);
	float damp_driver = max(w_wet, asph_m * rain_wetness);
	float puddle = clamp((smoothstep(0.58, 0.76, puddle_n) * smoothstep(0.45, 0.84, damp_driver) * flat_mask + tire_rut * rain_wetness * 0.62) * (1.0 - snow_cover * 0.90), 0.0, 1.0);

	// Subtle macro tonal variation without crushing daylight photogrammetry color
	float macro_var = mix(0.88, 1.14, macro_n * 0.65 + fine_var * 0.35);
	albedo_mix *= mix(1.0, 0.64, max(w_wet * 0.62, puddle * 0.88));

	// Flatten normal in puddles + live raindrop ripple rings
	vec3 puddle_nrm = vec3(0.5, 0.5, 1.0);
	if (puddle > 0.10 && rain_ripple_strength > 0.02) {
		vec2 rip = compute_rain_ripples(UV * 12.0, TIME) * rain_ripple_strength;
		puddle_nrm = normalize(vec3(rip.x, rip.y, 1.0)) * 0.5 + 0.5;
	}
	normal_mix = mix(normal_mix, puddle_nrm, puddle * 0.90);

	// Seasonal snowpack with crisp slope accumulation and smooth frost sheen
	float frost_w = snow_cover * smoothstep(0.62, 0.93, v_world_ny) * (0.55 + break_n * 0.45);
	frost_w = clamp(frost_w * (1.0 - max(asph_m * 0.42, tire_rut * 0.65)) * (1.0 - puddle * 0.78), 0.0, 0.92);
	vec3 snow_col = mix(vec3(0.74, 0.80, 0.87), vec3(0.92, 0.94, 0.97), v_world_ny * break_n);
	albedo_mix = mix(albedo_mix, snow_col, frost_w);

	float gl_base = max(0.0001, 1.0 - abs(dot(NORMAL, VIEW)));
	float view_glint = gl_base * gl_base;
	float glint_n = value_noise(UV * 22.0 + VIEW.xz * 0.35) * value_noise(UV * 47.0 - VIEW.xz * 0.25);
	float snow_sparkle = smoothstep(0.58, 0.88, glint_n) * frost_w * (0.015 + view_glint * 0.05);

	ALBEDO = albedo_mix * macro_var;
	NORMAL_MAP = normal_mix;
	NORMAL_MAP_DEPTH = mix(mix(1.38, 1.78, max(rock_m, w_ash)), 0.42, max(puddle * 0.85, frost_w * 0.50));
	AO = clamp(arm_mix.r * mix(0.84, 1.0, v_world_ny), 0.14, 1.0);
	AO_LIGHT_AFFECT = 0.82;
	float base_rough = mix(arm_mix.g, 0.95, ash_eff * 0.45);
	base_rough = mix(base_rough, 0.38, w_wet * 0.62);
	base_rough = mix(base_rough, 0.74, frost_w);
	ROUGHNESS = clamp(mix(base_rough, mix(0.18, 0.09, asph_m), puddle), 0.08, 0.98);
	METALLIC = 0.0;
	SPECULAR = mix(mix(0.32, 0.40, asph_m * rain_wetness + w_wet * 0.55), mix(0.50, 0.68, asph_m), puddle);
	CLEARCOAT = clamp(puddle * mix(0.32, 0.58, asph_m) * (1.0 - frost_w), 0.0, 1.0);
	CLEARCOAT_ROUGHNESS = mix(0.34, 0.10, puddle);
	float myco_glow = smoothstep(0.60, 0.94, w_myco) * smoothstep(0.62, 0.88, break_n) * (1.0 - frost_w);
	EMISSION = vec3(0.06, 0.24, 0.20) * myco_glow * 0.42 + vec3(0.82, 0.88, 1.0) * snow_sparkle;
}
