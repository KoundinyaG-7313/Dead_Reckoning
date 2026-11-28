class_name DiegeticUIOverlays
extends CanvasLayer

enum ActiveSheet {
	NONE,
	BAG_INSPECT, # Center Tab: INVENTORY (RE3 4x4 grid + Quick-Slot Cross + Fine ECG + 3D Studio Previews)
	USGS_MAP,    # Left Tab [Q] / [M]: Crinkled USGS Quad Map + Grease Pencil Drawing
	LOGBOOK,     # Right Tab [E] / [J]: Field Archival Files + Radio Log
	RADIO_FACE,  # [R]: Handheld HF Cassette Radio Tuner Faceplate
}

# Exact studio paths for all online CC0 3D inventory models (ZERO AI assets)
const PROP_GLTF_PATHS: Dictionary = {
	"flashlight": "res://assets/models/props_hd/pastic_torch_6v/pastic_torch_6v.gltf",
	"ration": "res://assets/models/props_hd/russian_food_cans_01/russian_food_cans_01.gltf",
	"water": "res://assets/models/props_hd/plastic_bottle_gallon/plastic_bottle_gallon.gltf",
	"medkit": "res://assets/models/props_hd/medical_box/medical_box.gltf",
	"compass": "res://assets/models/props_hd/seadogs_compass/seadogs_compass.gltf",
	"radio": "res://assets/models/props_hd/vintage_radio_transceiver/vintage_radio_transceiver.gltf",
	"knife": "res://assets/models/props_hd/fish_knife/fish_knife.gltf",
	"tools": "res://assets/models/props_hd/adjustable_wrench/adjustable_wrench.gltf",
	"diesel": "res://assets/models/props_hd/metal_jerrycan_green/metal_jerrycan_green.gltf",
	"battery": "res://assets/models/props/ammo_box/ammo_box.gltf",
}

const FALLBACK_SVG: Dictionary = {
	"flashlight": "flashlight.svg",
	"ration": "cross.svg",
	"water": "droplets.svg",
	"medkit": "cross.svg",
	"flare": "flame.svg",
	"battery": "battery-charging.svg",
	"compass": "compass.svg",
	"radio": "radio.svg",
	"knife": "wrench.svg",
	"tools": "wrench.svg",
	"diesel": "fuel.svg",
	"rucksack": "backpack.svg",
	"duffel": "luggage.svg",
}

var active_sheet: int = ActiveSheet.NONE
var compass_open: bool = false

var _player: ThirdPersonPlayer
var _inventory: SurvivalInventory
var _clock: WorldClockWeather
var _delta_store: ChunkDeltaStore
var _blueprint: WorldBlueprint
var _sampler: TerrainSampler
var _origin: FloatingOrigin

# Micro zero-HUD interaction cue & short event toast
var _reticle_box: Control
var _reticle_dot: ColorRect
var _interact_pill: PanelContainer
var _interact_key_icon: TextureRect
var _interact_lbl: Label
var _toast_pill: PanelContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0

# Master translucent overlay + shared top navigation bar
var _overlay_backdrop: ColorRect
var _header_bar: HBoxContainer
var _tab_map_btn: Button
var _tab_inv_btn: Button
var _tab_files_btn: Button
var _tab_dots: Array[ColorRect] = []
var _clock_meta_lbl: Label

# Inventory (BAG_INSPECT) RE3 view widgets
var _inv_root: Control
var _obj_title_lbl: Label
var _obj_sub_lbl: Label
var _load_lbl: Label
var _grid_slots: Array[Dictionary] = []
var _selected_item_id: String = "flashlight"
var _desc_title_lbl: Label
var _desc_body_lbl: Label
var _ecg_panel: Control
var _ecg_status_lbl: Label
var _ecg_vitals_lbl: Label
var _quick_nodes: Dictionary = {} # slot_key ("up"|"left"|"right"|"down") -> Dictionary

# Map / Files / Radio / Compass views
var _map_panel: Control
var _map_base_img: Image
var _map_base_tex: ImageTexture
var _map_draw_img: Image
var _map_draw_tex: ImageTexture
var _map_rect: TextureRect
var _map_player_pin: Control
var _map_pencil_btns: Array[Button] = []
var _map_coord_lbl: Label
var _is_drawing_map: bool = false
var _last_draw_px := Vector2i(-1, -1)

var _files_panel: Control
var _file_list_box: VBoxContainer
var _file_detail_meta_lbl: Label
var _file_detail_title_lbl: Label
var _file_detail_body: RichTextLabel
var _selected_log_idx: int = 0

var _radio_panel: PanelContainer
var _radio_freq_lbl: Label
var _radio_status_lbl: Label
var _radio_lock_bar: ProgressBar

var _compass_panel: Control
var _compass_dial: _RECompassDial

# 3D Studio Item Thumbnail Renderer
var _thumb_vp: SubViewport
var _thumb_stage: Node3D
var _thumb_cam: Camera3D
var _thumb_cache: Dictionary = {} # item_id -> Texture2D
var _thumb_queue: Array[Dictionary] = []
var _thumb_inflight: Dictionary = {}
var _thumb_wait_frames: int = 0


class _ConditionECG extends Control:
	var ecg_color := Color(0.28, 0.88, 0.44)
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


class _RECompassDial extends Control:
	var needle_rad: float = 0.0
	var glitch_amount: float = 0.0

	func _draw() -> void:
		var center := size * 0.5
		var r: float = minf(size.x, size.y) * 0.44
		draw_circle(center, r + 6.0, Color(0.05, 0.055, 0.06, 0.90))
		draw_arc(center, r + 5.0, 0.0, TAU, 48, Color(0.54, 0.56, 0.58, 0.85), 2.0)
		draw_arc(center, r - 4.0, 0.0, TAU, 48, Color(0.28, 0.31, 0.34, 0.80), 1.0)
		for i in range(36):
			var ang: float = float(i) * TAU / 36.0 - PI * 0.5
			var inner_r: float = r - (11.0 if i % 3 == 0 else 6.0)
			var col := Color(0.86, 0.88, 0.90, 0.85) if i % 9 == 0 else Color(0.45, 0.48, 0.52, 0.60)
			draw_line(center + Vector2(cos(ang), sin(ang)) * inner_r, center + Vector2(cos(ang), sin(ang)) * (r - 1.5), col, 1.8 if i % 9 == 0 else 1.0)

		var n_dir := Vector2(sin(needle_rad), -cos(needle_rad))
		var perp := Vector2(-n_dir.y, n_dir.x)
		draw_polygon(PackedVector2Array([center + n_dir * (r * 0.72), center + perp * 4.5, center - perp * 4.5]), PackedColorArray([Color(0.88, 0.24, 0.20)]))
		draw_polygon(PackedVector2Array([center - n_dir * (r * 0.64), center - perp * 4.0, center + perp * 4.0]), PackedColorArray([Color(0.82, 0.84, 0.86)]))
		draw_circle(center, 4.0, Color(0.75, 0.72, 0.64))
		if glitch_amount > 0.25:
			draw_arc(center, r + 1.0, needle_rad, needle_rad + glitch_amount * 2.4, 18, Color(0.92, 0.42, 0.18, 0.65), 2.2)


class _MapPinControl extends Control:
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


func setup(p_player: ThirdPersonPlayer, p_inv: SurvivalInventory, p_clock: WorldClockWeather, p_store: ChunkDeltaStore, p_bp: WorldBlueprint, p_smp: TerrainSampler, p_org: FloatingOrigin) -> void:
	_player = p_player
	_inventory = p_inv
	_clock = p_clock
	_delta_store = p_store
	_blueprint = p_bp
	_sampler = p_smp
	_origin = p_org
	layer = 25

	if _inventory != null:
		_inventory.item_feedback.connect(_show_toast)
		_inventory.vitals_changed.connect(_on_vitals_changed)

	_init_3d_thumbnail_studio()
	_build_all_overlays()
	_build_usgs_topo_map()
	_redraw_saved_strokes()


func show_interaction_prompt(visible_dot: bool, hint_text: String = "") -> void:
	if _reticle_box == null or _interact_pill == null:
		return
	var hide_in_sheet: bool = (active_sheet != ActiveSheet.NONE)
	_reticle_box.visible = visible_dot and not hide_in_sheet
	_interact_pill.visible = (hint_text != "") and not hide_in_sheet
	if hint_text != "":
		var clean_hint: String = hint_text.replace("[E] ", "")
		_interact_lbl.text = clean_hint
		if _interact_key_icon != null:
			_interact_key_icon.visible = ("[E]" in hint_text)


func open_sheet(sheet: int) -> void:
	if _inventory == null:
		return
	if sheet == ActiveSheet.USGS_MAP and _inventory.is_one_handed_restricted():
		_show_toast("Hands full (carrying Duffel Bag) — press [H] to set it down first.")
		return

	if active_sheet == sheet:
		active_sheet = ActiveSheet.NONE
	else:
		active_sheet = sheet

	var any_open: bool = active_sheet != ActiveSheet.NONE
	_overlay_backdrop.visible = any_open
	_inv_root.visible = (active_sheet == ActiveSheet.BAG_INSPECT)
	_map_panel.visible = (active_sheet == ActiveSheet.USGS_MAP)
	_files_panel.visible = (active_sheet == ActiveSheet.LOGBOOK)
	_radio_panel.visible = (active_sheet == ActiveSheet.RADIO_FACE)
	_sync_header_tabs()

	if _player != null:
		_player.mouse_look_locked = any_open
		if not DisplayServer.get_name().contains("headless") and not OS.has_environment("NO_MOUSE_CAPTURE"):
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if any_open else Input.MOUSE_MODE_CAPTURED

	match active_sheet:
		ActiveSheet.BAG_INSPECT:
			_refresh_inventory_view()
		ActiveSheet.USGS_MAP:
			_refresh_map_lighting()
		ActiveSheet.LOGBOOK:
			_refresh_files_view()
		ActiveSheet.RADIO_FACE:
			_refresh_radio_panel()


func toggle_compass() -> void:
	if _inventory == null or not _inventory.has_compass:
		_show_toast("No Lensatic Compass yet — search wrecks or trail camps.")
		return
	compass_open = not compass_open
	_compass_panel.visible = compass_open


func _input(event: InputEvent) -> void:
	if active_sheet == ActiveSheet.NONE:
		return
	if not (event is InputEventKey):
		return
	var ek: InputEventKey = event as InputEventKey
	if not ek.pressed or ek.echo:
		return
	if ek.keycode == KEY_ESCAPE:
		open_sheet(ActiveSheet.NONE)
		get_viewport().set_input_as_handled()
	elif ek.keycode == KEY_Q:
		_cycle_header_tab(-1)
		get_viewport().set_input_as_handled()
	elif ek.keycode == KEY_E:
		if active_sheet == ActiveSheet.BAG_INSPECT and Input.is_key_pressed(KEY_SHIFT):
			_trigger_item_action(_selected_item_id)
		else:
			_cycle_header_tab(1)
		get_viewport().set_input_as_handled()
	elif ek.keycode == KEY_ENTER or ek.keycode == KEY_KP_ENTER:
		if active_sheet == ActiveSheet.BAG_INSPECT:
			_trigger_item_action(_selected_item_id)
			get_viewport().set_input_as_handled()
	elif active_sheet == ActiveSheet.BAG_INSPECT and ek.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_A, KEY_D, KEY_W, KEY_S]:
		var step_dir: int = -1 if ek.keycode in [KEY_LEFT, KEY_A, KEY_UP, KEY_W] else 1
		if ek.keycode in [KEY_UP, KEY_W]:
			step_dir = -3
		elif ek.keycode in [KEY_DOWN, KEY_S]:
			step_dir = 3
		_move_grid_selection(step_dir)
		get_viewport().set_input_as_handled()


func _move_grid_selection(delta_idx: int) -> void:
	var ids: Array[String] = []
	for s in _grid_slots:
		var sid: String = String(s["id"])
		if sid != "" and not sid in ids:
			ids.append(sid)
	if ids.is_empty():
		return
	var cur: int = ids.find(_selected_item_id)
	if cur == -1:
		cur = 0
	_selected_item_id = ids[posmod(cur + delta_idx, ids.size())]
	_refresh_inventory_view()


func _cycle_header_tab(dir: int) -> void:
	var order: Array[int] = [ActiveSheet.USGS_MAP, ActiveSheet.BAG_INSPECT, ActiveSheet.LOGBOOK]
	var idx: int = order.find(active_sheet)
	if idx == -1:
		idx = 1
	var next_idx: int = posmod(idx + dir, order.size())
	var target: int = order[next_idx]
	if target == ActiveSheet.USGS_MAP and _inventory != null and _inventory.is_one_handed_restricted():
		# Skip restricted map cleanly during keyboard cycle unless dropped
		_show_toast("Map requires both hands — [H] Drop Duffel first.")
		next_idx = posmod(next_idx + dir, order.size())
		target = order[next_idx]
	open_sheet(target)


func _process(delta: float) -> void:
	_step_3d_thumbnail_queue()

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_pill.visible = false

	if _clock_meta_lbl != null and _clock != null and active_sheet != ActiveSheet.NONE:
		_clock_meta_lbl.text = "%s  ·  %s  ·  %s" % [_clock.get_date_string(), _clock.get_time_string(), _clock.get_weather_string()]

	if compass_open and _player != null and _compass_dial != null and _origin != null:
		var wp := _origin.local_to_world(_player.global_position)
		var anom: float = 0.0
		if _sampler != null:
			var sp := _sampler.sample_point(wp.x, wp.z)
			anom = float(sp["anomaly"])
		var true_north_bearing: float = -_player.rotation.y
		var glitch: float = 0.0
		if anom > 0.25:
			var t: float = Time.get_ticks_msec() * 0.001
			glitch = anom * (0.45 * sin(t * 2.9) + 0.28 * cos(t * 6.3))
		_compass_dial.needle_rad = true_north_bearing + glitch
		_compass_dial.glitch_amount = anom
		_compass_dial.queue_redraw()

	if active_sheet == ActiveSheet.BAG_INSPECT and _ecg_panel is _ConditionECG:
		var ecg := _ecg_panel as _ConditionECG
		ecg.phase += delta * ecg.pulse_speed
		ecg.queue_redraw()

	if active_sheet == ActiveSheet.USGS_MAP:
		_refresh_map_lighting()


func _on_vitals_changed() -> void:
	if active_sheet == ActiveSheet.BAG_INSPECT:
		_refresh_inventory_view()


func _refresh_map_lighting() -> void:
	if _map_rect == null or _clock == null:
		return
	var darkness: float = _clock.get_darkness_factor()
	if _player != null and _player.flashlight_enabled and _inventory != null and _inventory.flashlight_battery > 1.0:
		_map_rect.modulate = Color(0.95, 0.93, 0.89)
	else:
		var f: float = lerpf(0.92, 0.32, darkness)
		_map_rect.modulate = Color(f * 0.94, f * 0.96, f * 1.02)
	if _map_player_pin != null:
		_update_map_pins()


func _sync_header_tabs() -> void:
	if _tab_map_btn == null:
		return
	var tabs := [ActiveSheet.USGS_MAP, ActiveSheet.BAG_INSPECT, ActiveSheet.LOGBOOK]
	DetourUITheme.style_tab_button(_tab_map_btn, active_sheet == ActiveSheet.USGS_MAP)
	DetourUITheme.style_tab_button(_tab_inv_btn, active_sheet == ActiveSheet.BAG_INSPECT)
	DetourUITheme.style_tab_button(_tab_files_btn, active_sheet == ActiveSheet.LOGBOOK or active_sheet == ActiveSheet.RADIO_FACE)
	for i in range(mini(3, _tab_dots.size())):
		var is_cur: bool = (active_sheet == tabs[i]) or (i == 2 and active_sheet == ActiveSheet.RADIO_FACE)
		_tab_dots[i].color = DetourUITheme.C_BONE if is_cur else Color(0.42, 0.45, 0.48, 0.65)
		_tab_dots[i].custom_minimum_size = Vector2(6, 6) if is_cur else Vector2(4, 4)


func _build_all_overlays() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Micro zero-HUD dot + interact pill
	_reticle_box = Control.new()
	_reticle_box.set_anchors_preset(Control.PRESET_CENTER)
	_reticle_box.visible = false
	_reticle_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_reticle_box)
	_reticle_dot = ColorRect.new()
	_reticle_dot.size = Vector2(4, 4)
	_reticle_dot.position = Vector2(-2, -2)
	_reticle_dot.color = Color(0.96, 0.96, 0.96, 0.85)
	_reticle_box.add_child(_reticle_dot)

	_interact_pill = PanelContainer.new()
	_interact_pill.anchor_left = 0.5; _interact_pill.anchor_right = 0.5
	_interact_pill.anchor_top = 0.58; _interact_pill.anchor_bottom = 0.58
	_interact_pill.offset_left = -190; _interact_pill.offset_right = 190
	_interact_pill.offset_top = 0; _interact_pill.offset_bottom = 36
	_interact_pill.visible = false
	_interact_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interact_pill.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.025, 0.03, 0.035, 0.82), Color(0.75, 0.78, 0.82, 0.45), 14, 6))
	root.add_child(_interact_pill)
	var ihb := HBoxContainer.new()
	ihb.alignment = BoxContainer.ALIGNMENT_CENTER
	ihb.add_theme_constant_override("separation", 8)
	_interact_pill.add_child(ihb)
	_interact_key_icon = TextureRect.new()
	_interact_key_icon.texture = DetourUITheme.key_tex("keyboard_e_outline")
	_interact_key_icon.custom_minimum_size = Vector2(22, 22)
	_interact_key_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_interact_key_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ihb.add_child(_interact_key_icon)
	_interact_lbl = Label.new()
	DetourUITheme.style_label(_interact_lbl, DetourUITheme.FONT_MONO, 13, DetourUITheme.C_BONE)
	ihb.add_child(_interact_lbl)

	# Subtle bottom event confirmation pill (fades cleanly, zero persistent HUD)
	_toast_pill = PanelContainer.new()
	_toast_pill.anchor_left = 0.5; _toast_pill.anchor_right = 0.5
	_toast_pill.anchor_top = 0.88; _toast_pill.anchor_bottom = 0.88
	_toast_pill.offset_left = -260; _toast_pill.offset_right = 260
	_toast_pill.offset_top = -18; _toast_pill.offset_bottom = 18
	_toast_pill.visible = false
	_toast_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_pill.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.02, 0.025, 0.03, 0.88), Color(0.62, 0.65, 0.68, 0.45), 14, 6))
	root.add_child(_toast_pill)
	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(_toast_lbl, DetourUITheme.FONT_MONO, 12, DetourUITheme.C_BONE)
	_toast_pill.add_child(_toast_lbl)

	# Full-screen Translucent RE3 Overlay Backdrop
	_overlay_backdrop = ColorRect.new()
	_overlay_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_backdrop.color = DetourUITheme.C_VIGNETTE
	_overlay_backdrop.visible = false
	root.add_child(_overlay_backdrop)

	# Top Centered RE3 Header: [Q] MAP • INVENTORY • FILES [E]
	var top_vbox := VBoxContainer.new()
	top_vbox.anchor_left = 0.25; top_vbox.anchor_right = 0.75
	top_vbox.anchor_top = 0.025; top_vbox.anchor_bottom = 0.105
	top_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_vbox.add_theme_constant_override("separation", 4)
	_overlay_backdrop.add_child(top_vbox)

	_header_bar = HBoxContainer.new()
	_header_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_header_bar.add_theme_constant_override("separation", 22)
	top_vbox.add_child(_header_bar)

	var q_wrap := HBoxContainer.new()
	q_wrap.add_theme_constant_override("separation", 6)
	var q_key := TextureRect.new()
	q_key.texture = DetourUITheme.key_tex("keyboard_q_outline")
	q_key.custom_minimum_size = Vector2(24, 24)
	q_key.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	q_key.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	q_wrap.add_child(q_key)
	_tab_map_btn = Button.new(); _tab_map_btn.text = "MAP"
	_tab_map_btn.pressed.connect(func(): active_sheet = ActiveSheet.NONE; open_sheet(ActiveSheet.USGS_MAP))
	q_wrap.add_child(_tab_map_btn)
	_header_bar.add_child(q_wrap)

	_tab_inv_btn = Button.new(); _tab_inv_btn.text = "INVENTORY"
	_tab_inv_btn.pressed.connect(func(): active_sheet = ActiveSheet.NONE; open_sheet(ActiveSheet.BAG_INSPECT))
	_header_bar.add_child(_tab_inv_btn)

	var e_wrap := HBoxContainer.new()
	e_wrap.add_theme_constant_override("separation", 6)
	_tab_files_btn = Button.new(); _tab_files_btn.text = "FILES"
	_tab_files_btn.pressed.connect(func(): active_sheet = ActiveSheet.NONE; open_sheet(ActiveSheet.LOGBOOK))
	e_wrap.add_child(_tab_files_btn)
	var e_key := TextureRect.new()
	e_key.texture = DetourUITheme.key_tex("keyboard_e_outline")
	e_key.custom_minimum_size = Vector2(24, 24)
	e_key.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	e_key.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	e_wrap.add_child(e_key)
	_header_bar.add_child(e_wrap)

	var dot_row := HBoxContainer.new()
	dot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dot_row.add_theme_constant_override("separation", 10)
	top_vbox.add_child(dot_row)
	for _di in range(3):
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(5, 5)
		d.color = DetourUITheme.C_DIM
		dot_row.add_child(d)
		_tab_dots.append(d)

	_clock_meta_lbl = Label.new()
	_clock_meta_lbl.anchor_left = 0.65; _clock_meta_lbl.anchor_right = 0.97
	_clock_meta_lbl.anchor_top = 0.032; _clock_meta_lbl.anchor_bottom = 0.075
	_clock_meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	DetourUITheme.style_label(_clock_meta_lbl, DetourUITheme.FONT_TECH, 12, DetourUITheme.C_DIM)
	_overlay_backdrop.add_child(_clock_meta_lbl)

	_build_re3_inventory_view()
	_build_usgs_map_panel()
	_build_files_panel()
	_build_radio_panel()
	_build_compass_widget(root)


func _build_re3_inventory_view() -> void:
	_inv_root = Control.new()
	_inv_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_inv_root.visible = false
	_overlay_backdrop.add_child(_inv_root)

	# 1. Left Minimalist Objectives & Load Weight (matches RE3 left edge text)
	var left_vb := VBoxContainer.new()
	left_vb.anchor_left = 0.04; left_vb.anchor_right = 0.28
	left_vb.anchor_top = 0.17; left_vb.anchor_bottom = 0.45
	left_vb.add_theme_constant_override("separation", 8)
	_inv_root.add_child(left_vb)

	_obj_title_lbl = Label.new()
	_obj_title_lbl.text = "> Escape the Detour Valley"
	DetourUITheme.style_label(_obj_title_lbl, DetourUITheme.FONT_MONO_BOLD, 14, DetourUITheme.C_BONE)
	left_vb.add_child(_obj_title_lbl)

	_obj_sub_lbl = Label.new()
	_obj_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_obj_sub_lbl, DetourUITheme.FONT_MONO, 12, DetourUITheme.C_SILVER)
	left_vb.add_child(_obj_sub_lbl)

	var sep_l := DetourUITheme.make_hairline(220.0, Color(0.55, 0.58, 0.62, 0.28))
	left_vb.add_child(sep_l)

	_load_lbl = Label.new()
	DetourUITheme.style_label(_load_lbl, DetourUITheme.FONT_TECH, 12, DetourUITheme.C_DIM)
	left_vb.add_child(_load_lbl)

	# 2. Center 4x4 Recessed Translucent Item Grid (anchored cleanly center!)
	var grid_holder := Control.new()
	grid_holder.anchor_left = 0.5; grid_holder.anchor_right = 0.5
	grid_holder.anchor_top = 0.14; grid_holder.anchor_bottom = 0.62
	grid_holder.offset_left = -168; grid_holder.offset_right = 168
	grid_holder.offset_top = 0; grid_holder.offset_bottom = 336
	_inv_root.add_child(grid_holder)

	const CELL_W: int = 80
	const CELL_H: int = 80
	const GAP: int = 5
	# Occupied cells: track which (col, row) are spanned by 2x1 items
	var occupied: Dictionary = {}
	var layout_defs: Array[Dictionary] = [
		{"col": 0, "row": 0, "span": 2, "id": "flashlight", "quick": "L"},
		{"col": 2, "row": 0, "span": 1, "id": "ration"},
		{"col": 3, "row": 0, "span": 1, "id": "water"},
		{"col": 0, "row": 1, "span": 1, "id": "medkit"},
		{"col": 1, "row": 1, "span": 1, "id": "flare", "quick": "D"},
		{"col": 2, "row": 1, "span": 1, "id": "battery"},
		{"col": 3, "row": 1, "span": 1, "id": "compass", "quick": "R"},
		{"col": 0, "row": 2, "span": 2, "id": "radio", "quick": "U"},
		{"col": 2, "row": 2, "span": 1, "id": "knife"},
		{"col": 3, "row": 2, "span": 1, "id": "tools"},
		{"col": 0, "row": 3, "span": 1, "id": "rucksack"},
		{"col": 1, "row": 3, "span": 1, "id": "duffel"},
		{"col": 2, "row": 3, "span": 1, "id": "diesel"},
		{"col": 3, "row": 3, "span": 1, "id": ""},
	]

	for spec in layout_defs:
		var c: int = int(spec["col"])
		var r: int = int(spec["row"])
		var sp: int = int(spec["span"])
		var iid: String = String(spec["id"])
		var px: float = float(c * (CELL_W + GAP))
		var py: float = float(r * (CELL_H + GAP))
		var pw: float = float(sp * CELL_W + (sp - 1) * GAP)
		var ph: float = float(CELL_H)

		var btn := Button.new()
		btn.position = Vector2(px, py)
		btn.size = Vector2(pw, ph)
		btn.flat = false
		grid_holder.add_child(btn)

		var icon_tr := TextureRect.new()
		icon_tr.anchor_left = 0.08; icon_tr.anchor_right = 0.92
		icon_tr.anchor_top = 0.10; icon_tr.anchor_bottom = 0.88
		icon_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(icon_tr)

		var qty_lbl := Label.new()
		qty_lbl.anchor_left = 0.50; qty_lbl.anchor_right = 0.94
		qty_lbl.anchor_top = 0.72; qty_lbl.anchor_bottom = 0.96
		qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		DetourUITheme.style_label(qty_lbl, DetourUITheme.FONT_TECH, 13, DetourUITheme.C_BONE)
		btn.add_child(qty_lbl)

		var eq_lbl := Label.new()
		eq_lbl.text = "E"
		eq_lbl.anchor_left = 0.74; eq_lbl.anchor_right = 0.94
		eq_lbl.anchor_top = 0.04; eq_lbl.anchor_bottom = 0.28
		eq_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		DetourUITheme.style_label(eq_lbl, DetourUITheme.FONT_HEADER, 14, DetourUITheme.C_EQUIPPED_GREEN)
		eq_lbl.visible = false
		btn.add_child(eq_lbl)

		var q_lbl := Label.new()
		q_lbl.anchor_left = 0.06; q_lbl.anchor_right = 0.45
		q_lbl.anchor_top = 0.04; q_lbl.anchor_bottom = 0.28
		DetourUITheme.style_label(q_lbl, DetourUITheme.FONT_MONO_BOLD, 10, DetourUITheme.C_SILVER)
		q_lbl.text = String(spec.get("quick", ""))
		btn.add_child(q_lbl)

		var slot_entry: Dictionary = {
			"id": iid,
			"span": sp,
			"btn": btn,
			"icon": icon_tr,
			"qty": qty_lbl,
			"eq": eq_lbl,
			"quick": String(spec.get("quick", "")),
		}
		_grid_slots.append(slot_entry)
		if iid != "":
			btn.mouse_entered.connect(func():
				_selected_item_id = iid
				_refresh_inventory_view()
			)
			btn.pressed.connect(func():
				if _selected_item_id == iid:
					_trigger_item_action(iid)
				else:
					_selected_item_id = iid
					_refresh_inventory_view()
			)
		for ci in range(sp):
			occupied[Vector2i(c + ci, r)] = true

	# 3. Right Side D-Pad Quick-Slot Cross (RE3 right half)
	var dpad_root := Control.new()
	dpad_root.anchor_left = 0.72; dpad_root.anchor_right = 0.96
	dpad_root.anchor_top = 0.25; dpad_root.anchor_bottom = 0.62
	_inv_root.add_child(dpad_root)

	var cross_center := Vector2(128.0, 122.0)
	var cross_dot := Label.new()
	cross_dot.text = "+"
	cross_dot.position = cross_center - Vector2(12, 16)
	cross_dot.custom_minimum_size = Vector2(24, 30)
	cross_dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(cross_dot, DetourUITheme.FONT_HEADER, 24, DetourUITheme.C_BONE)
	dpad_root.add_child(cross_dot)

	var quick_defs: Array[Dictionary] = [
		{"key": "up", "id": "radio", "ktxt": "[R] RADIO", "pos": cross_center + Vector2(-52, -92), "size": Vector2(104, 62)},
		{"key": "left", "id": "flashlight", "ktxt": "[F] TORCH", "pos": cross_center + Vector2(-114, -30), "size": Vector2(82, 60)},
		{"key": "right", "id": "compass", "ktxt": "[B] COMPASS", "pos": cross_center + Vector2(32, -30), "size": Vector2(82, 60)},
		{"key": "down", "id": "flare", "ktxt": "[Q] FLARE", "pos": cross_center + Vector2(-41, 32), "size": Vector2(82, 60)},
	]
	for qd in quick_defs:
		var qbtn := Button.new()
		qbtn.position = qd["pos"]
		qbtn.size = qd["size"]
		qbtn.add_theme_stylebox_override("normal", DetourUITheme.make_slot_style(false))
		qbtn.add_theme_stylebox_override("hover", DetourUITheme.make_slot_style(true))
		qbtn.add_theme_stylebox_override("pressed", DetourUITheme.make_slot_style(true))
		var iid: String = String(qd["id"])
		qbtn.pressed.connect(func(): _trigger_item_action(iid))
		dpad_root.add_child(qbtn)

		var qtr := TextureRect.new()
		qtr.anchor_left = 0.1; qtr.anchor_right = 0.9
		qtr.anchor_top = 0.06; qtr.anchor_bottom = 0.73
		qtr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		qtr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		qtr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		qbtn.add_child(qtr)

		var ql := Label.new()
		ql.text = String(qd["ktxt"])
		ql.anchor_left = 0.04; ql.anchor_right = 0.96
		ql.anchor_top = 0.72; ql.anchor_bottom = 0.98
		ql.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		DetourUITheme.style_label(ql, DetourUITheme.FONT_TECH, 10, DetourUITheme.C_BONE)
		qbtn.add_child(ql)
		_quick_nodes[qd["key"]] = {"id": iid, "btn": qbtn, "icon": qtr}

	# 4. Bottom Center Item Title + Hairline Divider + Description
	var desc_box := VBoxContainer.new()
	desc_box.anchor_left = 0.30; desc_box.anchor_right = 0.70
	desc_box.anchor_top = 0.68; desc_box.anchor_bottom = 0.90
	desc_box.add_theme_constant_override("separation", 5)
	_inv_root.add_child(desc_box)

	_desc_title_lbl = Label.new()
	_desc_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	DetourUITheme.style_label(_desc_title_lbl, DetourUITheme.FONT_HEADER, 20, DetourUITheme.C_BONE)
	desc_box.add_child(_desc_title_lbl)

	desc_box.add_child(DetourUITheme.make_hairline(420.0, Color(0.88, 0.90, 0.92, 0.55)))

	_desc_body_lbl = Label.new()
	_desc_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_desc_body_lbl, DetourUITheme.FONT_MONO, 13, DetourUITheme.C_SILVER)
	desc_box.add_child(_desc_body_lbl)

	# 5. Bottom-Left Medical ECG Waveform + FINE/CAUTION/DANGER
	var ecg_box := VBoxContainer.new()
	ecg_box.anchor_left = 0.04; ecg_box.anchor_right = 0.24
	ecg_box.anchor_top = 0.73; ecg_box.anchor_bottom = 0.93
	ecg_box.add_theme_constant_override("separation", 4)
	_inv_root.add_child(ecg_box)

	var ecg_ctrl := _ConditionECG.new()
	ecg_ctrl.custom_minimum_size = Vector2(170, 52)
	ecg_box.add_child(ecg_ctrl)
	_ecg_panel = ecg_ctrl

	_ecg_status_lbl = Label.new()
	DetourUITheme.style_label(_ecg_status_lbl, DetourUITheme.FONT_HEADER, 18, DetourUITheme.C_FINE_GREEN)
	ecg_box.add_child(_ecg_status_lbl)

	_ecg_vitals_lbl = Label.new()
	DetourUITheme.style_label(_ecg_vitals_lbl, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_DIM)
	ecg_box.add_child(_ecg_vitals_lbl)

	# 6. Bottom-Right Confirm / Close Keycap Prompts
	var foot_hb := HBoxContainer.new()
	foot_hb.anchor_left = 0.68; foot_hb.anchor_right = 0.97
	foot_hb.anchor_top = 0.87; foot_hb.anchor_bottom = 0.94
	foot_hb.alignment = BoxContainer.ALIGNMENT_END
	foot_hb.add_theme_constant_override("separation", 18)
	_inv_root.add_child(foot_hb)
	foot_hb.add_child(DetourUITheme.make_key_prompt("mouse_left_outline", "Use / Toggle", 22.0, DetourUITheme.C_BONE, 13))
	foot_hb.add_child(DetourUITheme.make_key_prompt("keyboard_tab_outline", "Close", 22.0, DetourUITheme.C_SILVER, 13))


func _refresh_inventory_view() -> void:
	if _inventory == null or _inv_root == null:
		return

	var tow_cnt: int = _delta_store.get_activated_tower_count() if _delta_store != null else 0
	var pwr_cnt: int = 0
	if _delta_store != null:
		for st in _delta_store.powered_sites.values():
			if bool(st.get("active", false)):
				pwr_cnt += 1
	_obj_sub_lbl.text = "RF Relays Online: %d / 3\nPowered Shelters: %d\nHead North past Quarantine." % [tow_cnt, pwr_cnt]
	_load_lbl.text = "Carry Load: %.1f kg%s\n%s" % [
		_inventory.get_total_weight_kg(),
		" (HEAVY)" if _inventory.is_overloaded() else "",
		"One-Handed (Duffel)" if _inventory.is_one_handed_restricted() else "Hands Free (Map Ready)"
	]

	for slot in _grid_slots:
		var iid: String = String(slot["id"])
		var btn: Button = slot["btn"]
		var icon_tr: TextureRect = slot["icon"]
		var qty_lbl: Label = slot["qty"]
		var eq_lbl: Label = slot["eq"]

		if iid == "":
			btn.add_theme_stylebox_override("normal", DetourUITheme.make_slot_style(false))
			btn.add_theme_stylebox_override("hover", DetourUITheme.make_slot_style(false))
			icon_tr.texture = null
			qty_lbl.text = ""
			eq_lbl.visible = false
			continue

		var is_sel: bool = (_selected_item_id == iid)
		var is_eq: bool = false
		var qty_txt: String = ""
		var has_it: bool = true

		match iid:
			"flashlight":
				qty_txt = "%.0f%%" % _inventory.flashlight_battery
				is_eq = _player != null and _player.flashlight_enabled and _inventory.flashlight_battery > 0.1
			"ration":
				qty_txt = str(_inventory.rations)
				has_it = _inventory.rations > 0
			"water":
				qty_txt = "%.1fL" % (_inventory.clean_water_liters + _inventory.raw_water_liters)
				has_it = (_inventory.clean_water_liters + _inventory.raw_water_liters) > 0.05
			"medkit":
				qty_txt = str(_inventory.medkits)
				has_it = _inventory.medkits > 0
			"flare":
				qty_txt = str(_inventory.road_flares)
				has_it = _inventory.road_flares > 0
			"battery":
				qty_txt = str(_inventory.batteries)
				has_it = _inventory.batteries > 0
			"compass":
				qty_txt = "ON" if compass_open else ("READY" if _inventory.has_compass else "--")
				has_it = _inventory.has_compass
				is_eq = compass_open
			"radio":
				qty_txt = "%.1f" % _inventory.radio_freq_mhz
				is_eq = _inventory.radio_enabled
			"knife":
				qty_txt = "OK"
			"tools":
				qty_txt = "P:%d" % _inventory.spark_plugs
			"rucksack":
				qty_txt = "WORN" if _inventory.has_rucksack else "DROP"
				is_eq = _inventory.has_rucksack
			"duffel":
				qty_txt = "HAND" if _inventory.has_duffel else "FREE"
				is_eq = _inventory.has_duffel
			"diesel":
				qty_txt = "%.0fL" % _inventory.diesel_liters
				has_it = _inventory.diesel_liters > 0.1

		btn.add_theme_stylebox_override("normal", DetourUITheme.make_slot_style(is_sel, is_eq))
		btn.add_theme_stylebox_override("hover", DetourUITheme.make_slot_style(true, is_eq))
		icon_tr.texture = _get_item_icon(iid)
		icon_tr.modulate = Color.WHITE if has_it else Color(0.42, 0.44, 0.46, 0.45)
		qty_lbl.text = qty_txt
		eq_lbl.visible = is_eq

	for qk in _quick_nodes.keys():
		var qd: Dictionary = _quick_nodes[qk]
		(qd["icon"] as TextureRect).texture = _get_item_icon(String(qd["id"]))

	_update_item_description(_selected_item_id)

	var hp: float = _inventory.health
	var cond_txt: String = "FINE"
	var cond_col: Color = DetourUITheme.C_FINE_GREEN
	var ecg_speed: float = 1.0
	if hp < 38.0:
		cond_txt = "DANGER"
		cond_col = DetourUITheme.C_DANGER_RED
		ecg_speed = 1.85
	elif hp < 72.0:
		cond_txt = "CAUTION"
		cond_col = DetourUITheme.C_CAUTION_AMBER
		ecg_speed = 1.35

	_ecg_status_lbl.text = "%s  (%.0f%%)" % [cond_txt, hp]
	_ecg_status_lbl.add_theme_color_override("font_color", cond_col)
	if _ecg_panel is _ConditionECG:
		var ec := _ecg_panel as _ConditionECG
		ec.ecg_color = cond_col
		ec.pulse_speed = ecg_speed
	_ecg_vitals_lbl.text = "HUNGER %.0f%% · THIRST %.0f%%\nWARMTH %.0f%% · AWAKE %.0fh" % [_inventory.hunger, _inventory.thirst, _inventory.warmth, _inventory.hours_awake]


func _update_item_description(iid: String) -> void:
	match iid:
		"flashlight":
			_desc_title_lbl.text = "6V Halogen Torch"
			_desc_body_lbl.text = "Battery %.0f%% (%d spare D-cells carried). Click to swap fresh battery when beam shifts amber." % [_inventory.flashlight_battery, _inventory.batteries]
		"ration":
			_desc_title_lbl.text = "Vacuum-Sealed Canned Rations (%d)" % _inventory.rations
			_desc_body_lbl.text = "High-calorie expedition rations. Restores +44% Hunger and +8% Energy immediately."
		"water":
			_desc_title_lbl.text = "Potable Water Canteen (%.1f L Clean / %.1f L Raw)" % [_inventory.clean_water_liters, _inventory.raw_water_liters]
			_desc_body_lbl.text = "Drinks 0.5 L clean water (+48% Thirst). Refill raw water from rivers [E] and boil at woodstoves."
		"medkit":
			_desc_title_lbl.text = "Emergency Trauma Kit (%d)" % _inventory.medkits
			_desc_body_lbl.text = "Sterile dressings and antiseptic spray. Closes lacerations and restores +42% Condition."
		"flare":
			_desc_title_lbl.text = "Magnesium Road Flare (%d)" % _inventory.road_flares
			_desc_body_lbl.text = "Waterproof high-intensity signal flare [Q]. Ignites instantly in torrential rain to mark dark trails."
		"battery":
			_desc_title_lbl.text = "Heavy Duty 6V Cell (%d)" % _inventory.batteries
			_desc_body_lbl.text = "Rubberized weatherproof cell for halogen torch. Click to load full 100% power."
		"compass":
			_desc_title_lbl.text = "Silva Lensatic Compass"
			_desc_body_lbl.text = "Unlocked inside wreckage/camps. Click or press [B] to toggle bearing needle; drifts in magnetic anomalies." if _inventory.has_compass else "NOT RECOVERED YET · Search crashed forestry trucks or ranger camps."
		"radio":
			_desc_title_lbl.text = "RF-1994 Tactical Cassette Radio"
			_desc_body_lbl.text = "Current Frequency %.2f MHz. Open [R] Tuner Panel to sweep for active relay towers." % _inventory.radio_freq_mhz
		"knife":
			_desc_title_lbl.text = "Carbon Steel Field Knife"
			_desc_body_lbl.text = "Press [X] near forest trunks to carve high-visibility trail blazes persisted across chunks."
		"tools":
			_desc_title_lbl.text = "Mechanic's Roll & Spark Plugs (%d)" % _inventory.spark_plugs
			_desc_body_lbl.text = "Required alongside Diesel Cans to restore dead generators at Safe Houses and Relay Stations."
		"rucksack":
			_desc_title_lbl.text = "Expedition Rucksack (%s)" % ("Equipped" if _inventory.has_rucksack else "Dropped")
			_desc_body_lbl.text = "Press [G] (or click) to drop rucksack in the world and dramatically boost sprint stamina."
		"duffel":
			_desc_title_lbl.text = "Gear Duffel Bag (%s)" % ("In Off-Hand" if _inventory.has_duffel else "Dropped Nearby")
			_desc_body_lbl.text = "Holding Duffel locks one hand — press [H] to set down before unfolding the USGS Paper Map [M]."
		"diesel":
			_desc_title_lbl.text = "5L Diesel Jerrycan (%.1f L)" % _inventory.diesel_liters
			_desc_body_lbl.text = "Siphoned generator fuel. Approach dead sanctuary or relay generators and press [E] to fuel."


func _trigger_item_action(iid: String) -> void:
	if _inventory == null:
		return
	match iid:
		"flashlight":
			if _inventory.flashlight_battery < 85.0 and _inventory.batteries > 0:
				_inventory.swap_battery()
			elif _player != null:
				_player.flashlight_enabled = not _player.flashlight_enabled
		"ration":
			_inventory.eat_ration()
		"water":
			_inventory.drink_water()
		"medkit":
			_inventory.use_medkit()
		"battery":
			_inventory.swap_battery()
		"flare":
			if _player != null:
				open_sheet(ActiveSheet.NONE)
				var wic := _player.get_parent().get_node_or_null("WorldInteractionController")
				if wic != null and wic.has_method("throw_road_flare"):
					wic.throw_road_flare()
				return
		"compass":
			toggle_compass()
		"radio":
			active_sheet = ActiveSheet.NONE
			open_sheet(ActiveSheet.RADIO_FACE)
			return
		"knife":
			if _player != null:
				open_sheet(ActiveSheet.NONE)
				var wic := _player.get_parent().get_node_or_null("WorldInteractionController")
				if wic != null and wic.has_method("carve_tree_blaze"):
					wic.carve_tree_blaze()
				return
		"rucksack":
			if _player != null:
				var wic := _player.get_parent().get_node_or_null("WorldInteractionController")
				if wic != null and wic.has_method("toggle_drop_bag"):
					wic.toggle_drop_bag("rucksack")
		"duffel":
			if _player != null:
				var wic := _player.get_parent().get_node_or_null("WorldInteractionController")
				if wic != null and wic.has_method("toggle_drop_bag"):
					wic.toggle_drop_bag("duffel")
	_refresh_inventory_view()


func _init_3d_thumbnail_studio() -> void:
	_thumb_vp = SubViewport.new()
	_thumb_vp.size = Vector2i(160, 160)
	_thumb_vp.transparent_bg = true
	_thumb_vp.own_world_3d = true
	_thumb_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_thumb_vp)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.76, 0.80, 0.86)
	env.ambient_light_energy = 1.90
	var we := WorldEnvironment.new()
	we.environment = env
	_thumb_vp.add_child(we)

	var key_lt := DirectionalLight3D.new()
	key_lt.rotation_degrees = Vector3(-42, 34, 0)
	key_lt.light_energy = 2.15
	_thumb_vp.add_child(key_lt)

	var fill_lt := DirectionalLight3D.new()
	fill_lt.rotation_degrees = Vector3(-12, 165, 0)
	fill_lt.light_energy = 1.35
	_thumb_vp.add_child(fill_lt)

	var rim_lt := DirectionalLight3D.new()
	rim_lt.rotation_degrees = Vector3(22, -145, 0)
	rim_lt.light_color = Color(0.78, 0.88, 1.0)
	rim_lt.light_energy = 1.25
	_thumb_vp.add_child(rim_lt)

	_thumb_cam = Camera3D.new()
	_thumb_cam.fov = 34.0
	_thumb_cam.transform = Transform3D(Basis.looking_at(Vector3(0.0, -0.20, -2.30), Vector3.UP), Vector3(0.0, 0.20, 2.30))
	_thumb_vp.add_child(_thumb_cam)

	_thumb_stage = Node3D.new()
	_thumb_vp.add_child(_thumb_stage)

	for iid in ["flashlight", "ration", "water", "medkit", "flare", "battery", "compass", "radio", "knife", "tools", "diesel", "rucksack", "duffel"]:
		_thumb_queue.append({"id": iid})


func _get_item_icon(iid: String) -> Texture2D:
	if _thumb_cache.has(iid):
		return _thumb_cache[iid]
	var svg_name: String = String(FALLBACK_SVG.get(iid, "backpack.svg"))
	return DetourUITheme.icon_tex(svg_name)


func _step_3d_thumbnail_queue() -> void:
	if DisplayServer.get_name().contains("headless"):
		_thumb_queue.clear()
		return
	if not _thumb_inflight.is_empty():
		_thumb_wait_frames -= 1
		if _thumb_wait_frames <= 0:
			var iid: String = String(_thumb_inflight["id"])
			var tex_img: Image = _thumb_vp.get_texture().get_image()
			if tex_img != null and not tex_img.is_empty():
				var found_alpha: bool = false
				for sy in range(0, tex_img.get_height(), 16):
					for sx in range(0, tex_img.get_width(), 16):
						if tex_img.get_pixel(sx, sy).a > 0.05:
							found_alpha = true
							break
					if found_alpha:
						break
				if found_alpha:
					_thumb_cache[iid] = ImageTexture.create_from_image(tex_img)
					if active_sheet == ActiveSheet.BAG_INSPECT:
						_refresh_inventory_view()
			_thumb_inflight.clear()
		return

	if _thumb_queue.is_empty() or _thumb_stage == null:
		return

	var next_item: Dictionary = _thumb_queue.pop_front()
	var item_id: String = String(next_item["id"])
	for c in _thumb_stage.get_children():
		c.queue_free()

	var model_root := _instantiate_studio_item(item_id)
	if model_root == null:
		return
	_thumb_stage.add_child(model_root)
	_center_and_frame_studio_node(model_root, item_id in ["flashlight", "radio"])
	_thumb_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_thumb_inflight = next_item
	_thumb_wait_frames = 2


func _instantiate_studio_item(iid: String) -> Node3D:
	if PROP_GLTF_PATHS.has(iid):
		var path: String = String(PROP_GLTF_PATHS[iid])
		var ps: PackedScene = load(path) as PackedScene
		if ps != null:
			return ps.instantiate() as Node3D

	# Clean procedural PBR 3D studio props with online Poly Haven / CC0 textures for items without dedicated GLTF
	var holder := Node3D.new()
	if iid == "flare":
		var tube := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.14; cm.bottom_radius = 0.14; cm.height = 1.05
		tube.mesh = cm
		tube.material_override = ForestMaterials.build_dark_metal_material(Color(0.76, 0.14, 0.10), 0.35, 0.15)
		holder.add_child(tube)
		var cap := MeshInstance3D.new()
		var ccm := CylinderMesh.new(); ccm.top_radius = 0.155; ccm.bottom_radius = 0.155; ccm.height = 0.18
		cap.mesh = ccm; cap.position = Vector3(0, 0.56, 0)
		cap.material_override = ForestMaterials.build_dark_metal_material(Color(0.78, 0.62, 0.28), 0.3, 0.85)
		holder.add_child(cap)
	elif iid == "rucksack" or iid == "duffel":
		var tex_res: Texture2D = DetourUITheme.tex(DetourUITheme.TEX_LEATHER)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex_res
		mat.albedo_color = Color(0.28, 0.36, 0.24) if iid == "rucksack" else Color(0.45, 0.34, 0.24)
		mat.roughness = 0.78
		var body := MeshInstance3D.new()
		if iid == "rucksack":
			var bm := BoxMesh.new(); bm.size = Vector3(0.68, 0.88, 0.42)
			body.mesh = bm
		else:
			var cm := CylinderMesh.new(); cm.top_radius = 0.32; cm.bottom_radius = 0.32; cm.height = 1.05
			body.mesh = cm; body.rotation.z = PI * 0.5
		body.material_override = mat
		holder.add_child(body)
	return holder


func _center_and_frame_studio_node(n: Node3D, is_wide: bool) -> void:
	var aabb := AABB()
	var has_aabb: bool = false
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			var ma := (cur as MeshInstance3D).mesh.get_aabb()
			var xf: Transform3D = Transform3D.IDENTITY
			var p: Node = cur
			while p != null and p != n:
				if p is Node3D:
					xf = (p as Node3D).transform * xf
				p = p.get_parent()
			for corner_i in 8:
				var wp: Vector3 = xf * ma.get_endpoint(corner_i)
				if not has_aabb:
					aabb = AABB(wp, Vector3.ZERO)
					has_aabb = true
				else:
					aabb = aabb.expand(wp)
		for ch in cur.get_children():
			stack.append(ch)
	if not has_aabb:
		return
	var max_dim: float = maxf(0.01, maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z)))
	var target_span: float = 1.18 if is_wide else 0.98
	var sc: float = target_span / max_dim
	n.scale = Vector3.ONE * sc
	n.position = -aabb.get_center() * sc
	n.rotation_degrees = Vector3(18.0, -34.0, 10.0)


func _build_usgs_topo_map() -> void:
	const M := 512
	var paper_tex: Texture2D = DetourUITheme.tex(DetourUITheme.TEX_CRINKLED_MAP)
	if paper_tex != null:
		_map_base_img = paper_tex.get_image().duplicate()
		if _map_base_img.is_compressed():
			_map_base_img.decompress()
		_map_base_img.resize(M, M, Image.INTERPOLATE_BILINEAR)
		_map_base_img.convert(Image.FORMAT_RGBA8)
	else:
		_map_base_img = Image.create(M, M, false, Image.FORMAT_RGBA8)
		_map_base_img.fill(Color(0.84, 0.80, 0.72))

	for py in range(M):
		for px in range(M):
			var c: Color = _map_base_img.get_pixel(px, py)
			var balanced: Color = c.lerp(Color(0.84, 0.80, 0.72, 1.0), 0.52)
			_map_base_img.set_pixel(px, py, Color(balanced.r * 0.94 + 0.03, balanced.g * 0.91 + 0.02, balanced.b * 0.84 + 0.01, 1.0))

	if _sampler != null and _blueprint != null:
		var step_m: float = WorldBlueprint.WORLD_SIZE / float(M)
		var hgrid := PackedFloat32Array()
		hgrid.resize(M * M)
		for gy in range(M):
			var wz: float = -WorldBlueprint.HALF_WORLD + (float(gy) + 0.5) * step_m
			for gx in range(M):
				var wx: float = -WorldBlueprint.HALF_WORLD + (float(gx) + 0.5) * step_m
				hgrid[gy * M + gx] = _sampler.get_height(wx, wz)

		for gy in range(1, M - 1):
			for gx in range(1, M - 1):
				var h0: float = hgrid[gy * M + gx]
				var band: int = int(floor(h0 / 16.0))
				var bx: int = int(floor(hgrid[gy * M + gx + 1] / 16.0))
				var by: int = int(floor(hgrid[(gy + 1) * M + gx] / 16.0))
				if band != bx or band != by:
					var base_c: Color = _map_base_img.get_pixel(gx, gy)
					var col_tint: Color = base_c.lerp(Color(0.32, 0.25, 0.16), 0.58 if band % 3 == 0 else 0.30)
					_map_base_img.set_pixel(gx, gy, col_tint)

		for rp in _blueprint.river_paths:
			_draw_map_polyline(_map_base_img, rp, step_m, Color(0.14, 0.36, 0.56, 0.88), 2)
		for r in _blueprint.routes:
			var rkind: int = int(r["kind"])
			var col := Color(0.24, 0.20, 0.16) if rkind == WorldBlueprint.RouteKind.HIGHWAY_PAVED else (Color(0.36, 0.24, 0.14) if rkind == WorldBlueprint.RouteKind.RAIL_SPUR else Color(0.46, 0.40, 0.32))
			_draw_map_polyline(_map_base_img, r["points"], step_m, col, 2 if rkind == WorldBlueprint.RouteKind.HIGHWAY_PAVED else 1)

	_map_base_tex = ImageTexture.create_from_image(_map_base_img)
	_map_draw_img = Image.create(M, M, false, Image.FORMAT_RGBA8)
	_map_draw_img.fill(Color(0, 0, 0, 0))
	_map_draw_tex = ImageTexture.create_from_image(_map_draw_img)
	if _map_rect != null:
		_map_rect.texture = _map_base_tex
		(_map_rect.get_node_or_null("GreaseLayer") as TextureRect).texture = _map_draw_tex


func _draw_map_polyline(img: Image, pts: Array, step_m: float, col: Color, radius: int) -> void:
	for i in range(pts.size() - 1):
		var a := Vector2((pts[i].x + WorldBlueprint.HALF_WORLD) / step_m, (pts[i].y + WorldBlueprint.HALF_WORLD) / step_m)
		var b := Vector2((pts[i + 1].x + WorldBlueprint.HALF_WORLD) / step_m, (pts[i + 1].y + WorldBlueprint.HALF_WORLD) / step_m)
		var steps: int = maxi(1, int(a.distance_to(b)))
		for s in range(steps + 1):
			var p: Vector2 = a.lerp(b, float(s) / float(steps))
			for dy in range(-radius, radius + 1):
				for dx in range(-radius, radius + 1):
					var ix: int = clampi(int(p.x) + dx, 0, img.get_width() - 1)
					var iy: int = clampi(int(p.y) + dy, 0, img.get_height() - 1)
					img.set_pixel(ix, iy, col)


func _on_map_gui_input(event: InputEvent) -> void:
	if _map_draw_img == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_is_drawing_map = true
				var p := _local_pos_to_map_px(mb.position)
				_last_draw_px = p
				if _delta_store != null and _inventory != null:
					_delta_store.map_strokes.append({"color_idx": _inventory.active_pencil_color, "points": [p]})
				_paint_pencil_dot(p)
			else:
				_is_drawing_map = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var p2 := _local_pos_to_map_px(mb.position)
			var col_x: Color = _pencil_color(_inventory.active_pencil_color if _inventory != null else 0)
			if _delta_store != null and _inventory != null:
				_delta_store.map_strokes.append({"color_idx": _inventory.active_pencil_color, "points": [p2], "stamp": "X"})
			_stamp_x_mark(p2, col_x)
	elif event is InputEventMouseMotion and _is_drawing_map:
		var mm := event as InputEventMouseMotion
		var p := _local_pos_to_map_px(mm.position)
		if p != _last_draw_px:
			var col_s: Color = _pencil_color(_inventory.active_pencil_color if _inventory != null else 0)
			_paint_pencil_line(_last_draw_px, p, col_s)
			if _delta_store != null and not _delta_store.map_strokes.is_empty():
				_delta_store.map_strokes[-1]["points"].append(p)
			_last_draw_px = p


func _local_pos_to_map_px(pos: Vector2) -> Vector2i:
	var sx: float = pos.x / maxf(1.0, _map_rect.size.x)
	var sy: float = pos.y / maxf(1.0, _map_rect.size.y)
	return Vector2i(clampi(int(sx * 512.0), 0, 511), clampi(int(sy * 512.0), 0, 511))


func _pencil_color(idx: int) -> Color:
	match idx:
		0: return Color(0.86, 0.16, 0.14, 0.94)
		1: return Color(0.14, 0.34, 0.84, 0.94)
		_: return Color(0.92, 0.72, 0.14, 0.94)


func _paint_pencil_dot(p: Vector2i, override_col: Color = Color(-1, 0, 0, 0)) -> void:
	var col: Color = override_col if override_col.r >= 0.0 else _pencil_color(_inventory.active_pencil_color if _inventory != null else 0)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			_map_draw_img.set_pixel(clampi(p.x + dx, 0, 511), clampi(p.y + dy, 0, 511), col)
	_map_draw_tex.update(_map_draw_img)


func _paint_pencil_line(a: Vector2i, b: Vector2i, col: Color) -> void:
	var dist: int = maxi(1, int(Vector2(a).distance_to(Vector2(b))))
	for s in range(dist + 1):
		var p: Vector2 = Vector2(a).lerp(Vector2(b), float(s) / float(dist))
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				_map_draw_img.set_pixel(clampi(int(p.x) + dx, 0, 511), clampi(int(p.y) + dy, 0, 511), col)
	_map_draw_tex.update(_map_draw_img)


func _stamp_x_mark(p: Vector2i, col: Color) -> void:
	_paint_pencil_line(p + Vector2i(-7, -7), p + Vector2i(7, 7), col)
	_paint_pencil_line(p + Vector2i(-7, 7), p + Vector2i(7, -7), col)
	_paint_pencil_line(p + Vector2i(-6, -7), p + Vector2i(8, 7), col)


func _redraw_saved_strokes() -> void:
	if _map_draw_img == null or _delta_store == null:
		return
	_map_draw_img.fill(Color(0, 0, 0, 0))
	for st in _delta_store.map_strokes:
		var col: Color = _pencil_color(int(st.get("color_idx", 0)))
		var pts: Array = st.get("points", [])
		if String(st.get("stamp", "")) == "X" and not pts.is_empty():
			_stamp_x_mark(Vector2i(pts[0]), col)
		elif pts.size() == 1:
			_paint_pencil_dot(Vector2i(pts[0]), col)
		else:
			for i in range(pts.size() - 1):
				_paint_pencil_line(Vector2i(pts[i]), Vector2i(pts[i + 1]), col)
	_map_draw_tex.update(_map_draw_img)


func _update_map_pins() -> void:
	var pin := _map_player_pin as _MapPinControl
	if pin == null or _blueprint == null:
		return
	var map_sz := _map_rect.size
	var w_to_m := func(w: Vector3) -> Vector2:
		return Vector2((w.x + WorldBlueprint.HALF_WORLD) / WorldBlueprint.WORLD_SIZE * map_sz.x, (w.z + WorldBlueprint.HALF_WORLD) / WorldBlueprint.WORLD_SIZE * map_sz.y)
	pin.crash_px = w_to_m.call(_blueprint.crash_site_pos)
	pin.marker_pos = Vector2.ZERO
	if _blueprint != null and not _delta_store.discovered_clues.is_empty():
		pin.marker_pos = w_to_m.call(_blueprint.finale_cache_pos)
	pin.tower_pxs.clear()
	if _delta_store != null:
		for tid in _delta_store.activated_towers.keys():
			pin.tower_pxs.append(w_to_m.call(_delta_store.activated_towers[tid]["pos"]))
	pin.queue_redraw()
	if _player != null and _origin != null and _map_coord_lbl != null:
		var wp := _origin.local_to_world(_player.global_position)
		_map_coord_lbl.text = "APPROX SECTOR %.1fN · %.1fE (No GPS)" % [(-wp.z + WorldBlueprint.HALF_WORLD) * 0.001, (wp.x + WorldBlueprint.HALF_WORLD) * 0.001]


func _build_usgs_map_panel() -> void:
	_map_panel = PanelContainer.new()
	_map_panel.anchor_left = 0.08; _map_panel.anchor_right = 0.92
	_map_panel.anchor_top = 0.13; _map_panel.anchor_bottom = 0.92
	_map_panel.visible = false
	_map_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.03, 0.035, 0.042, 0.90), DetourUITheme.C_BORDER_SUBTLE, 20, 16))
	_overlay_backdrop.add_child(_map_panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 20)
	_map_panel.add_child(hb)

	var left_map := AspectRatioContainer.new()
	left_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_map.size_flags_stretch_ratio = 1.65
	left_map.stretch_mode = AspectRatioContainer.STRETCH_FIT
	hb.add_child(left_map)

	_map_rect = TextureRect.new()
	_map_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_map_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_rect.mouse_default_cursor_shape = Control.CURSOR_CROSS
	_map_rect.gui_input.connect(_on_map_gui_input)
	left_map.add_child(_map_rect)

	var g_layer := TextureRect.new()
	g_layer.name = "GreaseLayer"
	g_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	g_layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_rect.add_child(g_layer)

	_map_player_pin = _MapPinControl.new()
	_map_player_pin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_player_pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_rect.add_child(_map_player_pin)

	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.size_flags_stretch_ratio = 0.85
	side.add_theme_constant_override("separation", 10)
	hb.add_child(side)

	var t_lbl := Label.new()
	t_lbl.text = "CASCADE QUADRANGLE · 1:50,000"
	DetourUITheme.style_label(t_lbl, DetourUITheme.FONT_HEADER, 18, DetourUITheme.C_BONE)
	side.add_child(t_lbl)
	_map_coord_lbl = Label.new()
	DetourUITheme.style_label(_map_coord_lbl, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_SILVER)
	side.add_child(_map_coord_lbl)
	side.add_child(DetourUITheme.make_hairline(240.0, Color(0.5, 0.55, 0.60, 0.35)))

	var p_lbl := Label.new()
	p_lbl.text = "GREASE PENCIL MARKERS"
	DetourUITheme.style_label(p_lbl, DetourUITheme.FONT_MONO_BOLD, 12, DetourUITheme.C_SILVER)
	side.add_child(p_lbl)
	var phb := HBoxContainer.new()
	phb.add_theme_constant_override("separation", 6)
	side.add_child(phb)
	var pnames := ["RED [X]", "BLUE ROUTE", "YELLOW"]
	for pi in range(3):
		var b := Button.new(); b.text = pnames[pi]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DetourUITheme.style_clean_button(b, _pencil_color(pi), 11)
		var ci: int = pi
		b.pressed.connect(func():
			if _inventory != null:
				_inventory.active_pencil_color = ci
		)
		phb.add_child(b)
		_map_pencil_btns.append(b)

	var clr_btn := Button.new(); clr_btn.text = "ERASE RECENT MARK"
	DetourUITheme.style_clean_button(clr_btn, DetourUITheme.C_CAUTION_AMBER, 11)
	clr_btn.pressed.connect(func():
		if _delta_store != null and not _delta_store.map_strokes.is_empty():
			_delta_store.map_strokes.pop_back()
			_redraw_saved_strokes()
	)
	side.add_child(clr_btn)

	side.add_spacer(false)
	side.add_child(DetourUITheme.make_key_prompt("mouse_left_outline", "Draw Pencil Route", 20.0))
	side.add_child(DetourUITheme.make_key_prompt("mouse_right_outline", "Stamp 'X' Hazard", 20.0))
	side.add_child(DetourUITheme.make_key_prompt("keyboard_m_outline", "Fold Paper Map", 20.0))


func _build_files_panel() -> void:
	_files_panel = PanelContainer.new()
	_files_panel.anchor_left = 0.08; _files_panel.anchor_right = 0.92
	_files_panel.anchor_top = 0.13; _files_panel.anchor_bottom = 0.92
	_files_panel.visible = false
	_files_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.03, 0.035, 0.042, 0.90), DetourUITheme.C_BORDER_SUBTLE, 20, 16))
	_overlay_backdrop.add_child(_files_panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 20)
	_files_panel.add_child(hb)

	# Left Document Index List
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 0.72
	left_col.add_theme_constant_override("separation", 6)
	hb.add_child(left_col)

	var hdr := Label.new()
	hdr.text = "RECOVERED LOGS & RADIO MEMOS"
	DetourUITheme.style_label(hdr, DetourUITheme.FONT_HEADER, 16, DetourUITheme.C_BONE)
	left_col.add_child(hdr)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(sc)
	_file_list_box = VBoxContainer.new()
	_file_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_file_list_box.add_theme_constant_override("separation", 4)
	sc.add_child(_file_list_box)

	var radio_jump := Button.new()
	radio_jump.text = "[R] OPEN HANDHELD RADIO TUNER"
	DetourUITheme.style_clean_button(radio_jump, DetourUITheme.C_FINE_GREEN, 12)
	radio_jump.pressed.connect(func(): active_sheet = ActiveSheet.NONE; open_sheet(ActiveSheet.RADIO_FACE))
	left_col.add_child(radio_jump)

	# Right Document Archival Sheet (online CC0 ambientCG Paper003 seamless texture)
	var sheet_panel := PanelContainer.new()
	sheet_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_panel.size_flags_stretch_ratio = 1.25
	sheet_panel.clip_contents = true
	sheet_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.86, 0.83, 0.78, 0.98), Color(0.32, 0.29, 0.25, 0.88), 0, 0))
	hb.add_child(sheet_panel)

	var paper_bg := TextureRect.new()
	paper_bg.texture = DetourUITheme.tex(DetourUITheme.TEX_PAPER_SHEET)
	paper_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper_bg.stretch_mode = TextureRect.STRETCH_SCALE
	paper_bg.modulate = Color(0.96, 0.94, 0.90, 0.55)
	sheet_panel.add_child(paper_bg)

	var paper_mc := MarginContainer.new()
	paper_mc.add_theme_constant_override("margin_left", 28)
	paper_mc.add_theme_constant_override("margin_right", 28)
	paper_mc.add_theme_constant_override("margin_top", 24)
	paper_mc.add_theme_constant_override("margin_bottom", 24)
	sheet_panel.add_child(paper_mc)

	var doc_vb := VBoxContainer.new()
	doc_vb.add_theme_constant_override("separation", 8)
	paper_mc.add_child(doc_vb)

	_file_detail_meta_lbl = Label.new()
	DetourUITheme.style_label(_file_detail_meta_lbl, DetourUITheme.FONT_TECH, 12, Color(0.36, 0.30, 0.24))
	doc_vb.add_child(_file_detail_meta_lbl)

	_file_detail_title_lbl = Label.new()
	DetourUITheme.style_label(_file_detail_title_lbl, DetourUITheme.FONT_STAMP, 20, Color(0.14, 0.12, 0.10))
	doc_vb.add_child(_file_detail_title_lbl)

	doc_vb.add_child(DetourUITheme.make_hairline(360.0, Color(0.25, 0.22, 0.18, 0.45)))

	_file_detail_body = RichTextLabel.new()
	_file_detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_file_detail_body.add_theme_font_override("normal_font", DetourUITheme.font(DetourUITheme.FONT_MONO))
	_file_detail_body.add_theme_font_size_override("normal_font_size", 14)
	_file_detail_body.add_theme_color_override("default_color", Color(0.18, 0.16, 0.14))
	doc_vb.add_child(_file_detail_body)


func _refresh_files_view() -> void:
	if _file_list_box == null or _delta_store == null:
		return
	for c in _file_list_box.get_children():
		c.queue_free()
	var entries: Array = _delta_store.logbook_entries
	if entries.is_empty():
		return
	_selected_log_idx = clampi(_selected_log_idx, 0, entries.size() - 1)
	for i in range(entries.size()):
		var ent: Dictionary = entries[i]
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "%02d · %s" % [i + 1, String(ent.get("title", "LOG"))]
		DetourUITheme.style_clean_button(btn, DetourUITheme.C_BONE if i == _selected_log_idx else DetourUITheme.C_BORDER_SUBTLE, 12)
		var idx: int = i
		btn.pressed.connect(func():
			_selected_log_idx = idx
			_refresh_files_view()
		)
		_file_list_box.add_child(btn)

	var sel: Dictionary = entries[_selected_log_idx]
	_file_detail_meta_lbl.text = "%s  ·  %s  ·  WEATHER: %s" % [sel.get("date", ""), sel.get("time", ""), sel.get("weather", "")]
	_file_detail_title_lbl.text = String(sel.get("title", ""))
	_file_detail_body.text = "\n" + String(sel.get("body", ""))


func _build_radio_panel() -> void:
	_radio_panel = PanelContainer.new()
	_radio_panel.anchor_left = 0.24; _radio_panel.anchor_right = 0.76
	_radio_panel.anchor_top = 0.22; _radio_panel.anchor_bottom = 0.78
	_radio_panel.visible = false
	_radio_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.035, 0.040, 0.048, 0.94), Color(0.55, 0.58, 0.62, 0.65), 24, 20))
	_overlay_backdrop.add_child(_radio_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_radio_panel.add_child(vb)

	var title := Label.new()
	title.text = "RF-1994 FIELD TRANSCEIVER · VHF BAND"
	DetourUITheme.style_label(title, DetourUITheme.FONT_HEADER, 18, DetourUITheme.C_BONE)
	vb.add_child(title)

	_radio_freq_lbl = Label.new()
	_radio_freq_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(_radio_freq_lbl, DetourUITheme.FONT_TECH, 34, DetourUITheme.C_FINE_GREEN)
	vb.add_child(_radio_freq_lbl)

	var tune_hb := HBoxContainer.new()
	tune_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	tune_hb.add_theme_constant_override("separation", 12)
	vb.add_child(tune_hb)
	for step_val in [-0.25, -0.05, 0.05, 0.25]:
		var btn := Button.new()
		btn.text = "%+.2f MHz" % step_val
		DetourUITheme.style_clean_button(btn, DetourUITheme.C_BONE, 12)
		var dv: float = step_val
		btn.pressed.connect(func():
			if _inventory != null:
				_inventory.radio_freq_mhz = clampf(_inventory.radio_freq_mhz + dv, 146.00, 152.00)
				_refresh_radio_panel()
		)
		tune_hb.add_child(btn)

	_radio_lock_bar = ProgressBar.new()
	_radio_lock_bar.max_value = 100.0
	_radio_lock_bar.custom_minimum_size = Vector2(0, 14)
	vb.add_child(_radio_lock_bar)

	_radio_status_lbl = Label.new()
	_radio_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_radio_status_lbl, DetourUITheme.FONT_MONO, 13, DetourUITheme.C_SILVER)
	vb.add_child(_radio_status_lbl)

	var tog := Button.new(); tog.text = "TOGGLE AUDIO CARRIER"
	DetourUITheme.style_clean_button(tog, DetourUITheme.C_CAUTION_AMBER, 12)
	tog.pressed.connect(func():
		if _inventory != null:
			_inventory.radio_enabled = not _inventory.radio_enabled
			_refresh_radio_panel()
	)
	vb.add_child(tog)


func _refresh_radio_panel() -> void:
	if _inventory == null or _radio_freq_lbl == null:
		return
	var f: float = _inventory.radio_freq_mhz
	_radio_freq_lbl.text = "%.2f MHz" % f
	var match_txt: String = "STATIC CARRIER — Sweep 148.20..150.90 MHz for powered relay locks."
	var sig_val: float = 12.0
	if _delta_store != null:
		for tid in _delta_store.activated_towers.keys():
			var t: Dictionary = _delta_store.activated_towers[tid]
			var tf: float = float(t["freq_mhz"])
			if absf(tf - f) < 0.09:
				sig_val = 96.0
				match_txt = "SIGNAL LOCKED: %s · Automated emergency beacon active." % t["name"]
				break
	_radio_lock_bar.value = sig_val
	_radio_status_lbl.text = match_txt


func _build_compass_widget(root: Control) -> void:
	_compass_panel = Control.new()
	_compass_panel.anchor_left = 0.03; _compass_panel.anchor_right = 0.03
	_compass_panel.anchor_top = 0.72; _compass_panel.anchor_bottom = 0.72
	_compass_panel.offset_left = 0; _compass_panel.offset_right = 126
	_compass_panel.offset_top = 0; _compass_panel.offset_bottom = 126
	_compass_panel.visible = false
	_compass_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_compass_panel)

	_compass_dial = _RECompassDial.new()
	_compass_dial.set_anchors_preset(Control.PRESET_FULL_RECT)
	_compass_panel.add_child(_compass_dial)


func _show_toast(msg: String) -> void:
	if _toast_pill == null or _toast_lbl == null:
		return
	_toast_lbl.text = msg
	_toast_pill.visible = true
	_toast_timer = 3.0


# Phase 5 — Finale sequence: fade to black, typewriter HF message, roll credits, quit
func play_finale_sequence() -> void:
	# Lock all sheets
	open_sheet(ActiveSheet.NONE)
	if _overlay_backdrop != null:
		_overlay_backdrop.visible = false

	# Build fullscreen black fade panel on top of everything
	var finale_layer := CanvasLayer.new()
	finale_layer.layer = 128
	add_child(finale_layer)

	var fade_rect := ColorRect.new()
	fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	finale_layer.add_child(fade_rect)

	# Typewriter label centred on screen
	var msg_lbl := RichTextLabel.new()
	msg_lbl.bbcode_enabled = true
	msg_lbl.scroll_active = false
	msg_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	msg_lbl.custom_minimum_size = Vector2(680, 320)
	msg_lbl.offset_left = -340; msg_lbl.offset_top = -160
	msg_lbl.offset_right = 340; msg_lbl.offset_bottom = 160
	msg_lbl.modulate = Color(1.0, 1.0, 1.0, 0.0)
	msg_lbl.add_theme_font_override("normal_font", DetourUITheme.font(DetourUITheme.FONT_MONO))
	msg_lbl.add_theme_font_size_override("normal_font_size", 15)
	msg_lbl.add_theme_color_override("default_color", DetourUITheme.C_BONE)
	finale_layer.add_child(msg_lbl)

	var credits_lbl := RichTextLabel.new()
	credits_lbl.bbcode_enabled = true
	credits_lbl.scroll_active = false
	credits_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	credits_lbl.custom_minimum_size = Vector2(560, 420)
	credits_lbl.offset_left = -280; credits_lbl.offset_top = -210
	credits_lbl.offset_right = 280; credits_lbl.offset_bottom = 210
	credits_lbl.modulate = Color(1.0, 1.0, 1.0, 0.0)
	credits_lbl.add_theme_font_override("normal_font", DetourUITheme.font(DetourUITheme.FONT_STAMP))
	credits_lbl.add_theme_font_size_override("normal_font_size", 17)
	credits_lbl.add_theme_color_override("default_color", DetourUITheme.C_SILVER)
	finale_layer.add_child(credits_lbl)

	# Phase 1: Fade to black (1.8s)
	var tw_fade := fade_rect.create_tween()
	tw_fade.tween_property(fade_rect, "color:a", 1.0, 1.8)
	await tw_fade.finished
	await get_tree().create_timer(0.6).timeout

	# Phase 2: HF message typewriter (hold 6s)
	msg_lbl.text = ""
	var msg_full: String = (
		"[center][color=#a8d8a8]— DEAD RECKONING —[/color]\n\n" +
		"[color=#c8c8b8]HF signal acquired on 156.80 MHz.[/color]\n\n" +
		"[i]Forestry District Dispatch responding...[/i]\n\n" +
		"[color=#e0e8e0]\"We have your coordinates. Hold position.[/color]\n" +
		"[color=#e0e8e0]Extraction team ETA: 40 minutes.\"[/color][/center]"
	)
	var tw_msg_in := msg_lbl.create_tween()
	tw_msg_in.tween_property(msg_lbl, "modulate:a", 1.0, 0.9)
	await tw_msg_in.finished
	msg_lbl.text = msg_full
	await get_tree().create_timer(5.5).timeout

	# Fade out HF message
	var tw_msg_out := msg_lbl.create_tween()
	tw_msg_out.tween_property(msg_lbl, "modulate:a", 0.0, 1.2)
	await tw_msg_out.finished
	await get_tree().create_timer(0.8).timeout

	# Phase 3: Credits
	credits_lbl.text = (
		"[center][color=#8ab8a8]DEAD RECKONING[/color]\n\n" +
		"[color=#787870]A wilderness survival experience\n" +
		"built in Godot 4.7 · Forward+\n\n" +
		"3D Assets: Poly Haven, Kenney.nl, ambientCG\n" +
		"Fonts: Google Fonts (SpecialElite, ShareTechMono)\n" +
		"Icons: Lucide (ISC)\n\n" +
		"[i]No AI-generated assets were used[/i]\n\n" +
		"[color=#505048]Thank you for playing.[/color][/color][/center]"
	)
	var tw_credits_in := credits_lbl.create_tween()
	tw_credits_in.tween_property(credits_lbl, "modulate:a", 1.0, 1.4)
	await tw_credits_in.finished
	await get_tree().create_timer(7.0).timeout

	var tw_credits_out := credits_lbl.create_tween()
	tw_credits_out.tween_property(credits_lbl, "modulate:a", 0.0, 1.8)
	await tw_credits_out.finished
	await get_tree().create_timer(1.0).timeout

	# Phase 4: Final full-black hold then quit
	get_tree().quit()
