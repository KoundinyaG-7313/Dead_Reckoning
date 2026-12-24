shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx;

// Flowing river surface shader with Beer-Lambert depth absorption, shallow refraction,
// raindrop ripples, and contact foam.
// Inputs: wave_normal, rough_tex, depth_tex, screen_tex, shallow_color, deep_color,
// beer_factor, rain_ripple_strength.
// Outputs: ALBEDO, NORMAL_MAP, NORMAL_MAP_DEPTH, ROUGHNESS, METALLIC, SPECULAR.
// Stability: uses squared ripple falloff (no negative pow base) and guards view_pos.w division.

uniform sampler2D wave_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

uniform vec4 shallow_color : source_color = vec4(0.08, 0.17, 0.18, 1.0);
uniform vec4 deep_color : source_color = vec4(0.014, 0.032, 0.044, 1.0);
uniform float beer_factor : hint_range(0.2, 4.0) = 1.45;
uniform float rain_ripple_strength : hint_range(0.0, 1.0) = 0.50;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

vec2 water_rain_ripples(vec2 uv, float t) {
	vec2 cell = floor(uv);
	vec2 f = fract(uv) - 0.5;
	float rnd = hash21(cell);
	float phase = fract(t * (0.95 + rnd * 0.4) + rnd * 6.2831);
	float dist = length(f);
	float radius = phase * 0.46;
	float dr = (dist - radius) * 24.0;
	float ring = exp(-(dr * dr)) * sin((dist - radius) * 44.0);
	float fade = (1.0 - phase) * smoothstep(0.0, 0.08, phase);
	return normalize(f + vec2(0.0001)) * ring * fade * 0.16;
}

void fragment() {
	// Dual-octave flowing Cascade mountain current normals
	vec2 uv_a = UV * 1.65 + vec2(TIME * 0.034, TIME * 0.018);
	vec2 uv_b = UV * 2.75 + vec2(-TIME * 0.022, TIME * 0.036);
	vec3 n_a = texture(wave_normal, uv_a).rgb;
	vec3 n_b = texture(wave_normal, uv_b).rgb;
	vec2 n_xy = (n_a.xy + n_b.xy - 1.0);
	if (rain_ripple_strength > 0.02) {
		n_xy += water_rain_ripples(UV * 16.0, TIME) * rain_ripple_strength;
	}
	vec3 n_mix = normalize(vec3(n_xy, (n_a.z + n_b.z) * 0.5)) * 0.5 + 0.5;

	// Beer-Lambert depth absorption for translucent shallows & deep glacial river center
	float raw_depth = texture(depth_tex, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
	vec4 view_pos = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float w_safe = abs(view_pos.w) > 0.00001 ? view_pos.w : 1.0;
	view_pos.xyz /= w_safe;
	float water_depth = max(0.0, -view_pos.z - (-VERTEX.z));
	float absorb = clamp(1.0 - exp(-water_depth * beer_factor), 0.0, 1.0);

	// Refracted riverbed peek in shallow water
	vec2 refr_uv = clamp(SCREEN_UV + n_xy * 0.014 * (1.0 - absorb * 0.7), vec2(0.002), vec2(0.998));
	vec3 seabed_col = texture(screen_tex, refr_uv).rgb;

	// Subtle shoreline / rock-contact foam edge
	float r_tex = texture(rough_tex, uv_a * 0.85).r;
	float foam = (1.0 - smoothstep(0.02, 0.32, water_depth)) * smoothstep(0.35, 0.72, r_tex) * 0.65;

	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 4.5);
	vec3 body_col = mix(shallow_color.rgb, deep_color.rgb, absorb);
	vec3 water_col = mix(seabed_col * mix(vec3(0.85, 0.92, 0.90), body_col, 0.45), body_col, clamp(absorb * 0.88 + fresnel * 0.45, 0.0, 1.0));
	water_col = mix(water_col, vec3(0.76, 0.80, 0.82), foam);

	ALBEDO = water_col;
	NORMAL_MAP = n_mix;
	NORMAL_MAP_DEPTH = 0.34;
	ROUGHNESS = clamp(mix(0.022 + r_tex * 0.038, 0.42, foam), 0.02, 0.55);
	METALLIC = 0.08 * (1.0 - foam);
	SPECULAR = 0.95;
}
