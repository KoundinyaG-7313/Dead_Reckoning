class_name DiegeticWidgets
extends RefCounted

# Reusable custom-drawn analog instrument widgets used by DiegeticUIOverlays.


class EcgStrip extends Control:
	var ecg_color: Color = Color(0.28, 0.88, 0.44)
	var pulse_speed: float = 1.0
	var phase: float = 0.0

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 10.0 or h < 10.0:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.028, 0.72), true)
		draw_rect(Rect2(Vector2.ZERO, size), Color(ecg_color.r, ecg_color.g, ecg_color.b, 0.40), false, 1.0)
		var pts := PackedVector2Array()
		var n: int = 44
		for i in range(n + 1):
			var u: float = float(i) / float(n)
			var cyc: float = fmod(u * 2.2 - phase * 0.45 + 10.0, 1.0)
			var y_off: float = 0.0
			if cyc > 0.35 and cyc < 0.42:
				y_off = -0.18
			elif cyc >= 0.42 and cyc < 0.46:
				y_off = 0.25
			elif cyc >= 0.46 and cyc < 0.51:
				y_off = -0.82
			elif cyc >= 0.51 and cyc < 0.56:
				y_off = 0.38
			elif cyc >= 0.62 and cyc < 0.72:
				y_off = -0.22
			pts.append(Vector2(u * w, h * 0.54 + y_off * (h * 0.42)))
		draw_polyline(pts, ecg_color, 1.8, true)


class CompassDial extends Control:
	var needle_rad: float = 0.0
	var glitch_amount: float = 0.0
	var is_cracked: bool = false

	func _draw() -> void:
		var center := size * 0.5
		var r: float = minf(size.x, size.y) * 0.44
		draw_circle(center, r + 6.0, Color(0.055, 0.05, 0.045, 0.90) if is_cracked else Color(0.05, 0.055, 0.06, 0.90))
		var rim_col := Color(0.62, 0.50, 0.34, 0.85) if is_cracked else Color(0.54, 0.56, 0.58, 0.85)
		draw_arc(center, r + 5.0, 0.0, TAU, 48, rim_col, 2.0)
		draw_arc(center, r - 4.0, 0.0, TAU, 48, Color(0.28, 0.31, 0.34, 0.80), 1.0)
		for i in range(36):
			var ang: float = float(i) * TAU / 36.0 - PI * 0.5
			var inner_r: float = r - (11.0 if i % 3 == 0 else 6.0)
			var col := Color(0.86, 0.88, 0.90, 0.85) if i % 9 == 0 else Color(0.45, 0.48, 0.52, 0.60)
			draw_line(center + Vector2(cos(ang), sin(ang)) * inner_r, center + Vector2(cos(ang), sin(ang)) * (r - 1.5), col, 1.8 if i % 9 == 0 else 1.0)

		var n_dir := Vector2(sin(needle_rad), -cos(needle_rad))
		var perp := Vector2(-n_dir.y, n_dir.x)
		var north_col := Color(0.82, 0.46, 0.18) if is_cracked else Color(0.88, 0.24, 0.20)
		draw_polygon(PackedVector2Array([center + n_dir * (r * 0.72), center + perp * 4.5, center - perp * 4.5]), PackedColorArray([north_col]))
		draw_polygon(PackedVector2Array([center - n_dir * (r * 0.64), center - perp * 4.0, center + perp * 4.0]), PackedColorArray([Color(0.82, 0.84, 0.86)]))
		draw_circle(center, 4.0, Color(0.75, 0.72, 0.64))
		if is_cracked:
			var ck := Color(0.88, 0.90, 0.92, 0.26)
			var c_hit := center + Vector2(r * 0.24, -r * 0.18)
			draw_line(c_hit, center + Vector2(-r * 0.58, r * 0.42), ck, 1.2)
			draw_line(c_hit, center + Vector2(r * 0.72, r * 0.12), ck, 1.0)
			draw_line(c_hit, center + Vector2(-r * 0.14, -r * 0.82), ck, 1.0)
		if glitch_amount > 0.25:
			draw_arc(center, r + 1.0, needle_rad, needle_rad + glitch_amount * 2.4, 18, Color(0.92, 0.42, 0.18, 0.65), 2.2)


class MapPinOverlay extends Control:
	var marker_pos := Vector2.ZERO
	var crash_px := Vector2.ZERO
	var tower_pxs: Array = []

	func _draw() -> void:
		if crash_px != Vector2.ZERO:
			draw_line(crash_px - Vector2(6, 6), crash_px + Vector2(6, 6), Color(0.82, 0.18, 0.14), 2.2)
			draw_line(crash_px - Vector2(-6, 6), crash_px + Vector2(-6, 6), Color(0.82, 0.18, 0.14), 2.2)
		for tp in tower_pxs:
			draw_circle(tp, 5.5, Color(0.18, 0.68, 0.36, 0.90))
			draw_arc(tp, 9.0, 0.0, TAU, 20, Color(0.24, 0.82, 0.44, 0.55), 1.4)
		if marker_pos != Vector2.ZERO:
			draw_arc(marker_pos, 7.0, 0.0, TAU, 24, Color(0.92, 0.24, 0.18, 0.92), 2.0)
