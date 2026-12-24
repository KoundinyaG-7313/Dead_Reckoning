shader_type sky;

// Dynamic time-of-day, date, season, and weather skybox for Dead Reckoning (Cascade Range ~47.5 deg N).
// Inputs: sun/moon directions and elevations, moon_phase, sidereal_angle, sky palette uniforms,
// season_weights, cloud_coverage/density, haze_strength, aurora_strength, wind_offset.
// Outputs: COLOR clamped to non-negative linear radiance.
// Stability: uses squared expressions instead of pow() on signed bases and floors pow() bases
// above zero for strict Vulkan/SPIR-V compliance.

uniform vec3 sun_dir = vec3(0.4, 0.3, -0.86);
uniform vec3 moon_dir = vec3(-0.4, 0.5, 0.76);
uniform float sun_elevation = 0.0;        // sin(altitude), -1..1
uniform float moon_elevation = 0.3;       // sin(altitude), -1..1
uniform float moon_phase = 0.14;          // 0 = New, 0.5 = Full, 1 = New
uniform float sidereal_angle = 0.0;       // radians, advances with time + day_of_year

uniform vec3 zenith_day = vec3(0.11, 0.24, 0.46);
uniform vec3 horizon_day = vec3(0.46, 0.56, 0.68);
uniform vec3 zenith_night = vec3(0.008, 0.014, 0.032);
uniform vec3 horizon_night = vec3(0.028, 0.044, 0.072);
uniform vec3 twilight_color = vec3(0.88, 0.38, 0.18);
uniform vec3 sun_tint = vec3(1.0, 0.92, 0.78);
uniform vec3 ground_color = vec3(0.024, 0.032, 0.042);

uniform vec4 season_weights = vec4(1.0, 0.0, 0.0, 0.0); // (autumn, winter, spring, summer)
uniform float cloud_coverage = 0.72;      // 0.0 clear .. 1.0 overcast
uniform float cloud_density = 0.78;       // optical darkness/thickness
uniform float haze_strength = 0.35;       // horizon mist/fog blend
uniform float aurora_strength = 0.0;      // winter clear-night aurora intensity
uniform vec2 wind_offset = vec2(0.0, 0.0);


float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm3(vec2 p) {
	float v = 0.0;
	float a = 0.52;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 3; i++) {
		v += a * value_noise(p);
		p = rot * p * 2.04 + vec2(13.7, 9.2);
		a *= 0.48;
	}
	return v;
}

float fbm2(vec2 p) {
	float v = 0.58 * value_noise(p);
	p = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p * 2.15 + vec2(4.1, 7.3);
	v += 0.42 * value_noise(p);
	return v;
}

vec3 rotate_celestial(vec3 dir, float angle) {
	// Tilt celestial sphere for Cascade Range latitude (~47.5 deg N) and rotate by sidereal time + date
	float ca = cos(angle);
	float sa = sin(angle);
	vec3 r1 = vec3(dir.x * ca - dir.z * sa, dir.y, dir.x * sa + dir.z * ca);
	float lat = 0.829; // ~47.5 deg in radians
	float cl = cos(lat);
	float sl = sin(lat);
	return vec3(r1.x, r1.y * cl - r1.z * sl, r1.y * sl + r1.z * cl);
}

vec3 compute_starfield(vec3 dir, float night_vis) {
	if (night_vis <= 0.01 || dir.y < -0.02) {
		return vec3(0.0);
	}
	vec3 sdir = normalize(rotate_celestial(dir, sidereal_angle));
	vec3 stars = vec3(0.0);

	// Primary bright stars + secondary faint star layer
	vec3 cell1 = floor(sdir * 190.0);
	vec3 rnd1 = hash33(cell1);
	if (rnd1.x > 0.9925) {
		vec3 center = normalize(cell1 + 0.5 + (rnd1 - 0.5) * 0.45);
		float d = length(sdir - center) * 190.0;
		float mag = 1.0 - smoothstep(0.0, 0.32, d);
		float twinkle = 0.78 + 0.22 * sin(TIME * (1.8 + rnd1.y * 4.5) + rnd1.z * 62.8);
		vec3 tint = mix(vec3(0.78, 0.86, 1.0), vec3(1.0, 0.88, 0.72), rnd1.z);
		stars += tint * mag * mag * twinkle * 1.45;
	}

	vec3 cell2 = floor(sdir * 340.0);
	vec3 rnd2 = hash33(cell2);
	if (rnd2.x > 0.990) {
		vec3 center2 = normalize(cell2 + 0.5 + (rnd2 - 0.5) * 0.42);
		float d2 = length(sdir - center2) * 340.0;
		float mag2 = 1.0 - smoothstep(0.0, 0.34, d2);
		stars += vec3(0.75, 0.82, 0.95) * mag2 * mag2 * 0.55;
	}

	// Subtle Milky Way galactic band (visible on clear low-moon nights)
	float gal_plane = abs(dot(sdir, normalize(vec3(0.38, 0.76, -0.52))));
	float band = exp(-gal_plane * gal_plane * 26.0);
	float dust = fbm2(sdir.xz * 4.5 + sdir.y * 2.2);
	float moon_wash = 1.0 - smoothstep(0.25, 0.75, sin(moon_phase * 3.14159265)) * clamp(moon_elevation * 2.5, 0.0, 1.0) * 0.65;
	vec3 milky_way = vec3(0.06, 0.075, 0.11) * band * smoothstep(0.32, 0.78, dust) * moon_wash;

	float horizon_mask = smoothstep(0.02, 0.24, dir.y);
	return (stars + milky_way) * night_vis * horizon_mask;
}

vec3 compute_aurora(vec3 dir, float strength) {
	if (strength <= 0.005 || dir.y < 0.04 || dir.y > 0.68) {
		return vec3(0.0);
	}
	// Concentrate toward northern horizon (-Z in Godot world space)
	float north_mask = smoothstep(-0.15, -0.78, dir.z);
	if (north_mask <= 0.001) {
		return vec3(0.0);
	}
	vec2 uv = vec2(dir.x / max(0.25, -dir.z + 0.35), dir.y * 2.8);
	float wave = fbm2(vec2(uv.x * 2.4 + TIME * 0.025, uv.y * 0.8 - TIME * 0.018));
	float curtain = smoothstep(0.46, 0.76, wave) * smoothstep(0.05, 0.18, dir.y) * (1.0 - smoothstep(0.22, 0.62, dir.y));
	float rays = 0.65 + 0.35 * sin(uv.x * 16.0 + wave * 6.0 + TIME * 0.35);
	vec3 green_band = vec3(0.10, 0.62, 0.42);
	vec3 violet_top = vec3(0.34, 0.16, 0.48);
	vec3 col = mix(green_band, violet_top, smoothstep(0.22, 0.48, dir.y));
	return col * curtain * rays * north_mask * strength * 0.55;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 s_dir = normalize(sun_dir);
	vec3 m_dir = normalize(moon_dir);

	// Smooth solar/twilight regime weights
	float day_t = smoothstep(-0.08, 0.22, sun_elevation);
	float tw_x = (sun_elevation + 0.015) / 0.145;
	float twilight_t = exp(-(tw_x * tw_x));
	float night_t = 1.0 - smoothstep(-0.16, 0.06, sun_elevation);
	float moon_illum = sin(clamp(moon_phase, 0.0, 1.0) * 3.14159265); // 0 New, 1 Full

	// Horizon-to-zenith atmospheric gradient
	float up = clamp(dir.y, 0.0, 1.0);
	float horizon_pow = pow(max(0.0001, 1.0 - up), mix(2.6, 3.6, day_t));

	vec3 zenith_col = mix(zenith_night, zenith_day, day_t);
	vec3 horizon_col = mix(horizon_night, horizon_day, day_t);

	// Directional sunset/sunrise glow concentrated near sun azimuth along the horizon
	float sun_dot = dot(dir, s_dir);
	float sun_azim_glow = pow(max(0.0001, sun_dot), 3.0) * 0.65 + 0.35;
	float horizon_band = exp(-up * 5.2);
	horizon_col = mix(horizon_col, twilight_color, twilight_t * (0.48 + 0.42 * sun_azim_glow));
	zenith_col = mix(zenith_col, twilight_color * vec3(0.45, 0.32, 0.55), twilight_t * 0.22);

	vec3 sky_col = mix(zenith_col, horizon_col, horizon_pow);
	sky_col += twilight_color * horizon_band * twilight_t * sun_azim_glow * 0.38;

	// Subtle winter ice-pink alpenglow opposite the low winter sun
	float winter_w = season_weights.y;
	if (winter_w > 0.01 && twilight_t > 0.05) {
		float anti_sun = max(0.0, dot(dir, -s_dir));
		anti_sun *= anti_sun;
		sky_col += vec3(0.55, 0.32, 0.44) * anti_sun * horizon_band * twilight_t * winter_w * 0.28;
	}

	// Stars & winter aurora behind clouds
	float clear_sky = 1.0 - smoothstep(0.25, 0.92, cloud_coverage);
	sky_col += compute_starfield(dir, night_t * clear_sky);
	sky_col += compute_aurora(dir, aurora_strength * night_t * clear_sky);

	// Sun disc + Mie scattering aureole (attenuated by overcast cloud cover)
	float sun_above = smoothstep(-0.04, 0.03, s_dir.y);
	if (sun_above > 0.001 && dir.y > -0.04) {
		float sun_clear = mix(1.0, 0.14, smoothstep(0.35, 0.95, cloud_coverage));
		float mie_wide = pow(max(0.0001, sun_dot), 9.0) * 0.28;
		float mie_tight = pow(max(0.0001, sun_dot), 96.0) * 0.95;
		float disc = smoothstep(0.99945, 0.99978, sun_dot) * 4.5 * sun_clear;
		sky_col += sun_tint * (mie_wide + mie_tight * sun_clear + disc) * sun_above;
	}

	// Moon disc with physically-based phase shading + atmospheric halo
	float moon_above = smoothstep(-0.05, 0.04, m_dir.y);
	if (moon_above > 0.001 && dir.y > -0.04) {
		float moon_dot = dot(dir, m_dir);
		float moon_vis = (1.0 - day_t * 0.78) * mix(1.0, 0.18, smoothstep(0.42, 0.95, cloud_coverage));
		// Atmospheric lunar corona
		float lunar_halo = pow(max(0.0001, moon_dot), 28.0) * (0.04 + 0.16 * moon_illum);
		sky_col += vec3(0.52, 0.66, 0.90) * lunar_halo * moon_above * moon_vis;

		// Crisp lunar disc (~0.9 deg angular radius for readable night sky presence)
		if (moon_dot > 0.9994) {
			vec3 m_up = abs(m_dir.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
			vec3 m_right = normalize(cross(m_up, m_dir));
			m_up = normalize(cross(m_dir, m_right));
			vec2 local_xy = vec2(dot(dir, m_right), dot(dir, m_up)) / 0.022;
			float r2 = dot(local_xy, local_xy);
			if (r2 < 1.0) {
				float z_sph = sqrt(max(0.0, 1.0 - r2));
				vec3 sph_n = normalize(m_right * local_xy.x + m_up * local_xy.y - m_dir * z_sph);
				float phase_lit = smoothstep(-0.08, 0.18, dot(sph_n, s_dir));
				float maria = 0.84 + 0.16 * value_noise(local_xy * 3.8 + vec2(2.4, 1.7));
				float edge = 1.0 - smoothstep(0.84, 1.0, r2);
				vec3 lit_moon = vec3(0.90, 0.93, 0.98) * maria * 1.65;
				vec3 earthshine = vec3(0.05, 0.07, 0.11) * maria;
				vec3 moon_col = mix(earthshine, lit_moon, phase_lit);
				sky_col = mix(sky_col, moon_col, edge * moon_above * moon_vis);
			}
		}
	}

	// 2-layer procedural weather clouds (curved dome projection)
	if (dir.y > 0.005 && cloud_coverage > 0.02) {
		float dome_fade = smoothstep(0.005, 0.16, dir.y);
		vec2 p_low = dir.xz / (dir.y + 0.18) * 1.15 + wind_offset;
		vec2 p_high = dir.xz / (dir.y + 0.36) * 2.10 + wind_offset * 0.42 + vec2(17.3, -11.4);

		float n_low = fbm3(p_low);
		float n_high = fbm2(p_high);
		float thresh = mix(0.76, 0.20, cloud_coverage);
		float low_alpha = smoothstep(thresh, thresh + 0.28, n_low);
		float high_alpha = smoothstep(0.56, 0.86, n_high) * (0.28 + 0.35 * cloud_coverage);

		// Cloud lighting from sun + twilight underside + moon
		float forward_sun = pow(max(0.0001, sun_dot), 4.0);
		float forward_moon = pow(max(0.0001, dot(dir, m_dir)), 5.0);
		vec3 day_cloud_lit = mix(vec3(0.84, 0.88, 0.94), sun_tint, 0.38);
		vec3 day_cloud_dark = mix(vec3(0.28, 0.33, 0.40), vec3(0.14, 0.17, 0.22), cloud_density);
		vec3 night_cloud_lit = vec3(0.12, 0.17, 0.26) * (0.45 + 0.75 * moon_illum);
		vec3 night_cloud_dark = vec3(0.018, 0.026, 0.042);

		vec3 cloud_lit = mix(night_cloud_lit, day_cloud_lit, day_t);
		vec3 cloud_dark = mix(night_cloud_dark, day_cloud_dark, day_t);
		cloud_lit = mix(cloud_lit, twilight_color * 1.15, twilight_t * 0.65);

		// Winter snow-squall clouds reflect paler cold light
		cloud_dark = mix(cloud_dark, cloud_dark * vec3(1.12, 1.16, 1.24) + vec3(0.06, 0.07, 0.09) * day_t, winter_w * 0.55);

		float density_shade = smoothstep(thresh, thresh + 0.38, n_low);
		vec3 low_col = mix(cloud_lit, cloud_dark, density_shade * (0.55 + 0.45 * cloud_density));
		// Silver lining toward sun or full moon
		low_col += sun_tint * forward_sun * (1.0 - density_shade * 0.65) * sun_above * 0.55;
		low_col += vec3(0.45, 0.58, 0.82) * forward_moon * (1.0 - density_shade * 0.6) * moon_above * moon_illum * night_t * 0.28;

		vec3 high_col = mix(cloud_lit, twilight_color * 1.2, twilight_t * 0.55);

		sky_col = mix(sky_col, high_col, high_alpha * dome_fade * 0.55);
		sky_col = mix(sky_col, low_col, low_alpha * dome_fade * clamp(0.65 + cloud_density * 0.35, 0.0, 0.97));
	}

	// Horizon mist/fog integration so skybox meets WorldEnvironment fog seamlessly
	float horizon_mist = exp(-abs(dir.y) * mix(9.5, 4.2, haze_strength)) * haze_strength;
	vec3 mist_col = mix(horizon_col, mix(vec3(0.06, 0.08, 0.11), vec3(0.56, 0.60, 0.66), day_t), cloud_coverage * 0.55);
	mist_col = mix(mist_col, twilight_color * 0.72, twilight_t * 0.35);
	sky_col = mix(sky_col, mist_col, clamp(horizon_mist, 0.0, 0.92));

	// Ground hemisphere blend
	if (dir.y < 0.0) {
		float g_t = smoothstep(0.0, -0.28, dir.y);
		vec3 g_col = mix(ground_color * 0.45, ground_color * 1.45, day_t);
		sky_col = mix(mist_col, g_col, g_t);
	}

	COLOR = max(sky_col, vec3(0.0));
}