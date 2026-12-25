shader_type canvas_item;

// Clean screen-space refracting raindrops & rivulets (no blurry smear or cartoon crack overlay)
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float time_sec = 0.0;
uniform float rain_amount : hint_range(0.0, 1.0) = 0.0;
uniform float wiper_l_phase : hint_range(0.0, 1.0) = 0.0;
uniform float wiper_r_phase : hint_range(0.0, 1.0) = 0.0;
uniform float aberration : hint_range(0.0, 0.05) = 0.0;

vec3 N13(float p) {
	vec3 p3 = fract(vec3(p) * vec3(0.1031, 0.11369, 0.13787));
	p3 += dot(p3, p3.yzx + 19.19);
	return fract(vec3((p3.x + p3.y) * p3.z, (p3.x + p3.z) * p3.y, (p3.y + p3.z) * p3.x));
}

float N(float t) {
	return fract(sin(t * 12345.564) * 7658.76);
}

vec2 drop_layer(vec2 uv, float t) {
	vec2 uv2 = uv;
	uv.y += t * 0.72;
	vec2 a = vec2(6.0, 1.0);
	vec2 grid = a * 2.0;
	vec2 id = floor(uv * grid);
	uv.y += N(id.x);
	id = floor(uv * grid);
	vec3 n = N13(id.x * 35.2 + id.y * 2376.1);
	vec2 st = fract(uv * grid) - vec2(0.5, 0.0);

	float x = n.x - 0.5;
	float y = uv2.y * 20.0;
	x += sin(y + sin(y)) * 0.5 * (0.5 - abs(x)) * (n.z - 0.5);
	float ti = fract(t + n.z);
	y = (smoothstep(0.0, 0.85, ti) * smoothstep(1.0, 0.85, ti) - 0.5) * 0.9 + 0.5;
	float d = length((st - vec2(x, y)) * a.yx);
	float main_drop = smoothstep(0.36, 0.0, d);

	float r = sqrt(smoothstep(1.0, y, st.y));
	float cd = abs(st.x - x);
	float trail = smoothstep(0.22 * r, 0.14 * r * r, cd) * smoothstep(-0.02, 0.02, st.y - y) * r * r;
	return vec2(main_drop, trail);
}

float static_drops(vec2 uv, float t) {
	uv *= 40.0;
	vec2 id = floor(uv);
	uv = fract(uv) - 0.5;
	vec3 n = N13(id.x * 107.45 + id.y * 3543.654);
	float d = length(uv - (n.xy - 0.5) * 0.7);
	float fade = smoothstep(0.0, 0.03, fract(t + n.z)) * smoothstep(1.0, 0.03, fract(t + n.z));
	return smoothstep(0.28, 0.0, d) * fract(n.z * 10.0) * fade;
}

float wiper_clear_mask(vec2 uv, vec2 pivot, float phase) {
	vec2 d = uv - pivot;
	float dist = length(d);
	if (dist < 0.04 || dist > 0.62) return 1.0;
	float ang = atan(d.y, d.x);
	float cur_ang = mix(-2.70, -0.45, phase);
	return smoothstep(0.05, 0.30, abs(ang - cur_ang));
}

float hash_grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 aspect_uv = (uv - 0.5) * vec2(1.777, 1.0);
	vec2 offs = vec2(0.0);
	float fog_amt = 0.0;

	if (rain_amount > 0.01) {
		float t = time_sec * 0.42;
		float w_l = wiper_clear_mask(uv, vec2(0.32, 0.96), wiper_l_phase);
		float w_r = wiper_clear_mask(uv, vec2(0.68, 0.96), wiper_r_phase);
		float wet = min(w_l, w_r) * rain_amount;

		float sd = static_drops(aspect_uv, t * 0.5) * 0.65;
		vec2 d1 = drop_layer(aspect_uv, t);
		vec2 d2 = drop_layer(aspect_uv * 1.8 + 0.3, t * 1.12);
		float c = smoothstep(0.30, 0.92, sd + d1.x + d2.x * 0.55) * wet;
		float trail = clamp((d1.y + d2.y * 0.45) * wet, 0.0, 1.0);

		vec2 e = vec2(0.002, 0.0);
		float cx = smoothstep(0.30, 0.92, static_drops(aspect_uv + e.xy, t * 0.5) * 0.65 + drop_layer(aspect_uv + e.xy, t).x) * wet;
		float cy = smoothstep(0.30, 0.92, static_drops(aspect_uv + e.yx, t * 0.5) * 0.65 + drop_layer(aspect_uv + e.yx, t).x) * wet;
		offs = vec2(cx - c, cy - c) * 0.042;
		fog_amt = (1.0 - c) * (1.0 - trail) * wet * 0.25;
	}

	vec2 ctr = uv - vec2(0.5);
	float dist = length(ctr);
	vec2 s_uv = clamp(uv + offs, vec2(0.001), vec2(0.999));

	vec3 col;
	if (aberration > 0.0001) {
		float ab = aberration * dist * 1.8;
		col.r = textureLod(screen_tex, clamp(s_uv + ctr * ab, vec2(0.001), vec2(0.999)), fog_amt * 0.3).r;
		col.g = textureLod(screen_tex, s_uv, fog_amt * 0.3).g;
		col.b = textureLod(screen_tex, clamp(s_uv - ctr * ab, vec2(0.001), vec2(0.999)), fog_amt * 0.3).b;
	} else {
		col = textureLod(screen_tex, s_uv, fog_amt).rgb;
	}

	float g = (hash_grain(uv * vec2(1600.0, 900.0) + fract(time_sec * 17.3) * 100.0) - 0.5) * 0.022;
	float vig = 1.0 - smoothstep(0.46, 0.98, dist) * 0.40;
	col = clamp((col + g) * vig, 0.0, 1.0);
	COLOR = vec4(col, 1.0);
}
