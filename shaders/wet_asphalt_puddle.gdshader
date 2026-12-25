shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_tex : filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec2 uv_scale = vec2(2.4, 32.0);
uniform float scroll_v = 0.0;
uniform float time_sec = 0.0;
uniform float puddle_level : hint_range(0.0, 1.0) = 0.56;
uniform vec3 road_tint : source_color = vec3(0.32, 0.34, 0.38);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.52;
	for (int i = 0; i < 4; i++) {
		v += a * noise2(p);
		p *= 2.07;
		a *= 0.48;
	}
	return v;
}

vec2 ripple_normal(vec2 uv, float t) {
	vec2 cell = floor(uv);
	vec2 local = fract(uv) - 0.5;
	float rnd = hash21(cell);
	float phase = fract(t * (1.25 + rnd * 0.7) + rnd);
	float d = length(local);
	float ring = sin((d - phase * 0.46) * 58.0) * exp(-abs(d - phase * 0.46) * 24.0) * (1.0 - phase);
	return normalize(local + vec2(0.0001)) * ring * step(0.18, rnd) * 0.24;
}

void fragment() {
	vec2 base_uv = UV * uv_scale + vec2(0.0, scroll_v);
	vec2 puddle_uv = UV * vec2(3.4, 24.0) + vec2(0.0, scroll_v * 0.75);

	float p_noise = fbm(puddle_uv);
	// Slight tire-track ruts pooling water along lanes
	float rut = smoothstep(0.28, 0.08, abs(abs(UV.x - 0.5) - 0.16));
	float puddle = smoothstep(puddle_level - 0.08, puddle_level + 0.08, p_noise + rut * 0.18);

	vec3 alb = texture(albedo_tex, base_uv).rgb * road_tint;
	float ao = texture(ao_tex, base_uv).r;
	float base_r = texture(rough_tex, base_uv).r;
	vec3 n_map = texture(normal_tex, base_uv).rgb * 2.0 - 1.0;

	// Darken wet asphalt inside puddles & flatten aggregate normal into mirror-calm water with ripples
	vec2 rip = ripple_normal(base_uv * 2.4, time_sec) + ripple_normal(base_uv * 3.9 + vec2(4.2, 1.7), time_sec * 1.18);
	vec3 n_water = normalize(vec3(rip.x, rip.y, 1.0));
	vec3 n_final = normalize(mix(n_map, n_water, puddle * 0.88));

	ALBEDO = mix(alb, alb * 0.42, puddle) * mix(0.65, 1.0, ao);
	NORMAL_MAP = n_final * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mix(1.45, 0.55, puddle);
	ROUGHNESS = mix(clamp(base_r * 0.68, 0.24, 0.78), 0.035, puddle);
	SPECULAR = mix(0.62, 1.0, puddle);
	METALLIC = 0.04;
	CLEARCOAT = mix(0.28, 1.0, puddle);
	CLEARCOAT_ROUGHNESS = mix(0.22, 0.03, puddle);
	AO = ao;
}
