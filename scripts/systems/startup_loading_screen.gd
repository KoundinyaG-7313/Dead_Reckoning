class_name StartupLoadingScreen
extends Control

# Full-bleed startup loading screen featuring The TrailBridge Approach background,
# procedural analog loading spinner, and async threaded preloading of TitleMenu.tscn.

const TARGET_SCENE: String = "res://scenes/TitleMenu.tscn"
const BG_TEX_PATH: String = "res://assets/ui/trailbridge_loading_bg.jpg"

var _bg_rect: TextureRect
var _fade_rect: ColorRect
var _spinner: Control
var _status_lbl: Label
var _progress_bar: ColorRect
var _elapsed: float = 0.0
var _progress: float = 0.0
var _target_ready: bool = false
var _transitioning: bool = false
var _fade_alpha: float = 0.0
var _min_display_sec: float = 2.0


class LoadingSpinner extends Control:
	var angle: float = 0.0
	var pulse: float = 0.0

	func _process(delta: float) -> void:
		angle = fmod(angle + delta * 3.1, TAU)
		pulse += delta * 2.4
		queue_redraw()

	func _draw() -> void:
		var ctr := size * 0.5
		var r: float = minf(size.x, size.y) * 0.42
		draw_arc(ctr, r, 0.0, TAU, 48, Color(0.82, 0.80, 0.74, 0.22), 2.5, true)
		var arc_len: float = 1.65 + sin(pulse) * 0.25
		draw_arc(ctr, r, angle, angle + arc_len, 32, Color(0.94, 0.68, 0.22, 0.96), 3.0, true)
		var tip := ctr + Vector2(cos(angle + arc_len), sin(angle + arc_len)) * r
		draw_circle(tip, 3.2, Color(1.0, 0.82, 0.42, 0.95))
		# Inner subtle compass crosshair
		draw_line(ctr + Vector2(-5, 0), ctr + Vector2(5, 0), Color(0.85, 0.82, 0.76, 0.32), 1.0)
		draw_line(ctr + Vector2(0, -5), ctr + Vector2(0, 5), Color(0.85, 0.82, 0.76, 0.32), 1.0)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	ResourceLoader.load_threaded_request(TARGET_SCENE)


func _build_ui() -> void:
	var base := ColorRect.new()
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	base.color = Color(0.015, 0.02, 0.03, 1.0)
	add_child(base)

	_bg_rect = TextureRect.new()
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_rect.pivot_offset = Vector2(800, 450)
	if ResourceLoader.exists(BG_TEX_PATH):
		_bg_rect.texture = ResourceLoader.load(BG_TEX_PATH) as Texture2D
	_bg_rect.modulate = Color(0.82, 0.86, 0.92, 1.0)
	add_child(_bg_rect)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.01, 0.015, 0.028, 0.46)
	add_child(shade)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 56)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_top", 48)
	margin.add_theme_constant_override("margin_bottom", 46)
	add_child(margin)

	var root_vb := VBoxContainer.new()
	root_vb.alignment = BoxContainer.ALIGNMENT_END
	root_vb.add_theme_constant_override("separation", 12)
	margin.add_child(root_vb)

	var top_spacer := Control.new()
	top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_child(top_spacer)

	var title_lbl := Label.new()
	title_lbl.text = "DEAD RECKONING"
	title_lbl.add_theme_font_size_override("font_size", 46)
	title_lbl.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88, 0.96))
	title_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	title_lbl.add_theme_constant_override("shadow_offset_x", 2)
	title_lbl.add_theme_constant_override("shadow_offset_y", 2)
	root_vb.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "THE DETOUR  ·  CASCADE EXCLUSION ZONE  ·  OCT 24, 1998 — 17:42 PDT"
	sub_lbl.add_theme_font_size_override("font_size", 13)
	sub_lbl.add_theme_color_override("font_color", Color(0.86, 0.72, 0.42, 0.92))
	root_vb.add_child(sub_lbl)

	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(0, 3)
	bar_bg.color = Color(0.85, 0.85, 0.82, 0.16)
	root_vb.add_child(bar_bg)

	_progress_bar = ColorRect.new()
	_progress_bar.anchor_left = 0.0
	_progress_bar.anchor_top = 0.0
	_progress_bar.anchor_bottom = 1.0
	_progress_bar.anchor_right = 0.08
	_progress_bar.color = Color(0.94, 0.68, 0.22, 0.95)
	bar_bg.add_child(_progress_bar)

	var foot_hb := HBoxContainer.new()
	foot_hb.add_theme_constant_override("separation", 14)
	root_vb.add_child(foot_hb)

	_spinner = LoadingSpinner.new()
	_spinner.custom_minimum_size = Vector2(28, 28)
	foot_hb.add_child(_spinner)

	_status_lbl = Label.new()
	_status_lbl.text = "INITIALIZING CASCADE BASIN…"
	_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 13)
	_status_lbl.add_theme_color_override("font_color", Color(0.88, 0.86, 0.80, 0.88))
	foot_hb.add_child(_status_lbl)

	var credit_spacer := Control.new()
	credit_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot_hb.add_child(credit_spacer)

	var attr_lbl := Label.new()
	attr_lbl.text = "Koundinya-Git  ·  GPL-3.0 + Sec. 7  ·  148.42 MHz"
	attr_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	attr_lbl.add_theme_font_size_override("font_size", 12)
	attr_lbl.add_theme_color_override("font_color", Color(0.76, 0.78, 0.80, 0.72))
	foot_hb.add_child(attr_lbl)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	add_child(_fade_rect)


func _process(delta: float) -> void:
	_elapsed += delta
	if _bg_rect != null:
		_bg_rect.pivot_offset = size * 0.5
		var zoom: float = 1.0 + minf(0.05, _elapsed * 0.012)
		_bg_rect.scale = Vector2(zoom, zoom)

	var prog_arr: Array = []
	var st: int = ResourceLoader.load_threaded_get_status(TARGET_SCENE, prog_arr)
	var raw_p: float = float(prog_arr[0]) if not prog_arr.is_empty() else 0.0
	if st == ResourceLoader.THREAD_LOAD_LOADED:
		_target_ready = true
		raw_p = 1.0
	elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_target_ready = true
		raw_p = 1.0

	_progress = lerpf(_progress, maxf(raw_p, minf(0.95, _elapsed / _min_display_sec)), minf(1.0, delta * 5.0))
	if _progress_bar != null:
		_progress_bar.anchor_right = clampf(_progress, 0.04, 1.0)

	if _status_lbl != null:
		if _target_ready and _elapsed >= _min_display_sec:
			_status_lbl.text = "READY"
		elif _elapsed > 1.2:
			_status_lbl.text = "TUNING 148.42 MHz…"
		elif _elapsed > 0.5:
			_status_lbl.text = "MOUNTING 64 × 64 KM QUAD…"

	if _target_ready and _elapsed >= _min_display_sec and not _transitioning:
		_transitioning = true

	if _transitioning:
		_fade_alpha = minf(1.0, _fade_alpha + delta * 2.2)
		if _fade_rect != null:
			_fade_rect.color.a = _fade_alpha
		if _fade_alpha >= 1.0:
			var packed := ResourceLoader.load_threaded_get(TARGET_SCENE) as PackedScene
			if packed != null:
				get_tree().change_scene_to_packed(packed)
			else:
				get_tree().change_scene_to_file(TARGET_SCENE)
