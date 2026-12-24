shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// Continuous vertex-bent CC0 root/branch shader for Blight Tendrils.
// Preserves full 1K PBR bark diffuse/normal/ARM detail while smoothly deforming
// a single continuous scanned branch mesh into organic coiled, S-curve rearing,
// elastic whip-lash, and slumping poses with zero rigid joint kinks or gaps.
// Inputs: bark PBR textures, mesh bounding extents (u_z_min/u_z_len/u_x_center/u_y_center),
// pose blend weights (u_coil_w, u_rear_w, u_lash_w, u_slump_w), motion and glow uniforms.
// Outputs: deformed VERTEX/NORMAL/TANGENT/BINORMAL, ALBEDO, NORMAL_MAP, AO, ROUGHNESS, EMISSION.
// Stability: safe_norm() prevents zero-length frame vectors, pow() bases are floored above zero,
// and crevice falloff uses (1.0 - smoothstep(lo, hi, x)) to avoid reversed-edge NaN/Inf.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D arm_tex : filter_linear_mipmap, repeat_enable;

uniform float u_z_min = -0.454459;
uniform float u_z_len = 1.038504;
uniform float u_x_center = 0.015633;
uniform float u_y_center = 0.008297;

uniform float u_time = 0.0;
uniform float u_phase = 0.0;
uniform float u_fan = 0.0;
uniform float u_len_scale = 1.0;
uniform float u_thickness = 1.0;
uniform float u_whip_t = 0.0;

uniform float u_coil_w = 1.0;
uniform float u_rear_w = 0.0;
uniform float u_lash_w = 0.0;
uniform float u_slump_w = 0.0;
uniform float u_sulfur_glow = 0.03;

varying float v_u;

vec3 safe_norm(vec3 v, vec3 fallback) {
	float l2 = dot(v, v);
	return l2 > 0.000001 ? v * inversesqrt(l2) : fallback;
}

vec3 eval_spine(float u) {
	float breath = sin(u_time * 1.9 - u * 4.2 + u_phase) * 0.030 * u;
	float sway = sin(u_time * 1.25 + u * 2.8 + u_phase * 1.3) * 0.045 * u;

	float u_safe = max(u, 0.0001);
	// Coiled: low creeping root arch curling organically across soil
	vec3 p_coil = vec3(
		sin(u * 4.5 + u_phase) * 0.44 * u + u_fan * 0.28 * u + sway,
		-0.02 + sin(u * 3.14159) * 0.22 + breath,
		0.03 + u * 1.32 * u_len_scale - pow(u_safe, 2.2) * 0.24
	);

	// Warning: cobra-like S-curve rearing up, mid arching back (-Z), tip aiming straight at player
	float shudder = sin(u_time * 24.0 - u * 7.5 + u_phase) * 0.045 * u * u;
	float tip_dip = pow(max(0.0001, u - 0.56), 2.0) * 0.65;
	vec3 p_rear = vec3(
		u_fan * u * 0.58 + sin(u * 3.8 + u_phase + u_time * 5.2) * 0.12 * u + shudder,
		-0.02 + u * 1.52 + sin(u * 3.14159) * 0.26 - tip_dip,
		0.03 + sin(u * 3.14159) * (-0.38) + pow(u_safe, 1.9) * 0.96 * u_len_scale
	);

	// Lash: explosive elastic traveling whip wave shooting forward along +Z
	float wave = sin(u_whip_t * 17.0 - u * 5.2) * exp(-max(0.0, u_whip_t) * 3.6) * u * 0.34;
	vec3 p_lash = vec3(
		u_fan * u * 0.32 + sin(u * 5.0 + u_phase) * 0.06 * u + wave * 0.45,
		-0.02 + 0.68 * u + sin(u * 3.14159) * 0.34 + wave * 0.68,
		0.03 + u * 2.15 * u_len_scale
	);

	// Recover / Slump: flattened limp curve settled across the ground
	vec3 p_slump = vec3(
		u_fan * u * 0.46 + sin(u * 4.0 + u_phase) * 0.26 * u + sway * 0.4,
		-0.02 + sin(u * 3.14159) * 0.095,
		0.03 + u * 1.44 * u_len_scale
	);

	float w_sum = max(0.0001, u_coil_w + u_rear_w + u_lash_w + u_slump_w);
	return (p_coil * u_coil_w + p_rear * u_rear_w + p_lash * u_lash_w + p_slump * u_slump_w) / w_sum;
}

void vertex() {
	float u = clamp((VERTEX.z - u_z_min) / max(0.001, u_z_len), 0.0, 1.0);
	v_u = u;
	float cx = VERTEX.x - u_x_center;
	float cy = VERTEX.y - u_y_center;

	// Thick gnarled root emerging from soil tapering cleanly toward whip tip
	float taper = mix(2.05, 0.78, pow(max(u, 0.0001), 0.72)) * u_thickness;

	float eps = 0.028;
	vec3 p = eval_spine(u);
	vec3 p_prev = eval_spine(max(0.0, u - eps));
	vec3 p_next = eval_spine(min(1.0, u + eps));
	vec3 t_dir = safe_norm(p_next - p_prev, vec3(0.0, 0.0, 1.0));
	// Continuous parallel frame using fixed X-side reference (zero flip when curve passes through +Y)
	vec3 up_loc = safe_norm(cross(t_dir, vec3(1.0, 0.0, 0.0)), vec3(0.0, 1.0, 0.0));
	vec3 right_dir = safe_norm(cross(up_loc, t_dir), vec3(1.0, 0.0, 0.0));

	VERTEX = p + right_dir * (cx * taper) + up_loc * (cy * taper);
	NORMAL = safe_norm(right_dir * NORMAL.x + up_loc * NORMAL.y + t_dir * NORMAL.z, up_loc);
	TANGENT = safe_norm(right_dir * TANGENT.x + up_loc * TANGENT.y + t_dir * TANGENT.z, right_dir);
	BINORMAL = safe_norm(right_dir * BINORMAL.x + up_loc * BINORMAL.y + t_dir * BINORMAL.z, t_dir);
}

void fragment() {
	vec3 alb = texture(albedo_tex, UV).rgb;
	vec3 arm = texture(arm_tex, UV).rgb;

	// Realistic charred/blighted wet woodland root with subtle ochre sulfur dusting toward tips
	vec3 bark_dark = alb * vec3(0.32, 0.26, 0.18);
	float ridge = smoothstep(0.26, 0.68, alb.r);
	float sulfur_dust = ridge * smoothstep(0.22, 0.95, v_u) * (0.18 + 0.24 * u_sulfur_glow);
	ALBEDO = mix(bark_dark, vec3(0.30, 0.23, 0.08), clamp(sulfur_dust, 0.0, 0.34));

	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 1.25;
	AO = mix(0.42, 1.0, arm.r);
	ROUGHNESS = clamp(arm.g * 0.90, 0.52, 0.96);
	METALLIC = 0.0;

	// Subtle crevice sulfur ember glow without NaN/Inf bloom (avoid reversed smoothstep!)
	float crevice = 1.0 - smoothstep(0.12, 0.48, alb.r);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(max(0.0001, 1.0 - ndv), 3.6);
	float glow_mask = smoothstep(0.10, 0.85, v_u) * clamp(u_sulfur_glow, 0.0, 1.0);
	EMISSION = vec3(0.26, 0.18, 0.03) * (crevice * 0.65 + rim * 0.35) * glow_mask;
}
