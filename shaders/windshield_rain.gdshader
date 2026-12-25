shader_type canvas_item;

// Screen-space refracting raindrops, wobbling rivulets, dual sweeping wiper masks, and impact glass shatter!
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float time_sec = 0.0;
uniform float rain_amount : hint_range(0.0, 1.0) = 0.0;
uniform float wiper_l_phase : hint_range(0.0, 1.0) = 0.0;
uniform float wiper_r_phase : hint_range(0.0, 1.0) = 0.0;
uniform float crack_amount : hint_range(0.0, 1.0) = 0.0;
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
	float col_shift = N(id.x);
	uv.y += col_shift;
	id = floor(uv * grid);
	vec3 n = N13(id.x * 35.2 + id.y * 2376.1);
	vec2 st = fract(uv * grid) - vec2(0.5, 0.0);

	float x = n.x - 0.5;
	float y = uv2.y * 20.0;
	float wiggle = sin(y + sin(y)) * 0.5 * (0.5 - abs(x)) * (n.z - 0.5);
	x += wiggle;
	float ti = fract(t + n.z);
	y = (smoothstep(0.0, 0.85, ti) * smoothstep(1.0, 0.85, ti) - 0.5) * 0.9 + 0.5;
	vec2 p = vec2(x, y);
	float d = length((st - p) * a.yx);
	float main_drop = smoothstep(0.4, 0.0, d);

	float r = sqrt(smoothstep(1.0, y, st.y));
	float cd = abs(st.x - x);
	float trail = smoothstep(0.23 * r, 0.15 * r * r, cd);
	float trail_front = smoothstep(-0.02, 0.02, st.y - y);
	trail *= trail_front * r * r;

	float y2 = uv2.y;
	float trail2 = smoothstep(0.2 * r, 0.0, cd);
	float droplets = max(0.0, (sin(y2 * (1.0 - y2) * 120.0) - st.y)) * trail2 * trail_front * n.z;
	y2 = fract(y2 * 10.0) + (st.y - 0.5);
	float dd = length(st - vec2(x, y2));
	droplets = smoothstep(0.3, 0.0, dd);
	float m = main_drop + droplets * r * trail_front;
	return vec2(m, trail);
}

float static_drops(vec2 uv, float t) {
	uv *= 38.0;
	vec2 id = floor(uv);
	uv = fract(uv) - 0.5;
	vec3 n = N13(id.x * 107.45 + id.y * 3543.654);
	vec2 p = (n.xy - 0.5) * 0.7;
	float d = length(uv - p);
	float fade = smoothstep(0.0, 0.03, fract(t + n.z)) * smoothstep(1.0, 0.03, fract(t + n.z));
	return smoothstep(0.3, 0.0, d) * fract(n.z * 10.0) * fade;
}

float wiper_clear_mask(vec2 uv, vec2 pivot, float phase) {
	vec2 d = uv - pivot;
	float dist = length(d);
	if (dist < 0.04 || dist > 0.62) return 1.0;
	float ang = atan(d.y, d.x);
	float cur_ang = mix(-2.75, -0.45, phase);
	float diff = abs(ang - cur_ang);
	// Recently swept zone stays clearer and gently re-wets
	return smoothstep(0.05, 0.34, diff);
}

float crack_field(vec2 uv) {
	// Crisp piecewise-linear Voronoi laminated glass fracture lines (zero wavy flower petals!)
	vec2 p = (uv - vec2(0.56, 0.44)) * vec2(1.777, 1.0);
	float dist_imp = length(p);
	vec2 vp = p * 5.8;
	vec2 ip = floor(vp);
	vec2 fp = fract(vp);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 mg = vec2(0.0);
	vec2 mr = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec3 rnd = N13((ip.x + g.x) * 41.3 + (ip.y + g.y) * 97.7);
			vec2 o = rnd.xy * 0.82 + 0.09;
			vec2 r = g + o - fp;
			float d = dot(r, r);
			if (d < d1) {
				d1 = d; mr = r; mg = g;
			}
		}
	}
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec3 rnd = N13((ip.x + g.x) * 41.3 + (ip.y + g.y) * 97.7);
			vec2 o = rnd.xy * 0.82 + 0.09;
			vec2 r = g + o - fp;
			if (dot(mr - r, mr - r) > 0.0001) {
				d2 = min(d2, dot(0.5 * (mr + r), normalize(r - mr)));
			}
		}
	}
	float edge = smoothstep(0.022, 0.004, d2);
	float core_shatter = smoothstep(0.24, 0.02, dist_imp) * edge;
	float rad_mask = smoothstep(0.88, 0.06, dist_imp);
	// Radial stress cracks radiating sharply from impact center
	float ang = atan(p.y, p.x);
	float sect = floor((ang + 3.14159) / 0.42);
	float target_a = (sect + 0.25 + N(sect * 17.3) * 0.5) * 0.42 - 3.14159;
	float rad_line = smoothstep(0.006 + dist_imp * 0.003, 0.001, abs(ang - target_a) * max(0.05, dist_imp));
	return clamp(max(edge * 0.65 * rad_mask + core_shatter * 0.55, rad_line * rad_mask * 0.85), 0.0, 1.0);
}

float hash_grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 aspect_uv = (uv - 0.5) * vec2(1.777, 1.0);
	float t = time_sec * 0.38;

	vec2 offs = vec2(0.0);
	float fog_amt = 0.0;
	if (rain_amount > 0.01) {
		float w_l = wiper_clear_mask(uv, vec2(0.32, 0.94), wiper_l_phase);
		float w_r = wiper_clear_mask(uv, vec2(0.68, 0.94), wiper_r_phase);
		float wet = min(w_l, w_r) * rain_amount;

		float sd = static_drops(aspect_uv, t * 0.5) * 0.7;
		vec2 d1 = drop_layer(aspect_uv, t);
		vec2 d2 = drop_layer(aspect_uv * 1.75 + 0.3, t * 1.15);
		float c = smoothstep(0.28, 0.92, sd + d1.x + d2.x * 0.6) * wet;
		float trail = clamp((d1.y + d2.y * 0.5) * wet, 0.0, 1.0);

		vec2 e = vec2(0.002, 0.0);
		float cx = smoothstep(0.28, 0.92, static_drops(aspect_uv + e.xy, t * 0.5) * 0.7 + drop_layer(aspect_uv + e.xy, t).x) * wet;
		float cy = smoothstep(0.28, 0.92, static_drops(aspect_uv + e.yx, t * 0.5) * 0.7 + drop_layer(aspect_uv + e.yx, t).x) * wet;
		offs = vec2(cx - c, cy - c) * 0.055;
		fog_amt = (1.0 - c) * (1.0 - trail) * wet * 0.58;
	}

	float crack = 0.0;
	if (crack_amount > 0.01) {
		crack = crack_field(uv) * crack_amount;
		offs += vec2(sin(uv.y * 90.0), cos(uv.x * 90.0)) * crack * 0.018;
	}

	vec2 ctr = uv - vec2(0.5);
	float dist = length(ctr);
	vec2 s_uv = clamp(uv + offs, vec2(0.001), vec2(0.999));

	vec3 col;
	if (aberration > 0.0001) {
		float ab = aberration * dist * 2.2;
		col.r = textureLod(screen_tex, clamp(s_uv + ctr * ab, vec2(0.001), vec2(0.999)), fog_amt * 0.4).r;
		col.g = textureLod(screen_tex, s_uv, fog_amt * 0.4).g;
		col.b = textureLod(screen_tex, clamp(s_uv - ctr * ab, vec2(0.001), vec2(0.999)), fog_amt * 0.4).b;
	} else {
		col = textureLod(screen_tex, s_uv, fog_amt).rgb;
	}

	// Subtle cool glass sheen on refracted fracture edges
	col = mix(col, vec3(0.84, 0.93, 1.0), crack * 0.55);

	// 35mm film grain + soft anamorphic vignette
	float g = (hash_grain(uv * vec2(1600.0, 900.0) + fract(time_sec * 17.3) * 100.0) - 0.5) * 0.026;
	float vig = 1.0 - smoothstep(0.42, 0.95, dist) * 0.44;
	col = clamp((col + g) * vig, 0.0, 1.0);
	COLOR = vec4(col, 1.0);
}
