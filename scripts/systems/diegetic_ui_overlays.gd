class_name DiegeticUIOverlays
extends CanvasLayer

enum ActiveSheet {
	NONE,
	BAG_INSPECT, # Center Tab: INVENTORY (RE3 4x4 grid + Quick-Slot Cross + Fine ECG + 3D Studio Previews)
	USGS_MAP,    # Left Tab [Q] / [M]: Crinkled USGS Quad Map + Grease Pencil Drawing
	LOGBOOK,     # Right Tab [E] / [J]: Field Archival Files + Radio Log
	RADIO_FACE,  # [R]: Handheld HF Cassette Radio Tuner Faceplate
}

const FALLBACK_SVG: Dictionary = {
	"flashlight": "flashlight.svg",
	"ration": "cross.svg",
	"water": "droplets.svg",
	"canteen": "droplets.svg",
	"medkit": "cross.svg",
	"flare": "flame.svg",
	"battery": "battery-charging.svg",
	"compass": "compass.svg",
	"radio": "radio.svg",
	"knife": "wrench.svg",
	"tools": "wrench.svg",
	"mechanic_tools": "wrench.svg",
	"repair_kit": "wrench.svg",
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

# Micro zero-HUD interaction cue, short event toast, and accessibility subtitle strip
var _hud_safe_frame: Control
var _reticle_box: Control
var _reticle_dot: ColorRect
var _interact_wrap: CenterContainer
var _interact_pill: PanelContainer
var _interact_key_badge: Control
var _interact_lbl: Label
var _bottom_hud_stack: VBoxContainer
var _toast_wrap: CenterContainer
var _toast_pill: PanelContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0
var _subtitle_wrap: CenterContainer
var _subtitle_panel: PanelContainer
var _subtitle_vbox: VBoxContainer
var _subtitle_entries: Array[Dictionary] = []

# Master translucent overlay + responsive safe corridor + shared top navigation bar
var _overlay_backdrop: ColorRect
var _sheets_safe_frame: Control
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
var _inspected_item_id: String = "flashlight"
var _desc_panel: PanelContainer
var _desc_thumb_frame: PanelContainer
var _desc_thumb_rect: TextureRect
var _desc_title_lbl: Label
var _desc_meta_lbl: Label
var _desc_body_lbl: Label
var _desc_req_lbl: Label
var _desc_ctrl_lbl: Label
var _ecg_panel: Control
var _ecg_status_lbl: Label
var _ecg_vitals_lbl: Label
var _quick_nodes: Dictionary = {} # slot_key ("up"|"left"|"right"|"down") -> Dictionary
var _hotbar_assign_btns: Array[Button] = []
var _eq_btn: Button = null
var _drop_btn: Button = null
var _gear_panel: PanelContainer = null
var _gear_summary_lbl: Label = null
var _gear_slot_btns: Dictionary = {}
var _gear_repair_btn: Button = null
var _camp_panel: PanelContainer = null
var _camp_water_lbl: Label = null
var _camp_btns: Dictionary = {}
var _med_status_lbl: Label = null
var _med_btns: Dictionary = {}
var _hotbar_wrap: CenterContainer
var _hotbar_strip: PanelContainer
var _hotbar_strip_slots: Array[Dictionary] = []
var _hotbar_strip_timer: float = 0.0

# Map / Files / Radio / Compass views
var _map_panel: PanelContainer
var _usgs_map: UsgsMapController
var _map_zoom_btns: Array[Button] = []
var _map_pencil_btns: Array[Button] = []
var _map_tool_btns: Array[Button] = []
var _map_stamp_btns: Array[Button] = []
var _map_pos_btn: Button
var _map_undo_btn: Button
var _map_clr_btn: Button
var _map_coord_lbl: Label

# Inline Error Banner & Scarce-Action Confirm Modal
var _inline_error_panel: PanelContainer
var _inline_error_lbl: Label
var _confirm_backdrop: ColorRect
var _confirm_panel: PanelContainer
var _confirm_title_lbl: Label
var _confirm_body_lbl: Label
var _confirm_ok_btn: Button
var _confirm_cancel_btn: Button
var _confirm_callback: Callable
var _confirm_restore_focus: Control = null

var _files_panel: PanelContainer
var _paper_sheet_panel: PanelContainer
var _file_list_box: VBoxContainer
var _file_entry_btns: Array[Button] = []
var _radio_jump_btn: Button
var _file_detail_meta_lbl: Label
var _file_detail_title_lbl: Label
var _file_detail_body: RichTextLabel
var _selected_log_idx: int = 0

var _radio_panel: PanelContainer
var _radio_tune_btns: Array[Button] = []
var _radio_toggle_btn: Button
var _radio_battery_btn: Button
var _radio_vol_slider: HSlider
var _radio_vol_lbl: Label
var _radio_cell_lbl: Label
var _radio_freq_lbl: Label
var _radio_status_lbl: Label
var _radio_lock_bar: ProgressBar

var _radio_music_ref: RadioMusicSystem = null
var _strain_ref: MentalStrainSystem = null
var _threats_ref: ThreatsSystem = null
var _caption_box: PanelContainer
var _caption_speaker_lbl: Label
var _caption_text_lbl: Label
var _caption_hide_timer: float = 0.0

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
		_inventory.action_feedback.connect(_on_inventory_action_feedback)
		_inventory.clothing_changed.connect(func():
			if active_sheet == ActiveSheet.BAG_INSPECT:
				_refresh_inventory_view()
		)
		_inventory.vitals_changed.connect(_on_vitals_changed)
		_inventory.equipped_changed.connect(_on_equipped_changed)
		_inventory.hotbar_changed.connect(_on_hotbar_changed)

	InputRebindService.ensure_actions()
	_init_3d_thumbnail_studio()
	_build_all_overlays()
	_wire_sheet_focus_graphs()
	if _usgs_map != null:
		_usgs_map.setup(_blueprint, _sampler, _delta_store, _player, _origin, _inventory)

	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_update_responsive_layout):
		vp.size_changed.connect(_update_responsive_layout)

	var ui_state := UISettingsState.get_state()
	if not ui_state.settings_changed.is_connected(apply_ui_accessibility):
		ui_state.settings_changed.connect(apply_ui_accessibility)
	if not ui_state.caption_emitted.is_connected(show_caption):
		ui_state.caption_emitted.connect(show_caption)
	var inp_svc := InputRebindService.get_service()
	if not inp_svc.bindings_changed.is_connected(_on_input_bindings_changed):
		inp_svc.bindings_changed.connect(_on_input_bindings_changed)
	if not tree_exiting.is_connected(_on_overlays_exiting):
		tree_exiting.connect(_on_overlays_exiting)

	_update_responsive_layout()
	apply_ui_accessibility()
	_on_input_bindings_changed()


func _on_overlays_exiting() -> void:
	var ui_state := UISettingsState.get_state()
	if ui_state.settings_changed.is_connected(apply_ui_accessibility):
		ui_state.settings_changed.disconnect(apply_ui_accessibility)
	if ui_state.caption_emitted.is_connected(show_caption):
		ui_state.caption_emitted.disconnect(show_caption)
	var inp_svc := InputRebindService.get_service()
	if inp_svc.bindings_changed.is_connected(_on_input_bindings_changed):
		inp_svc.bindings_changed.disconnect(_on_input_bindings_changed)


func show_interaction_prompt(visible_dot: bool, hint_text: String = "") -> void:
	if _reticle_box == null or _interact_pill == null:
		return
	var hide_in_sheet: bool = (active_sheet != ActiveSheet.NONE)
	_reticle_box.visible = visible_dot and not hide_in_sheet
	_interact_pill.visible = (hint_text != "") and not hide_in_sheet
	if hint_text != "":
		var has_key_prefix: bool = false
		var clean_hint: String = hint_text
		if hint_text.begins_with("["):
			var close_idx: int = hint_text.find("] ")
			if close_idx > 0 and close_idx <= 8:
				has_key_prefix = true
				clean_hint = hint_text.substr(close_idx + 2)
		_interact_lbl.text = clean_hint
		if _interact_key_badge != null:
			_interact_key_badge.visible = has_key_prefix


func open_sheet(sheet: int) -> void:
	if _inventory == null:
		return
	_close_confirm_dialog(false)
	_hide_inline_error()
	if sheet == ActiveSheet.USGS_MAP and _inventory.is_one_handed_restricted():
		_on_inventory_action_feedback(false, "Hands full (carrying Duffel Bag) — press [%s] to set it down first." % InputRebindService.get_service().get_action_key_label("toggle_duffel"))
		return

	var prev_sheet: int = active_sheet
	if active_sheet == sheet:
		active_sheet = ActiveSheet.NONE
	else:
		active_sheet = sheet

	var any_open: bool = active_sheet != ActiveSheet.NONE
	if not any_open and prev_sheet != ActiveSheet.NONE:
		_play_ui_audio("ui_close", -5.0)
	elif any_open and prev_sheet == ActiveSheet.NONE:
		_play_ui_audio("ui_open", -5.0)
	elif any_open and prev_sheet != active_sheet:
		_play_ui_audio("ui_tab", -5.0)
	_overlay_backdrop.visible = any_open
	if _hud_safe_frame != null:
		_hud_safe_frame.visible = not any_open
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
			_focus_active_grid_slot()
		ActiveSheet.USGS_MAP:
			_play_ui_audio("paper_turn", -4.0)
			if _usgs_map != null:
				_usgs_map.on_map_opened()
			_refresh_map_lighting()
			if not _map_tool_btns.is_empty():
				_map_tool_btns[0].call_deferred("grab_focus")
		ActiveSheet.LOGBOOK:
			_refresh_files_view()
		ActiveSheet.RADIO_FACE:
			_refresh_radio_panel()
			if not _radio_tune_btns.is_empty():
				_radio_tune_btns[0].call_deferred("grab_focus")


func toggle_compass() -> void:
	if _inventory == null or not _inventory.has_compass:
		_show_toast("No Lensatic Compass yet — search wrecks or trail camps.")
		return
	compass_open = not compass_open
	_play_ui_audio("compass_click", -5.0)
	_compass_panel.visible = compass_open


func _input(event: InputEvent) -> void:
	if active_sheet == ActiveSheet.NONE:
		return
	if event.is_echo() or not event.is_pressed():
		return

	# Modal dialog takes strict priority when open
	if _confirm_backdrop != null and _confirm_backdrop.visible:
		if event.is_action_pressed("ui_sheet_close"):
			_close_confirm_dialog(true)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey:
			var mek: InputEventKey = event as InputEventKey
			if mek.keycode in [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]:
				var fo_m: Control = get_viewport().gui_get_focus_owner()
				if fo_m == _confirm_ok_btn and _confirm_cancel_btn != null:
					_confirm_cancel_btn.grab_focus()
				elif _confirm_ok_btn != null:
					_confirm_ok_btn.grab_focus()
				get_viewport().set_input_as_handled()
				return
		if event.is_action_pressed("ui_activate_item"):
			var fo_m2: Control = get_viewport().gui_get_focus_owner()
			if fo_m2 is Button:
				var is_builtin_acc: bool = (event is InputEventKey and ((event as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]))
				if not is_builtin_acc:
					(fo_m2 as Button).pressed.emit()
					get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_sheet_close"):
		open_sheet(ActiveSheet.NONE)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_sheet_prev"):
		_cycle_header_tab(-1)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_sheet_next"):
		if active_sheet == ActiveSheet.BAG_INSPECT and Input.is_key_pressed(KEY_SHIFT):
			_trigger_item_action(_selected_item_id)
		else:
			_cycle_header_tab(1)
		get_viewport().set_input_as_handled()
		return

	if active_sheet == ActiveSheet.BAG_INSPECT and event.is_action_pressed("ui_drop_item"):
		_request_drop_item(_selected_item_id)
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_activate_item"):
		var fo: Control = get_viewport().gui_get_focus_owner()
		if fo is Button:
			var is_builtin_accept: bool = (event is InputEventKey and ((event as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]))
			if not is_builtin_accept:
				(fo as Button).pressed.emit()
				get_viewport().set_input_as_handled()
			return
		elif active_sheet == ActiveSheet.BAG_INSPECT:
			_trigger_item_action(_selected_item_id)
			get_viewport().set_input_as_handled()
			return

	# Allow WASD in addition to Arrow keys / Controller D-Pad for native Control focus navigation
	if event is InputEventKey:
		var ek: InputEventKey = event as InputEventKey
		var nav_side: int = -1
		match ek.keycode:
			KEY_A: nav_side = SIDE_LEFT
			KEY_D: nav_side = SIDE_RIGHT
			KEY_W: nav_side = SIDE_TOP
			KEY_S: nav_side = SIDE_BOTTOM
		if nav_side >= 0:
			var fo: Control = get_viewport().gui_get_focus_owner()
			if fo == null:
				if active_sheet == ActiveSheet.BAG_INSPECT:
					_focus_active_grid_slot()
			else:
				var next_ctrl := fo.find_valid_focus_neighbor(nav_side as Side)
				if next_ctrl != null:
					next_ctrl.grab_focus()
			get_viewport().set_input_as_handled()


func _focus_active_grid_slot() -> void:
	for s in _grid_slots:
		if String(s["id"]) == _selected_item_id and s["btn"] is Button:
			(s["btn"] as Button).call_deferred("grab_focus")
			return
	if not _grid_slots.is_empty() and _grid_slots[0]["btn"] is Button:
		(_grid_slots[0]["btn"] as Button).call_deferred("grab_focus")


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
			if _toast_wrap != null:
				_toast_wrap.visible = false
	_tick_captions(delta)
	if _hotbar_strip != null:
		var show_hb: bool = (active_sheet == ActiveSheet.NONE) and (_player != null and not _player.controls_locked)
		_hotbar_strip.visible = show_hb
		if _hotbar_wrap != null:
			_hotbar_wrap.visible = show_hb
		if show_hb:
			_hotbar_strip.modulate.a = 0.94
			_refresh_hotbar_strip()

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
		var strain_jitter: float = _strain_ref.compass_jitter_rad if _strain_ref != null else 0.0
		_compass_dial.needle_rad = true_north_bearing + glitch + strain_jitter
		_compass_dial.glitch_amount = maxf(anom, 0.35 if (_strain_ref != null and _strain_ref.perception_tier >= 2) else 0.0)
		_compass_dial.queue_redraw()
	if _caption_hide_timer > 0.0:
		_caption_hide_timer -= delta
		if _caption_hide_timer <= 0.0 and _caption_box != null:
			_caption_box.visible = false
	if active_sheet == ActiveSheet.RADIO_FACE:
		_refresh_radio_panel()

	if active_sheet == ActiveSheet.BAG_INSPECT and _ecg_panel is _ConditionECG:
		var ecg := _ecg_panel as _ConditionECG
		ecg.phase += delta * ecg.pulse_speed
		ecg.queue_redraw()

	if active_sheet == ActiveSheet.USGS_MAP:
		_refresh_map_lighting()


func _on_vitals_changed() -> void:
	if active_sheet == ActiveSheet.BAG_INSPECT:
		_refresh_inventory_view()


func _on_equipped_changed(_item_id: String, _slot_idx: int) -> void:
	_refresh_hotbar_strip()
	if _hotbar_strip != null and active_sheet == ActiveSheet.NONE:
		_hotbar_strip.visible = true
		_hotbar_strip.modulate.a = 1.0
		_hotbar_strip_timer = 2.8
	if active_sheet == ActiveSheet.BAG_INSPECT:
		_refresh_inventory_view()


func _on_hotbar_changed() -> void:
	_refresh_hotbar_strip()
	if active_sheet == ActiveSheet.BAG_INSPECT:
		_refresh_inventory_view()


func _play_ui_audio(tag: String, vol_db: float = -4.0) -> void:
	var parent_n: Node = get_parent()
	if parent_n != null and parent_n.get("world_audio") != null:
		var wa: WorldAudioController = parent_n.get("world_audio") as WorldAudioController
		if wa != null:
			wa.play_ui_sfx(tag, vol_db)


func _refresh_map_lighting() -> void:
	if _usgs_map == null or _clock == null:
		return
	var darkness: float = _clock.get_darkness_factor()
	if _player != null and _player.flashlight_enabled and _inventory != null and _inventory.flashlight_battery > 1.0:
		_usgs_map.modulate = Color(0.96, 0.94, 0.90)
	else:
		var f: float = lerpf(0.94, 0.34, darkness)
		_usgs_map.modulate = Color(f * 0.94, f * 0.96, f * 1.02)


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

	# Centered safe corridor inside HUD so 720p-1440p and 21:9 ultrawide stay visually proportional
	_hud_safe_frame = Control.new()
	_hud_safe_frame.name = "HudSafeFrame"
	_hud_safe_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hud_safe_frame)

	# Micro zero-HUD dot stays true viewport center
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

	_interact_wrap = CenterContainer.new()
	_interact_wrap.anchor_left = 0.15; _interact_wrap.anchor_right = 0.85
	_interact_wrap.anchor_top = 0.57; _interact_wrap.anchor_bottom = 0.65
	_interact_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_safe_frame.add_child(_interact_wrap)

	_interact_pill = PanelContainer.new()
	_interact_pill.visible = false
	_interact_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interact_pill.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.025, 0.03, 0.035, 0.82), Color(0.75, 0.78, 0.82, 0.45), 14, 6))
	_interact_wrap.add_child(_interact_pill)
	var ihb := HBoxContainer.new()
	ihb.alignment = BoxContainer.ALIGNMENT_CENTER
	ihb.add_theme_constant_override("separation", 8)
	_interact_pill.add_child(ihb)
	_interact_key_badge = DetourUITheme.make_action_badge("interact", 22.0)
	ihb.add_child(_interact_key_badge)
	_interact_lbl = Label.new()
	DetourUITheme.style_label(_interact_lbl, DetourUITheme.FONT_MONO, 13, DetourUITheme.C_BONE)
	ihb.add_child(_interact_lbl)

	# Auto-stacked bottom HUD lane (Subtitle strip -> Toast pill -> Hotbar strip) so elements never overlap across text scales or aspect ratios
	_bottom_hud_stack = VBoxContainer.new()
	_bottom_hud_stack.name = "BottomHudStack"
	_bottom_hud_stack.anchor_left = 0.10; _bottom_hud_stack.anchor_right = 0.90
	_bottom_hud_stack.anchor_top = 0.56; _bottom_hud_stack.anchor_bottom = 0.975
	_bottom_hud_stack.alignment = BoxContainer.ALIGNMENT_END
	_bottom_hud_stack.add_theme_constant_override("separation", 8)
	_bottom_hud_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_safe_frame.add_child(_bottom_hud_stack)

	_subtitle_wrap = CenterContainer.new()
	_subtitle_wrap.visible = false
	_subtitle_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_hud_stack.add_child(_subtitle_wrap)

	_subtitle_panel = PanelContainer.new()
	_subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.015, 0.020, 0.026, 0.84), Color(0.50, 0.54, 0.58, 0.45), 16, 8))
	_subtitle_wrap.add_child(_subtitle_panel)
	_subtitle_vbox = VBoxContainer.new()
	_subtitle_vbox.add_theme_constant_override("separation", 3)
	_subtitle_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_panel.add_child(_subtitle_vbox)

	_toast_wrap = CenterContainer.new()
	_toast_wrap.visible = false
	_toast_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_hud_stack.add_child(_toast_wrap)

	# Subtle bottom event confirmation pill (fades cleanly, zero persistent HUD)
	_toast_pill = PanelContainer.new()
	_toast_pill.visible = false
	_toast_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_pill.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.02, 0.025, 0.03, 0.88), Color(0.62, 0.65, 0.68, 0.45), 14, 6))
	_toast_wrap.add_child(_toast_pill)
	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(_toast_lbl, DetourUITheme.FONT_MONO, 12, DetourUITheme.C_BONE)
	_toast_pill.add_child(_toast_lbl)

	# Full-screen Translucent RE3 Overlay Backdrop + Ultrawide-Safe Sheet Frame
	_overlay_backdrop = ColorRect.new()
	_overlay_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_backdrop.color = DetourUITheme.C_VIGNETTE
	_overlay_backdrop.visible = false
	root.add_child(_overlay_backdrop)

	_sheets_safe_frame = Control.new()
	_sheets_safe_frame.name = "SheetsSafeFrame"
	_overlay_backdrop.add_child(_sheets_safe_frame)

	# Top Centered RE3 Header: [Q] MAP • INVENTORY • FILES [E]
	var top_vbox := VBoxContainer.new()
	top_vbox.anchor_left = 0.22; top_vbox.anchor_right = 0.78
	top_vbox.anchor_top = 0.015; top_vbox.anchor_bottom = 0.105
	top_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_vbox.add_theme_constant_override("separation", 4)
	_sheets_safe_frame.add_child(top_vbox)

	_header_bar = HBoxContainer.new()
	_header_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_header_bar.add_theme_constant_override("separation", 22)
	top_vbox.add_child(_header_bar)

	var q_wrap := HBoxContainer.new()
	q_wrap.add_theme_constant_override("separation", 6)
	q_wrap.add_child(DetourUITheme.make_action_badge("ui_sheet_prev", 24.0))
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
	e_wrap.add_child(DetourUITheme.make_action_badge("ui_sheet_next", 24.0))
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
	_clock_meta_lbl.anchor_left = 0.72; _clock_meta_lbl.anchor_right = 0.985
	_clock_meta_lbl.anchor_top = 0.025; _clock_meta_lbl.anchor_bottom = 0.090
	_clock_meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_clock_meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_clock_meta_lbl, DetourUITheme.FONT_TECH, 12, DetourUITheme.C_DIM)
	_sheets_safe_frame.add_child(_clock_meta_lbl)

	_build_re3_inventory_view()
	_build_usgs_map_panel()
	_build_files_panel()
	_build_radio_panel()
	_build_inline_error_and_confirm_modal()
	_build_compass_widget(_hud_safe_frame)
	_build_hotbar_strip(_hud_safe_frame)
	_build_broadcast_caption_box(self)


func bind_late_systems(p_radio: RadioMusicSystem, p_strain: MentalStrainSystem, p_threats: ThreatsSystem) -> void:
	_radio_music_ref = p_radio
	_strain_ref = p_strain
	_threats_ref = p_threats
	if _radio_music_ref != null:
		if not _radio_music_ref.broadcast_started.is_connected(_on_radio_broadcast_started):
			_radio_music_ref.broadcast_started.connect(_on_radio_broadcast_started)
		if not _radio_music_ref.broadcast_ended.is_connected(_on_radio_broadcast_ended):
			_radio_music_ref.broadcast_ended.connect(_on_radio_broadcast_ended)
	if _threats_ref != null and not _threats_ref.threat_caption.is_connected(_on_threat_caption):
		_threats_ref.threat_caption.connect(_on_threat_caption)


func _build_broadcast_caption_box(parent: Node) -> void:
	_caption_box = PanelContainer.new()
	_caption_box.anchor_left = 0.24; _caption_box.anchor_right = 0.76
	_caption_box.anchor_top = 0.865; _caption_box.anchor_bottom = 0.865
	_caption_box.offset_top = -64; _caption_box.offset_bottom = 0
	_caption_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_caption_box.visible = false
	_caption_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption_box.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.02, 0.025, 0.032, 0.90), DetourUITheme.C_CAUTION_AMBER, 16, 10))
	parent.add_child(_caption_box)

	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 4)
	cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption_box.add_child(cvb)

	_caption_speaker_lbl = Label.new()
	DetourUITheme.style_label(_caption_speaker_lbl, DetourUITheme.FONT_HEADER, 11, DetourUITheme.C_CAUTION_AMBER)
	cvb.add_child(_caption_speaker_lbl)

	_caption_text_lbl = Label.new()
	_caption_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_caption_text_lbl, DetourUITheme.FONT_MONO, 13, DetourUITheme.C_BONE)
	cvb.add_child(_caption_text_lbl)


func _on_radio_broadcast_started(_freq: float, speaker: String, text: String, is_anomaly: bool) -> void:
	if _caption_box == null or not UISettingsState.get_state().subtitles_enabled:
		return
	_caption_speaker_lbl.text = speaker
	_caption_speaker_lbl.add_theme_color_override("font_color", Color(0.88, 0.36, 0.30) if is_anomaly else DetourUITheme.C_FINE_GREEN)
	_caption_text_lbl.text = text
	_caption_box.visible = true
	_caption_hide_timer = 7.5


func hide_broadcast_caption() -> void:
	_caption_hide_timer = 0.0
	if _caption_box != null:
		_caption_box.visible = false


func _on_radio_broadcast_ended() -> void:
	if _caption_box != null and _caption_hide_timer > 0.5:
		_caption_hide_timer = 0.5


func _on_threat_caption(speaker: String, text: String) -> void:
	if _caption_box == null or not UISettingsState.get_state().subtitles_enabled:
		return
	_caption_speaker_lbl.text = speaker
	_caption_speaker_lbl.add_theme_color_override("font_color", DetourUITheme.C_CAUTION_AMBER)
	_caption_text_lbl.text = text
	_caption_box.visible = true
	_caption_hide_timer = 4.2


func _build_re3_inventory_view() -> void:
	_inv_root = Control.new()
	_inv_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_inv_root.visible = false
	_sheets_safe_frame.add_child(_inv_root)

	# 1. Left Column Top: Minimalist Objectives & Load Weight
	var left_vb := VBoxContainer.new()
	left_vb.anchor_left = 0.015; left_vb.anchor_right = 0.295
	left_vb.anchor_top = 0.115; left_vb.anchor_bottom = 0.305
	left_vb.add_theme_constant_override("separation", 4)
	_inv_root.add_child(left_vb)

	_obj_title_lbl = Label.new()
	_obj_title_lbl.text = "> Escape the Detour Valley"
	_obj_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_obj_title_lbl, DetourUITheme.FONT_MONO_BOLD, 14, DetourUITheme.C_BONE)
	left_vb.add_child(_obj_title_lbl)

	_obj_sub_lbl = Label.new()
	_obj_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_obj_sub_lbl, DetourUITheme.FONT_MONO, 12, DetourUITheme.C_SILVER)
	left_vb.add_child(_obj_sub_lbl)

	left_vb.add_child(DetourUITheme.make_hairline(220.0, Color(0.55, 0.58, 0.62, 0.28)))

	_load_lbl = Label.new()
	_load_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_load_lbl, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_DIM)
	left_vb.add_child(_load_lbl)

	# 1b. Left Middle: 6-Slot Clothing & Peak Alpine Gear Panel (scrollable for 1.30x text scaling)
	_gear_panel = PanelContainer.new()
	_gear_panel.anchor_left = 0.015; _gear_panel.anchor_right = 0.295
	_gear_panel.anchor_top = 0.315; _gear_panel.anchor_bottom = 0.720
	_gear_panel.clip_contents = true
	_gear_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.05, 0.07, 0.09, 0.78), Color(0.45, 0.52, 0.58, 0.42), 10, 8))
	_inv_root.add_child(_gear_panel)

	var gear_sc := ScrollContainer.new()
	gear_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gear_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gear_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_gear_panel.add_child(gear_sc)

	var gear_vb := VBoxContainer.new()
	gear_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gear_vb.add_theme_constant_override("separation", 5)
	gear_sc.add_child(gear_vb)

	var gear_hdr := Label.new()
	gear_hdr.text = "EQUIPPED KIT & ALPINE GEAR (CLICK TO SWAP)"
	gear_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(gear_hdr, DetourUITheme.FONT_MONO_BOLD, 11, DetourUITheme.C_BONE)
	gear_vb.add_child(gear_hdr)

	_gear_summary_lbl = Label.new()
	_gear_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_gear_summary_lbl, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_FINE_GREEN)
	gear_vb.add_child(_gear_summary_lbl)

	gear_vb.add_child(DetourUITheme.make_hairline(240.0, Color(0.55, 0.58, 0.62, 0.28)))

	_gear_slot_btns.clear()
	for slot_name in ItemRegistry.GEAR_SLOTS_ORDER:
		var sbtn := Button.new()
		sbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		sbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sbtn.clip_text = true
		sbtn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sbtn.custom_minimum_size = Vector2(0, 28)
		DetourUITheme.style_clean_button(sbtn, DetourUITheme.C_BONE, 11)
		var sn_local: String = slot_name
		sbtn.mouse_entered.connect(func():
			if _inventory != null:
				var gid: String = String(_inventory.equipped_gear.get(sn_local, ""))
				if gid != "":
					_update_item_description(gid)
		)
		sbtn.focus_entered.connect(func():
			if _inventory != null:
				var gid: String = String(_inventory.equipped_gear.get(sn_local, ""))
				if gid != "":
					_update_item_description(gid)
		)
		sbtn.pressed.connect(func():
			if _inventory != null:
				_inventory.cycle_gear_slot(sn_local)
				_refresh_inventory_view()
		)
		gear_vb.add_child(sbtn)
		_gear_slot_btns[slot_name] = sbtn

	_gear_repair_btn = Button.new()
	_gear_repair_btn.text = "PATCH WORN GEAR (REPAIR KIT)"
	_gear_repair_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gear_repair_btn.clip_text = true
	_gear_repair_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_gear_repair_btn.custom_minimum_size = Vector2(0, 28)
	DetourUITheme.style_clean_button(_gear_repair_btn, DetourUITheme.C_CAUTION_AMBER, 11)
	_gear_repair_btn.pressed.connect(func():
		_request_repair_most_worn()
	)
	gear_vb.add_child(_gear_repair_btn)

	# 2. Center Top: 4x4 Recessed Translucent Item Grid (mathematically centered, zero anchor overlap)
	var grid_center := CenterContainer.new()
	grid_center.anchor_left = 0.305; grid_center.anchor_right = 0.695
	grid_center.anchor_top = 0.115; grid_center.anchor_bottom = 0.525
	_inv_root.add_child(grid_center)

	const CELL_W: int = 80
	const CELL_H: int = 80
	const GAP: int = 5
	var grid_holder := Control.new()
	grid_holder.custom_minimum_size = Vector2(float(4 * CELL_W + 3 * GAP), float(4 * CELL_H + 3 * GAP))
	grid_center.add_child(grid_holder)
	# Occupied cells: track which (col, row) are spanned by 2x1 items
	var occupied: Dictionary = {}
	var layout_defs: Array[Dictionary] = [
		{"col": 0, "row": 0, "span": 2, "id": "flashlight", "quick_act": "toggle_flashlight"},
		{"col": 2, "row": 0, "span": 1, "id": "ration"},
		{"col": 3, "row": 0, "span": 1, "id": "water"},
		{"col": 0, "row": 1, "span": 1, "id": "medkit"},
		{"col": 1, "row": 1, "span": 1, "id": "flare", "quick_act": "throw_flare"},
		{"col": 2, "row": 1, "span": 1, "id": "battery"},
		{"col": 3, "row": 1, "span": 1, "id": "compass", "quick_act": "toggle_compass"},
		{"col": 0, "row": 2, "span": 2, "id": "radio", "quick_act": "toggle_radio"},
		{"col": 2, "row": 2, "span": 1, "id": "knife"},
		{"col": 3, "row": 2, "span": 1, "id": "tools"},
		{"col": 0, "row": 3, "span": 1, "id": "rucksack"},
		{"col": 1, "row": 3, "span": 1, "id": "duffel"},
		{"col": 2, "row": 3, "span": 1, "id": "diesel"},
		{"col": 3, "row": 3, "span": 1, "id": "repair_kit"},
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
		btn.focus_mode = Control.FOCUS_ALL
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

		var quick_act: String = String(spec.get("quick_act", ""))
		var slot_entry: Dictionary = {
			"id": iid,
			"col": c,
			"row": r,
			"span": sp,
			"btn": btn,
			"icon": icon_tr,
			"qty": qty_lbl,
			"eq": eq_lbl,
			"q_lbl": q_lbl,
			"quick_act": quick_act,
		}
		_grid_slots.append(slot_entry)
		if iid != "":
			btn.mouse_entered.connect(func():
				_selected_item_id = iid
				_inspected_item_id = iid
				btn.grab_focus()
				_refresh_inventory_view()
			)
			btn.focus_entered.connect(func():
				if _selected_item_id != iid or _inspected_item_id != iid:
					_selected_item_id = iid
					_inspected_item_id = iid
					_refresh_inventory_view()
			)
			btn.pressed.connect(func():
				_inspected_item_id = iid
				if _selected_item_id == iid:
					_trigger_item_action(iid)
				else:
					_selected_item_id = iid
					_refresh_inventory_view()
			)
		for ci in range(sp):
			occupied[Vector2i(c + ci, r)] = true

	# 3. Right Side D-Pad Quick-Slot Cross (centered neatly with zero overlap on camp_panel)
	var dpad_center := CenterContainer.new()
	dpad_center.anchor_left = 0.705; dpad_center.anchor_right = 0.985
	dpad_center.anchor_top = 0.115; dpad_center.anchor_bottom = 0.440
	_inv_root.add_child(dpad_center)

	var dpad_root := Control.new()
	dpad_root.custom_minimum_size = Vector2(284, 212)
	dpad_center.add_child(dpad_root)

	var cross_center := Vector2(142.0, 104.0)
	var cross_dot := Label.new()
	cross_dot.text = "+"
	cross_dot.position = cross_center - Vector2(12, 16)
	cross_dot.custom_minimum_size = Vector2(24, 30)
	cross_dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(cross_dot, DetourUITheme.FONT_HEADER, 24, DetourUITheme.C_BONE)
	dpad_root.add_child(cross_dot)

	var quick_defs: Array[Dictionary] = [
		{"key": "up", "id": "radio", "ktxt": "[R] RADIO", "pos": cross_center + Vector2(-52, -92), "size": Vector2(104, 60)},
		{"key": "left", "id": "flashlight", "ktxt": "[F] TORCH", "pos": cross_center + Vector2(-128, -30), "size": Vector2(96, 60)},
		{"key": "right", "id": "compass", "ktxt": "[B] COMPASS", "pos": cross_center + Vector2(32, -30), "size": Vector2(96, 60)},
		{"key": "down", "id": "flare", "ktxt": "[Q] FLARE", "pos": cross_center + Vector2(-52, 32), "size": Vector2(104, 60)},
	]
	for qd in quick_defs:
		var qbtn := Button.new()
		qbtn.position = qd["pos"]
		qbtn.size = qd["size"]
		qbtn.add_theme_stylebox_override("normal", DetourUITheme.make_slot_style(false))
		qbtn.add_theme_stylebox_override("hover", DetourUITheme.make_slot_style(true))
		qbtn.add_theme_stylebox_override("pressed", DetourUITheme.make_slot_style(true))
		var qkey: String = String(qd["key"])
		var iid: String = String(qd["id"])
		qbtn.pressed.connect(func():
			var q_idx: int = ["up", "left", "right", "down"].find(qkey)
			if _inventory != null and q_idx >= 0:
				_inventory.assign_hotbar_slot(q_idx, _selected_item_id)
		)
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

	# 3b. Right Lower Provisions, Water Safety & Field Campcraft Panel (scrollable cleanly)
	_camp_panel = PanelContainer.new()
	_camp_panel.anchor_left = 0.705; _camp_panel.anchor_right = 0.985
	_camp_panel.anchor_top = 0.445; _camp_panel.anchor_bottom = 0.855
	_camp_panel.clip_contents = true
	_camp_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.05, 0.07, 0.09, 0.78), Color(0.45, 0.52, 0.58, 0.42), 10, 8))
	_inv_root.add_child(_camp_panel)

	var camp_sc := ScrollContainer.new()
	camp_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camp_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	camp_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_camp_panel.add_child(camp_sc)

	var camp_vb := VBoxContainer.new()
	camp_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camp_vb.add_theme_constant_override("separation", 4)
	camp_sc.add_child(camp_vb)

	var camp_hdr := Label.new()
	camp_hdr.text = "PROVISIONS & FIELD CAMPCRAFT"
	DetourUITheme.style_label(camp_hdr, DetourUITheme.FONT_MONO_BOLD, 11, DetourUITheme.C_BONE)
	camp_vb.add_child(camp_hdr)

	_camp_water_lbl = Label.new()
	_camp_water_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_camp_water_lbl, DetourUITheme.FONT_TECH, 10, DetourUITheme.C_SILVER)
	camp_vb.add_child(_camp_water_lbl)

	var camp_grid := GridContainer.new()
	camp_grid.columns = 2
	camp_grid.add_theme_constant_override("h_separation", 5)
	camp_grid.add_theme_constant_override("v_separation", 4)
	camp_vb.add_child(camp_grid)

	_camp_btns.clear()
	var camp_defs: Array[Dictionary] = [
		{"k": "mre", "txt": "MRE"},
		{"k": "stew", "txt": "STEW"},
		{"k": "mix", "txt": "TRAIL MIX"},
		{"k": "alpine", "txt": "COOK ALPINE"},
		{"k": "raw", "txt": "DRINK RAW"},
		{"k": "tabs", "txt": "PURIFY TABS"},
		{"k": "filter", "txt": "PUMP FILTER"},
		{"k": "stove", "txt": "CAMP STOVE"},
		{"k": "bivvy2", "txt": "REST 2H"},
		{"k": "bivvy6", "txt": "REST 6H"},
	]
	for cd in camp_defs:
		var ck: String = String(cd["k"])
		var cbtn := Button.new()
		cbtn.text = String(cd["txt"])
		cbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cbtn.clip_text = true
		cbtn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cbtn.custom_minimum_size = Vector2(0, 26)
		DetourUITheme.style_clean_button(cbtn, DetourUITheme.C_BONE, 10)
		cbtn.pressed.connect(func():
			_request_camp_action(ck)
		)
		camp_grid.add_child(cbtn)
		_camp_btns[ck] = cbtn
		cbtn.mouse_entered.connect(func():
			var map_id := _camp_key_to_item_id(ck)
			if map_id != "":
				_update_item_description(map_id)
		)
		cbtn.focus_entered.connect(func():
			var map_id := _camp_key_to_item_id(ck)
			if map_id != "":
				_update_item_description(map_id)
		)

	# 4. Bottom Center Item Inspector & Quick-Actions Panel (cleanly framed & scrollable)
	_desc_panel = PanelContainer.new()
	_desc_panel.anchor_left = 0.305; _desc_panel.anchor_right = 0.695
	_desc_panel.anchor_top = 0.535; _desc_panel.anchor_bottom = 0.875
	_desc_panel.clip_contents = true
	_desc_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.04, 0.05, 0.065, 0.78), Color(0.45, 0.52, 0.58, 0.42), 12, 10))
	_inv_root.add_child(_desc_panel)

	var desc_sc := ScrollContainer.new()
	desc_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_desc_panel.add_child(desc_sc)

	var desc_box := VBoxContainer.new()
	desc_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_box.add_theme_constant_override("separation", 5)
	desc_sc.add_child(desc_box)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 10)
	desc_box.add_child(hdr_row)

	_desc_thumb_frame = PanelContainer.new()
	_desc_thumb_frame.custom_minimum_size = Vector2(68, 68)
	_desc_thumb_frame.add_theme_stylebox_override("panel", DetourUITheme.make_slot_style(false, true))
	hdr_row.add_child(_desc_thumb_frame)

	_desc_thumb_rect = TextureRect.new()
	_desc_thumb_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_desc_thumb_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_desc_thumb_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_desc_thumb_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desc_thumb_frame.add_child(_desc_thumb_rect)

	var hdr_meta := VBoxContainer.new()
	hdr_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_meta.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr_meta.add_theme_constant_override("separation", 2)
	hdr_row.add_child(hdr_meta)

	_desc_title_lbl = Label.new()
	_desc_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_desc_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_desc_title_lbl, DetourUITheme.FONT_HEADER, 18, DetourUITheme.C_BONE)
	hdr_meta.add_child(_desc_title_lbl)

	_desc_meta_lbl = Label.new()
	_desc_meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_desc_meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_desc_meta_lbl, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_FINE_GREEN)
	hdr_meta.add_child(_desc_meta_lbl)

	desc_box.add_child(DetourUITheme.make_hairline(420.0, Color(0.88, 0.90, 0.92, 0.55)))

	_desc_body_lbl = Label.new()
	_desc_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_desc_body_lbl, DetourUITheme.FONT_MONO, 12, DetourUITheme.C_SILVER)
	desc_box.add_child(_desc_body_lbl)

	_desc_req_lbl = Label.new()
	_desc_req_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_desc_req_lbl, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_CAUTION_AMBER)
	desc_box.add_child(_desc_req_lbl)

	_desc_ctrl_lbl = Label.new()
	_desc_ctrl_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_desc_ctrl_lbl, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_SILVER)
	desc_box.add_child(_desc_ctrl_lbl)

	var hb_row := HBoxContainer.new()
	hb_row.add_theme_constant_override("separation", 6)
	desc_box.add_child(hb_row)

	_eq_btn = Button.new()
	_eq_btn.text = "HOLD"
	DetourUITheme.style_clean_button(_eq_btn, DetourUITheme.C_FINE_GREEN, 10)
	_eq_btn.pressed.connect(func():
		if _inventory != null:
			_inventory.equip_item(_selected_item_id, _inventory.quick_slots.find(_selected_item_id))
	)
	hb_row.add_child(_eq_btn)

	for hi in range(4):
		var sb := Button.new()
		sb.text = "SLOT %d" % (hi + 1)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.clip_text = true
		sb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		DetourUITheme.style_clean_button(sb, DetourUITheme.C_SILVER, 10)
		var s_idx: int = hi
		sb.pressed.connect(func():
			if _inventory != null:
				_inventory.assign_hotbar_slot(s_idx, _selected_item_id)
		)
		hb_row.add_child(sb)
		_hotbar_assign_btns.append(sb)

	_drop_btn = Button.new()
	_drop_btn.text = "DROP [%s]" % InputRebindService.get_service().get_action_key_label("ui_drop_item")
	DetourUITheme.style_clean_button(_drop_btn, DetourUITheme.C_CAUTION_AMBER, 10)
	_drop_btn.pressed.connect(func():
		_request_drop_item(_selected_item_id)
	)
	hb_row.add_child(_drop_btn)


	_med_status_lbl = Label.new()
	_med_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_med_status_lbl, DetourUITheme.FONT_TECH, 10, DetourUITheme.C_FINE_GREEN)
	desc_box.add_child(_med_status_lbl)

	var med_row := HBoxContainer.new()
	med_row.add_theme_constant_override("separation", 4)
	desc_box.add_child(med_row)
	_med_btns.clear()
	var med_defs: Array[Dictionary] = [
		{"k": "bandage", "txt": "BANDAGE"},
		{"k": "splint", "txt": "SPLINT"},
		{"k": "antibiotics", "txt": "ANTIBIOTICS"},
		{"k": "electrolytes", "txt": "PAIN/ELEC"},
		{"k": "hand_warmer", "txt": "WARMER"},
	]
	for md in med_defs:
		var mk: String = String(md["k"])
		var mbtn := Button.new()
		mbtn.text = String(md["txt"])
		mbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mbtn.clip_text = true
		mbtn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		mbtn.custom_minimum_size = Vector2(0, 24)
		DetourUITheme.style_clean_button(mbtn, DetourUITheme.C_BONE, 9)
		mbtn.pressed.connect(func():
			_request_med_action(mk)
		)
		mbtn.mouse_entered.connect(func():
			_update_item_description(mk)
		)
		mbtn.focus_entered.connect(func():
			_update_item_description(mk)
		)
		med_row.add_child(mbtn)
		_med_btns[mk] = mbtn
	# 5. Bottom-Left Medical ECG Waveform + FINE/CAUTION/DANGER
	var ecg_box := VBoxContainer.new()
	ecg_box.anchor_left = 0.015; ecg_box.anchor_right = 0.295
	ecg_box.anchor_top = 0.740; ecg_box.anchor_bottom = 0.965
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
	_ecg_vitals_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_ecg_vitals_lbl, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_DIM)
	ecg_box.add_child(_ecg_vitals_lbl)

	# 6. Bottom-Right Confirm / Close Keycap Prompts (strictly below camp_panel bottom 0.855)
	var foot_hb := HBoxContainer.new()
	foot_hb.anchor_left = 0.705; foot_hb.anchor_right = 0.985
	foot_hb.anchor_top = 0.865; foot_hb.anchor_bottom = 0.930
	foot_hb.alignment = BoxContainer.ALIGNMENT_END
	foot_hb.add_theme_constant_override("separation", 18)
	_inv_root.add_child(foot_hb)
	foot_hb.add_child(DetourUITheme.make_key_prompt("mouse_left_outline", "Use / Toggle", 22.0, DetourUITheme.C_BONE, 13))
	foot_hb.add_child(DetourUITheme.make_action_prompt("toggle_inventory", "Close", 22.0, DetourUITheme.C_SILVER, 13))


func _refresh_inventory_view() -> void:
	if _inventory == null or _inv_root == null:
		return

	var tow_cnt: int = _delta_store.get_activated_tower_count() if _delta_store != null else 0
	var pwr_cnt: int = 0
	if _delta_store != null:
		for st in _delta_store.powered_sites.values():
			if bool(st.get("active", false)):
				pwr_cnt += 1
	_obj_sub_lbl.text = "RF Relays Online: %d / 3\nPowered Shelters: %d\nRoute: Dispatch -> HF-01 (North)" % [tow_cnt, pwr_cnt]
	var inp_svc := InputRebindService.get_service()
	var q1 := inp_svc.get_action_key_label("quick_slot_1")
	var q4 := inp_svc.get_action_key_label("quick_slot_4")
	var dr_k := inp_svc.get_action_key_label("ui_drop_item")
	_load_lbl.text = "Carry Load: %.1f / %.0f kg%s · [%s-%s] Quick · [%s] Drop\n%s" % [
		_inventory.get_total_weight_kg(),
		_inventory.get_max_carry_weight_kg(),
		" (HEAVY)" if _inventory.is_overloaded() else "",
		q1,
		q4,
		dr_k,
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
			"repair_kit":
				qty_txt = str(_inventory.repair_kits)
				has_it = _inventory.repair_kits > 0

		btn.add_theme_stylebox_override("normal", DetourUITheme.make_slot_style(is_sel, is_eq))
		btn.add_theme_stylebox_override("hover", DetourUITheme.make_slot_style(true, is_eq))
		btn.add_theme_stylebox_override("focus", DetourUITheme.make_slot_style(true, is_eq))
		icon_tr.texture = _get_item_icon(iid)
		icon_tr.modulate = Color.WHITE if has_it else Color(0.42, 0.44, 0.46, 0.45)
		qty_lbl.text = qty_txt
		eq_lbl.visible = is_eq
		var q_act: String = String(slot.get("quick_act", ""))
		if slot.has("q_lbl") and slot["q_lbl"] is Label:
			(slot["q_lbl"] as Label).text = inp_svc.get_action_key_label(q_act) if q_act != "" else ""

	var q_order: Array[String] = ["up", "left", "right", "down"]
	var q_slot_acts := ["quick_slot_1", "quick_slot_2", "quick_slot_3", "quick_slot_4"]
	for qi in range(q_order.size()):
		var qk: String = q_order[qi]
		if not _quick_nodes.has(qk):
			continue
		var qd: Dictionary = _quick_nodes[qk]
		var mapped_id: String = _inventory.quick_slots[qi] if qi < _inventory.quick_slots.size() else ""
		qd["id"] = mapped_id
		(qd["icon"] as TextureRect).texture = _get_item_icon(mapped_id) if mapped_id != "" else null
		var qbtn: Button = qd["btn"]
		var qk_lbl: String = inp_svc.get_action_key_label(q_slot_acts[qi])
		for ch in qbtn.get_children():
			if ch is Label:
				(ch as Label).text = "[%s] %s" % [qk_lbl, mapped_id.to_upper() if mapped_id != "" else "EMPTY"]
	for hi in range(_hotbar_assign_btns.size()):
		var is_mapped: bool = hi < _inventory.quick_slots.size() and _inventory.quick_slots[hi] == _selected_item_id
		DetourUITheme.style_clean_button(_hotbar_assign_btns[hi], DetourUITheme.C_FINE_GREEN if is_mapped else DetourUITheme.C_SILVER, 10)
	if _drop_btn != null:
		_drop_btn.text = "DROP [%s]" % inp_svc.get_action_key_label("ui_drop_item")

	if _gear_summary_lbl != null:
		var csum: Dictionary = _inventory.get_clothing_summary()
		_gear_summary_lbl.text = "WARMTH +%.1f C · WIND %.0f%% · WATER %.0f%%\nWET %.0f%% · TRACTION %.2fx · CLIMB %.0f°" % [
			float(csum.get("total_warmth_c", 0.0)),
			float(csum.get("windproof_pct", 0.0)),
			float(csum.get("waterproof_pct", 0.0)),
			float(csum.get("avg_wetness", 0.0)),
			float(csum.get("slope_traction", 1.0)),
			float(csum.get("max_climb_angle_deg", 46.0)),
		]
	for slot_name in ItemRegistry.GEAR_SLOTS_ORDER:
		if not _gear_slot_btns.has(slot_name):
			continue
		var sbtn: Button = _gear_slot_btns[slot_name]
		var slbl: String = String(ItemRegistry.GEAR_SLOT_LABELS.get(slot_name, slot_name.to_upper()))
		var gid: String = String(_inventory.equipped_gear.get(slot_name, ""))
		var owned_cnt: int = _inventory.get_owned_gear_for_slot(slot_name).size()
		if gid == "":
			sbtn.text = "[%s] NONE  (%d in pack)" % [slbl, owned_cnt]
		else:
			var st: Dictionary = _inventory.owned_gear.get(gid, {"condition": 100.0, "wetness": 0.0})
			var dname: String = ItemRegistry.get_display_name(gid)
			var swap_tag: String = " [+%d]" % (owned_cnt - 1) if owned_cnt > 1 else ""
			sbtn.text = "[%s] %s · %.0f%% · W%.0f%%%s" % [
				slbl, dname, float(st.get("condition", 100.0)), float(st.get("wetness", 0.0)), swap_tag
			]
	if _gear_repair_btn != null:
		_gear_repair_btn.text = "PATCH MOST WORN GEAR  (KITS: %d)" % _inventory.repair_kits
		_gear_repair_btn.disabled = (_inventory.repair_kits <= 0)
	if _camp_water_lbl != null:
		var ill_txt: String = " · ILLNESS (%.1fh)" % _inventory.waterborne_illness_hours if _inventory.waterborne_illness_hours > 0.05 else ""
		_camp_water_lbl.text = "CLEAN %.1fL · RAW %.1fL / 5.0L · FUEL %d%s" % [
			_inventory.clean_water_liters, _inventory.raw_water_liters, _inventory.stove_fuel_burns, ill_txt
		]
		_camp_water_lbl.add_theme_color_override("font_color", DetourUITheme.resolve_text_color(DetourUITheme.C_DANGER_RED if ill_txt != "" else DetourUITheme.C_SILVER))
	if _camp_btns.has("mre"):
		(_camp_btns["mre"] as Button).text = "MRE (%d)" % _inventory.rations
		(_camp_btns["mre"] as Button).disabled = (_inventory.rations <= 0)
	if _camp_btns.has("stew"):
		(_camp_btns["stew"] as Button).text = "STEW (%d)" % _inventory.canned_stew
		(_camp_btns["stew"] as Button).disabled = (_inventory.canned_stew <= 0)
	if _camp_btns.has("mix"):
		(_camp_btns["mix"] as Button).text = "TRAIL MIX (%d)" % _inventory.trail_mix
		(_camp_btns["mix"] as Button).disabled = (_inventory.trail_mix <= 0)
	if _camp_btns.has("alpine"):
		(_camp_btns["alpine"] as Button).text = "ALPINE (%d)" % _inventory.alpine_meals
		(_camp_btns["alpine"] as Button).disabled = (_inventory.alpine_meals <= 0)
	if _camp_btns.has("raw"):
		(_camp_btns["raw"] as Button).text = "DRINK RAW (%.1fL)" % _inventory.raw_water_liters
		(_camp_btns["raw"] as Button).disabled = (_inventory.raw_water_liters < 0.25)
	if _camp_btns.has("tabs"):
		(_camp_btns["tabs"] as Button).text = "TABS (%d)" % _inventory.purification_tabs
		(_camp_btns["tabs"] as Button).disabled = (_inventory.purification_tabs <= 0 or _inventory.raw_water_liters <= 0.05)
	if _camp_btns.has("filter"):
		(_camp_btns["filter"] as Button).text = "FILTER (%dL)" % _inventory.water_filter_uses if _inventory.has_water_filter else "NO FILTER"
		(_camp_btns["filter"] as Button).disabled = (not _inventory.has_water_filter or _inventory.water_filter_uses <= 0 or _inventory.raw_water_liters <= 0.05)
	if _camp_btns.has("stove"):
		(_camp_btns["stove"] as Button).text = "STOVE (%d)" % _inventory.stove_fuel_burns if _inventory.has_camp_stove else "NO STOVE"
		(_camp_btns["stove"] as Button).disabled = (not _inventory.has_camp_stove or _inventory.stove_fuel_burns <= 0)
	var has_camp_sleep: bool = _inventory.has_sleeping_bag or _inventory.has_bivvy_sack
	var sleep_lbl: String = "BAG" if _inventory.has_sleeping_bag else ("BIVVY" if _inventory.has_bivvy_sack else "NO BAG")
	if _camp_btns.has("bivvy2"):
		(_camp_btns["bivvy2"] as Button).text = "%s 2H" % sleep_lbl
		(_camp_btns["bivvy2"] as Button).disabled = not has_camp_sleep
	if _camp_btns.has("bivvy6"):
		(_camp_btns["bivvy6"] as Button).text = "%s 6H" % sleep_lbl
		(_camp_btns["bivvy6"] as Button).disabled = not has_camp_sleep

	_update_item_description(_inspected_item_id)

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
	_ecg_status_lbl.add_theme_color_override("font_color", DetourUITheme.resolve_text_color(cond_col))
	if _ecg_panel is _ConditionECG:
		var ec := _ecg_panel as _ConditionECG
		ec.ecg_color = cond_col
		ec.pulse_speed = ecg_speed
	_ecg_vitals_lbl.text = "HUNGER %.0f%% · THIRST %.0f%%\nWARMTH %.0f%% · AWAKE %.0fh" % [_inventory.hunger, _inventory.thirst, _inventory.warmth, _inventory.hours_awake]
	if _med_status_lbl != null:
		var aff: Array[String] = _inventory.get_active_afflictions()
		if aff.is_empty():
			_med_status_lbl.text = "BODY STATUS: NO ACTIVE INJURIES OR AILMENTS"
			_med_status_lbl.add_theme_color_override("font_color", DetourUITheme.resolve_text_color(DetourUITheme.C_FINE_GREEN))
		else:
			_med_status_lbl.text = "AFFLICTIONS: " + " · ".join(aff)
			_med_status_lbl.add_theme_color_override("font_color", DetourUITheme.resolve_text_color(DetourUITheme.C_DANGER_RED))
	if _med_btns.has("bandage"):
		(_med_btns["bandage"] as Button).text = "BANDAGE (%d)" % _inventory.bandages
		(_med_btns["bandage"] as Button).disabled = (_inventory.bandages <= 0)
	if _med_btns.has("splint"):
		(_med_btns["splint"] as Button).text = "SPLINT (%d)" % _inventory.splints
		(_med_btns["splint"] as Button).disabled = (_inventory.splints <= 0)
	if _med_btns.has("antibiotics"):
		(_med_btns["antibiotics"] as Button).text = "ANTIBIO (%d)" % _inventory.antibiotics
		(_med_btns["antibiotics"] as Button).disabled = (_inventory.antibiotics <= 0)
	if _med_btns.has("electrolytes"):
		(_med_btns["electrolytes"] as Button).text = "PAIN/EL (%d)" % _inventory.electrolytes
		(_med_btns["electrolytes"] as Button).disabled = (_inventory.electrolytes <= 0)
	if _med_btns.has("hand_warmer"):
		(_med_btns["hand_warmer"] as Button).text = "WARMER (%d)" % _inventory.hand_warmers
		(_med_btns["hand_warmer"] as Button).disabled = (_inventory.hand_warmers <= 0)


func _camp_key_to_item_id(ck: String) -> String:
	match ck:
		"mre": return "ration"
		"stew": return "canned_stew"
		"mix": return "trail_mix"
		"alpine": return "alpine_meal"
		"raw": return "canteen"
		"tabs": return "purification_tabs"
		"filter": return "water_filter"
		"stove": return "camp_stove"
		"bivvy2", "bivvy6":
			return "sleeping_bag" if (_inventory != null and _inventory.has_sleeping_bag) else "bivvy_sack"
	return ""


func _format_dynamic_item_meta(iid: String) -> String:
	if _inventory == null:
		return ""
	var wt: float = ItemRegistry.get_unit_weight(iid)
	if ItemRegistry.is_clothing(iid):
		var gs: Dictionary = ItemRegistry.get_gear_spec(iid)
		var st: Dictionary = _inventory.owned_gear.get(iid, {"condition": 100.0, "wetness": 0.0})
		return "%s · WARMTH +%.1fC · WIND %.0f%% · WATER %.0f%% · COND %.0f%% · WET %.0f%%" % [
			String(gs.get("tier", "STANDARD")),
			float(gs.get("warmth_c", 0.0)),
			float(gs.get("windproof", 0.0)) * 100.0,
			float(gs.get("waterproof", 0.0)) * 100.0,
			float(st.get("condition", 100.0)),
			float(st.get("wetness", 0.0)),
		]
	var status: String = "%.2f kg" % wt
	match iid:
		"flashlight": status = "CHARGE %.0f%% · %d SPARE D-CELLS · %.2f kg" % [_inventory.flashlight_battery, _inventory.batteries, wt]
		"ration": status = "QTY %d · PACK: RUCKSACK · %.2f kg" % [_inventory.rations, wt]
		"canned_stew": status = "QTY %d · PACK: RUCKSACK · %.2f kg" % [_inventory.canned_stew, wt]
		"trail_mix": status = "QTY %d · PACK: COAT · %.2f kg" % [_inventory.trail_mix, wt]
		"alpine_meal": status = "QTY %d · PACK: RUCKSACK · %.2f kg" % [_inventory.alpine_meals, wt]
		"water", "canteen": status = "CLEAN %.1f L · RAW %.1f / 5.0 L" % [_inventory.clean_water_liters, _inventory.raw_water_liters]
		"purification_tabs": status = "QTY %d TABS · %.2f kg" % [_inventory.purification_tabs, wt]
		"water_filter": status = ("%d L LEFT · CARTRIDGE" % _inventory.water_filter_uses) if _inventory.has_water_filter else "NOT OWNED"
		"camp_stove": status = ("%d BURNS FUEL" % _inventory.stove_fuel_burns) if _inventory.has_camp_stove else "NOT OWNED"
		"bivvy_sack": status = "CARRIED" if _inventory.has_bivvy_sack else "NOT FOUND YET"
		"sleeping_bag": status = "CARRIED" if _inventory.has_sleeping_bag else "NOT FOUND YET"
		"medkit": status = "QTY %d · %.2f kg" % [_inventory.medkits, wt]
		"bandage": status = "QTY %d · STOPS BLEEDING · %.2f kg" % [_inventory.bandages, wt]
		"splint": status = "QTY %d · STABILIZES SPRAIN · %.2f kg" % [_inventory.splints, wt]
		"antibiotics": status = "QTY %d · CURES ILLNESS · %.2f kg" % [_inventory.antibiotics, wt]
		"electrolytes": status = "QTY %d · +28%% THIRST · %.2f kg" % [_inventory.electrolytes, wt]
		"hand_warmer": status = "QTY %d · +28%% WARMTH · %.2f kg" % [_inventory.hand_warmers, wt]
		"flare": status = "QTY %d · PACK: DUFFEL · %.2f kg" % [_inventory.road_flares, wt]
		"battery": status = "QTY %d · 6V CELL · %.2f kg" % [_inventory.batteries, wt]
		"compass": status = ("RECOVERED · " + ("ACTIVE" if compass_open else "READY")) if _inventory.has_compass else "NOT RECOVERED YET"
		"radio": status = "%.2f MHz · %s" % [_inventory.radio_freq_mhz, "CARRIER ON" if _inventory.radio_enabled else "STANDBY"]
		"knife": status = "CARRIED · %.2f kg" % wt
		"tools", "mechanic_tools": status = "SPARK PLUGS: %d · %.2f kg" % [_inventory.spark_plugs, wt]
		"diesel": status = "%.1f L · %.2f kg/L" % [_inventory.diesel_liters, wt]
		"repair_kit": status = "QTY %d KITS · +35%% COND · %.2f kg" % [_inventory.repair_kits, wt]
		"rucksack": status = "%s · +16 KG CAPACITY" % ("EQUIPPED" if _inventory.has_rucksack else "DROPPED IN WORLD")
		"duffel": status = "%s · +10 KG CAPACITY" % ("IN OFF-HAND" if _inventory.has_duffel else "SET DOWN")
	return status


func _update_item_description(iid: String) -> void:
	if _desc_title_lbl == null or iid == "":
		return
	_inspected_item_id = iid
	request_studio_thumbnail(iid)
	if _desc_thumb_rect != null:
		_desc_thumb_rect.texture = _get_item_icon(iid)
	_desc_title_lbl.text = ItemRegistry.get_display_name(iid)
	if _desc_meta_lbl != null:
		_desc_meta_lbl.text = _format_dynamic_item_meta(iid)
	_desc_body_lbl.text = ItemRegistry.get_examine_text(iid)
	if _desc_req_lbl != null:
		var req: String = ItemRegistry.get_requirements_text(iid)
		_desc_req_lbl.visible = (req != "" and req != "None")
		_desc_req_lbl.text = "REQUIRES: " + req
	if _desc_ctrl_lbl != null:
		var ctrl: String = ItemRegistry.get_controls_text(iid)
		_desc_ctrl_lbl.visible = (ctrl != "")
		_desc_ctrl_lbl.text = "CONTROLS: " + ctrl

func _trigger_item_action(iid: String) -> void:
	if _inventory == null:
		return
	match iid:
		"flashlight":
			if _inventory.flashlight_battery < 85.0 and _inventory.batteries > 0:
				if _inventory.batteries == 1:
					show_confirm_dialog(
						"LOAD LAST 6V BATTERY?",
						"Halogen Torch is at %.0f%%. Consuming your final spare 6V Battery resets charge to 100%%." % _inventory.flashlight_battery,
						"LOAD BATTERY",
						func():
							_inventory.swap_battery()
							_refresh_inventory_view()
					)
					return
				_inventory.swap_battery()
			elif _player != null:
				_player.flashlight_enabled = not _player.flashlight_enabled
				_play_ui_audio("flashlight_click", -3.0)
		"ration":
			if _inventory.rations <= 0 or _inventory.hunger >= 98.0:
				_inventory.eat_ration()
			elif _inventory.rations == 1:
				show_confirm_dialog(
					"EAT FINAL RATION?",
					"This is your last Vacuum-Sealed Field Ration. Restore +44%% Hunger now?",
					"EAT RATION",
					func():
						_inventory.eat_ration()
						_refresh_inventory_view()
				)
				return
			else:
				_inventory.eat_ration()
		"water":
			_inventory.drink_water()
		"medkit":
			if _inventory.medkits <= 0 or (_inventory.health >= 98.0 and _inventory.bleeding_severity <= 0.5 and _inventory.sprain_hours <= 0.05):
				_inventory.use_medkit()
			else:
				show_confirm_dialog(
					"USE EMERGENCY MEDKIT?",
					"Trauma Medkits are scarce (%d remaining). Consume 1 Medkit to restore wounds & +45%% Condition?" % _inventory.medkits,
					"USE MEDKIT",
					func():
						_inventory.use_medkit()
						_refresh_inventory_view()
				)
				return
		"repair_kit":
			_request_repair_most_worn()
			return
		"battery":
			if _inventory.batteries <= 0 or _inventory.flashlight_battery >= 95.0:
				_inventory.swap_battery()
			elif _inventory.batteries == 1 or _inventory.flashlight_battery >= 75.0:
				show_confirm_dialog(
					"SWAP 6V BATTERY?",
					"Torch is at %.0f%% with %d spare 6V battery remaining. Consume 1 cell to top off to 100%%?" % [_inventory.flashlight_battery, _inventory.batteries],
					"SWAP BATTERY",
					func():
						_inventory.swap_battery()
						_refresh_inventory_view()
				)
				return
			else:
				_inventory.swap_battery()
		"flare":
			if _inventory.road_flares <= 0:
				_inventory.consume_road_flare()
			elif _inventory.road_flares == 1 and _player != null:
				show_confirm_dialog(
					"STRIKE FINAL ROAD FLARE?",
					"This is your last Magnesium Road Flare. Igniting it will close your pack and throw it ahead.",
					"STRIKE FLARE",
					func():
						open_sheet(ActiveSheet.NONE)
						var wic := _player.get_parent().get_node_or_null("WorldInteractionController")
						if wic != null and wic.has_method("throw_road_flare"):
							wic.throw_road_flare()
				)
				return
			elif _player != null:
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
			if _inventory.has_rucksack:
				show_confirm_dialog(
					"SET DOWN EXPEDITION RUCKSACK?",
					"Drops your 65L Rucksack on the ground. Stored rations, fuel, and spare batteries stay inside the bag until picked back up.",
					"SET DOWN PACK",
					func():
						_perform_toggle_bag("rucksack")
				)
				return
			_perform_toggle_bag("rucksack")
		"duffel":
			if _inventory.has_duffel:
				show_confirm_dialog(
					"SET DOWN GEAR DUFFEL?",
					"Drops your Duffel Bag on the ground, freeing both hands so you can unfold the USGS Map [M]. Extra flares and spark plugs stay in the bag.",
					"SET DOWN DUFFEL",
					func():
						_perform_toggle_bag("duffel")
				)
				return
			_perform_toggle_bag("duffel")
		_:
			var spec := ItemRegistry.get_spec(iid)
			if not bool(spec.get("usable", true)):
				_on_inventory_action_feedback(false, "%s is used contextually (%s)." % [ItemRegistry.get_display_name(iid), ItemRegistry.get_controls_text(iid)])
	_refresh_inventory_view()


func _perform_toggle_bag(kind: String) -> void:
	if _player == null:
		return
	var wic := _player.get_parent().get_node_or_null("WorldInteractionController")
	if wic != null and wic.has_method("toggle_drop_bag"):
		var ok: bool = wic.toggle_drop_bag(kind)
		if not ok:
			_on_inventory_action_feedback(false, "Move closer to your dropped %s to pick it back up." % kind.capitalize())
	_refresh_inventory_view()


func _request_drop_item(iid: String) -> void:
	if _inventory == null or iid == "":
		return
	if iid == "rucksack" or iid == "duffel":
		_trigger_item_action(iid)
		return
	var qty_ok: bool = true
	var q_desc: String = "1x"
	match iid:
		"ration": qty_ok = _inventory.rations > 0
		"medkit": qty_ok = _inventory.medkits > 0
		"battery": qty_ok = _inventory.batteries > 0
		"flare": qty_ok = _inventory.road_flares > 0
		"diesel":
			qty_ok = _inventory.diesel_liters >= 1.0
			q_desc = "%.0fL" % minf(5.0, _inventory.diesel_liters)
		"spark_plug": qty_ok = _inventory.spark_plugs > 0
		"repair_kit": qty_ok = _inventory.repair_kits > 0
		_:
			if _player != null:
				var wic_d := _player.get_parent().get_node_or_null("WorldInteractionController")
				if wic_d != null and wic_d.has_method("drop_inventory_item"):
					wic_d.drop_inventory_item(iid)
			_refresh_inventory_view()
			return
	if not qty_ok:
		_on_inventory_action_feedback(false, "None carried to drop.")
		return
	show_confirm_dialog(
		"DROP %s?" % ItemRegistry.get_display_name(iid).to_upper(),
		"Leave %s %s on the ground here? You can recover it if you return to this spot." % [q_desc, ItemRegistry.get_display_name(iid)],
		"DROP ITEM",
		func():
			if _player != null:
				var wic := _player.get_parent().get_node_or_null("WorldInteractionController")
				if wic != null and wic.has_method("drop_inventory_item"):
					wic.drop_inventory_item(iid)
			_refresh_inventory_view()
	)


func _request_repair_most_worn() -> void:
	if _inventory == null:
		return
	if _inventory.repair_kits <= 0:
		_inventory.repair_most_worn_gear()
		_refresh_inventory_view()
		return
	var needs_repair: bool = false
	for sn in ItemRegistry.GEAR_SLOTS_ORDER:
		var gid: String = String(_inventory.equipped_gear.get(sn, ""))
		if gid != "" and _inventory.owned_gear.has(gid) and float(_inventory.owned_gear[gid].get("condition", 100.0)) < 98.0:
			needs_repair = true
			break
	if not needs_repair:
		_inventory.repair_most_worn_gear()
		_refresh_inventory_view()
		return
	if _inventory.repair_kits == 1:
		show_confirm_dialog(
			"USE LAST REPAIR KIT?",
			"Consumes your final Field Patch Kit to restore +35%% condition to your most worn garment.",
			"PATCH GEAR",
			func():
				_inventory.repair_most_worn_gear()
				_refresh_inventory_view()
		)
		return
	_inventory.repair_most_worn_gear()
	_refresh_inventory_view()


func _request_camp_action(ck: String) -> void:
	if _inventory == null:
		return
	match ck:
		"mre":
			_trigger_item_action("ration")
			return
		"stew":
			_inventory.eat_canned_stew()
		"mix":
			_inventory.eat_trail_mix()
		"alpine":
			var needs_portable: bool = (not _inventory.near_heat_source_now) and _inventory.has_camp_stove and _inventory.stove_fuel_burns == 1
			if _inventory.alpine_meals > 0 and _inventory.clean_water_liters >= 0.35 and (needs_portable or _inventory.alpine_meals == 1):
				show_confirm_dialog(
					"COOK SCARCE ALPINE MEAL?",
					"Prepares Freeze-Dried Alpine Meal using 0.35L clean water%s." % (" and your final stove fuel burn" if needs_portable else ""),
					"COOK MEAL",
					func():
						_inventory.cook_alpine_meal(false)
						_refresh_inventory_view()
				)
				return
			_inventory.cook_alpine_meal(false)
		"raw":
			if _inventory.raw_water_liters >= 0.25:
				show_confirm_dialog(
					"DRINK UNTREATED CREEK WATER?",
					"High risk of Waterborne Illness (requires scarce Antibiotics). Boil, pump-filter, or drop a purification tablet if possible.",
					"DRINK RAW",
					func():
						_inventory.drink_raw_water()
						_refresh_inventory_view()
				)
				return
			_inventory.drink_raw_water()
		"tabs":
			if _inventory.purification_tabs == 1 and _inventory.raw_water_liters > 0.05:
				show_confirm_dialog(
					"USE FINAL IODINE TABLET?",
					"Purifies up to 2.0L untreated water using your last Purification Tablet.",
					"PURIFY",
					func():
						_inventory.purify_with_tabs()
						_refresh_inventory_view()
				)
				return
			_inventory.purify_with_tabs()
		"filter":
			_inventory.purify_with_filter()
		"stove":
			var has_snow: bool = (_clock != null and _clock.snow_cover >= 0.25)
			if _inventory.has_camp_stove and _inventory.stove_fuel_burns == 1:
				show_confirm_dialog(
					"USE FINAL STOVE FUEL BURN?",
					"Burns your last pressurized Isobutane charge to boil water, melt snow, or warm hands.",
					"LIGHT STOVE",
					func():
						_inventory.use_camp_stove(has_snow)
						_refresh_inventory_view()
				)
				return
			_inventory.use_camp_stove(has_snow)
		"bivvy2":
			var cr2: float = _clock.ambient_cold_rate if _clock != null else 1.6
			var pr2: bool = _clock != null and _clock.weather in [WorldClockWeather.WeatherState.DRIZZLE, WorldClockWeather.WeatherState.HEAVY_RAIN, WorldClockWeather.WeatherState.SLEET, WorldClockWeather.WeatherState.WINTER_BLIZZARD]
			if _inventory.rest_outdoor_camp(2.0, cr2, pr2) and _clock != null:
				_clock.time_of_day_sec = fmod(_clock.time_of_day_sec + 2.0 * 3600.0, 86400.0)
		"bivvy6":
			var cr6: float = _clock.ambient_cold_rate if _clock != null else 1.6
			var pr6: bool = _clock != null and _clock.weather in [WorldClockWeather.WeatherState.DRIZZLE, WorldClockWeather.WeatherState.HEAVY_RAIN, WorldClockWeather.WeatherState.SLEET, WorldClockWeather.WeatherState.WINTER_BLIZZARD]
			if _inventory.rest_outdoor_camp(6.0, cr6, pr6) and _clock != null:
				_clock.time_of_day_sec = fmod(_clock.time_of_day_sec + 6.0 * 3600.0, 86400.0)
	_refresh_inventory_view()


func _request_med_action(mk: String) -> void:
	if _inventory == null:
		return
	match mk:
		"bandage":
			if _inventory.bandages == 1 and (_inventory.bleeding_severity > 0.5 or _inventory.health < 98.0):
				show_confirm_dialog(
					"USE FINAL BANDAGE?",
					"Consumes your last Hemostatic Field Bandage.",
					"APPLY BANDAGE",
					func():
						_inventory.use_bandage()
						_refresh_inventory_view()
				)
				return
			_inventory.use_bandage()
		"splint":
			_inventory.use_splint()
		"antibiotics":
			if _inventory.antibiotics == 1 and _inventory.waterborne_illness_hours > 0.05:
				show_confirm_dialog(
					"TAKE FINAL ANTIBIOTICS?",
					"Consumes your final Antibiotics & Charcoal dose to cure Waterborne Illness.",
					"TAKE DOSE",
					func():
						_inventory.use_antibiotics()
						_refresh_inventory_view()
				)
				return
			_inventory.use_antibiotics()
		"electrolytes":
			_inventory.use_electrolytes()
		"hand_warmer":
			_inventory.use_hand_warmer()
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

	for iid in [
		"flashlight", "ration", "water", "canteen", "medkit", "flare", "battery", "compass",
		"radio", "knife", "tools", "mechanic_tools", "diesel", "repair_kit", "rucksack", "duffel",
		"canned_stew", "trail_mix", "alpine_meal", "purification_tabs", "water_filter",
		"camp_stove", "stove_fuel", "bivvy_sack", "sleeping_bag",
		"bandage", "splint", "antibiotics", "electrolytes", "hand_warmer",
	]:
		request_studio_thumbnail(iid)
	if _inventory != null:
		for slot_name in ItemRegistry.GEAR_SLOTS_ORDER:
			var gid: String = String(_inventory.equipped_gear.get(slot_name, ""))
			if gid != "":
				request_studio_thumbnail(gid)


func request_studio_thumbnail(iid: String) -> void:
	if iid == "" or _thumb_cache.has(iid) or not ItemRegistry.has_item(iid):
		return
	for q in _thumb_queue:
		if String(q.get("id", "")) == iid:
			return
	if String(_thumb_inflight.get("id", "")) == iid:
		return
	_thumb_queue.append({"id": iid})


func _get_item_icon(iid: String) -> Texture2D:
	if _thumb_cache.has(iid):
		return _thumb_cache[iid]
	request_studio_thumbnail(iid)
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
				for sy in range(0, tex_img.get_height(), 8):
					for sx in range(0, tex_img.get_width(), 8):
						if tex_img.get_pixel(sx, sy).a > 0.05:
							found_alpha = true
							break
					if found_alpha:
						break
				if found_alpha:
					_thumb_cache[iid] = ImageTexture.create_from_image(tex_img)
					if active_sheet == ActiveSheet.BAG_INSPECT:
						if _inspected_item_id == iid and _desc_thumb_rect != null:
							_desc_thumb_rect.texture = _thumb_cache[iid]
						_refresh_inventory_view()
			_thumb_inflight.clear()
		return

	if _thumb_queue.is_empty() or _thumb_stage == null:
		return

	var next_item: Dictionary = _thumb_queue.pop_front()
	var item_id: String = String(next_item["id"])
	for c in _thumb_stage.get_children():
		c.queue_free()

	var studio_spec: Dictionary = ItemRegistry.get_studio_spec(item_id)
	var model_root := _instantiate_studio_item(studio_spec)
	if model_root == null:
		return
	var pivot := Node3D.new()
	_thumb_stage.add_child(pivot)
	pivot.add_child(model_root)
	_center_and_frame_studio_node(pivot, model_root, studio_spec)
	_thumb_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_thumb_inflight = next_item
	_thumb_wait_frames = 2


func _instantiate_studio_item(studio_spec: Dictionary) -> Node3D:
	var path: String = String(studio_spec.get("model", ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	var ps: PackedScene = load(path) as PackedScene
	if ps == null:
		return null
	var root_n: Node3D = ps.instantiate() as Node3D
	if root_n == null:
		return null
	var tint: Color = studio_spec.get("tint", Color.WHITE) as Color
	var rough: float = float(studio_spec.get("roughness", -1.0))
	if tint != Color.WHITE or rough >= 0.0:
		_apply_studio_material_tuning(root_n, tint, rough)
	return root_n


func _apply_studio_material_tuning(n: Node, tint: Color, rough: float) -> void:
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var src: Material = mi.get_active_material(s)
					var mat: StandardMaterial3D
					if src is StandardMaterial3D:
						mat = (src as StandardMaterial3D).duplicate() as StandardMaterial3D
					else:
						mat = StandardMaterial3D.new()
					if tint != Color.WHITE:
						mat.albedo_color = tint
					if rough >= 0.0:
						mat.roughness = rough
					mi.set_surface_override_material(s, mat)
		for ch in cur.get_children():
			stack.append(ch)


func _center_and_frame_studio_node(pivot: Node3D, n: Node3D, studio_spec: Dictionary) -> void:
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
	var is_wide: bool = bool(studio_spec.get("wide", false))
	var target_span: float = 1.24 if is_wide else 1.04
	var sc: float = target_span / max_dim
	n.scale = Vector3.ONE * sc
	n.position = -aabb.get_center() * sc
	pivot.rotation_degrees = studio_spec.get("rot", Vector3(18.0, -34.0, 10.0)) as Vector3


func _pencil_color(idx: int) -> Color:
	return UsgsMapController.PENCIL_COLORS[clampi(idx, 0, UsgsMapController.PENCIL_COLORS.size() - 1)]


func _build_usgs_map_panel() -> void:
	_map_panel = PanelContainer.new()
	_map_panel.anchor_left = 0.02; _map_panel.anchor_right = 0.98
	_map_panel.anchor_top = 0.115; _map_panel.anchor_bottom = 0.96
	_map_panel.visible = false
	_map_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.03, 0.035, 0.042, 0.92), DetourUITheme.C_BORDER_SUBTLE, 18, 14))
	_sheets_safe_frame.add_child(_map_panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	_map_panel.add_child(hb)

	_usgs_map = UsgsMapController.new()
	_usgs_map.name = "UsgsMapController"
	_usgs_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_usgs_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_usgs_map.size_flags_stretch_ratio = 2.05
	_usgs_map.status_text_changed.connect(func(txt: String):
		if _map_coord_lbl != null:
			_map_coord_lbl.text = txt
	)
	_usgs_map.toast_requested.connect(_show_toast)
	hb.add_child(_usgs_map)

	var side_sc := ScrollContainer.new()
	side_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_sc.size_flags_stretch_ratio = 0.85
	side_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hb.add_child(side_sc)

	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 8)
	side_sc.add_child(side)

	var t_lbl := Label.new()
	t_lbl.text = "CASCADE QUADRANGLE · 64 KM"
	DetourUITheme.style_label(t_lbl, DetourUITheme.FONT_HEADER, 17, DetourUITheme.C_BONE)
	side.add_child(t_lbl)

	_map_coord_lbl = Label.new()
	_map_coord_lbl.text = "HOVER MAP FOR UTM GRID & ELEV (NO GPS)"
	DetourUITheme.style_label(_map_coord_lbl, DetourUITheme.FONT_TECH, 10, DetourUITheme.C_SILVER)
	side.add_child(_map_coord_lbl)
	side.add_child(DetourUITheme.make_hairline(250.0, Color(0.5, 0.55, 0.60, 0.35)))

	# Zoom & View Controls
	var z_lbl := Label.new()
	z_lbl.text = "VIEW & ZOOM (WHEEL / RIGHT-DRAG PAN)"
	DetourUITheme.style_label(z_lbl, DetourUITheme.FONT_MONO_BOLD, 11, DetourUITheme.C_SILVER)
	side.add_child(z_lbl)

	var z_row := HBoxContainer.new()
	z_row.add_theme_constant_override("separation", 5)
	side.add_child(z_row)
	var z_defs := [["ZOOM +", 0], ["ZOOM -", 1], ["FIT 64K", 2], ["CRASH", 3]]
	_map_zoom_btns.clear()
	for zd in z_defs:
		var zb := Button.new(); zb.text = String(zd[0])
		zb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DetourUITheme.style_clean_button(zb, DetourUITheme.C_SILVER, 10)
		var act: int = int(zd[1])
		zb.pressed.connect(func():
			match act:
				0: _usgs_map.zoom_by(1.4)
				1: _usgs_map.zoom_by(1.0 / 1.4)
				2: _usgs_map.reset_view_full()
				3: _usgs_map.center_on_crash_site()
		)
		z_row.add_child(zb)
		_map_zoom_btns.append(zb)

	# Tool Mode Buttons
	var m_lbl := Label.new()
	m_lbl.text = "TOOL MODE"
	DetourUITheme.style_label(m_lbl, DetourUITheme.FONT_MONO_BOLD, 11, DetourUITheme.C_SILVER)
	side.add_child(m_lbl)

	var m_row := HBoxContainer.new()
	m_row.add_theme_constant_override("separation", 5)
	side.add_child(m_row)
	var tool_names := ["PAN", "ROUTE", "MARK", "ERASE"]
	for ti in range(4):
		var tb := Button.new(); tb.text = tool_names[ti]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DetourUITheme.style_clean_button(tb, DetourUITheme.C_BONE if ti == 0 else DetourUITheme.C_SILVER, 10)
		var t_idx: int = ti
		tb.pressed.connect(func():
			_usgs_map.set_tool_mode(t_idx)
			for j in range(_map_tool_btns.size()):
				DetourUITheme.style_clean_button(_map_tool_btns[j], DetourUITheme.C_FINE_GREEN if j == t_idx else DetourUITheme.C_SILVER, 10)
		)
		m_row.add_child(tb)
		_map_tool_btns.append(tb)

	# Marker Symbol Selector
	var s_lbl := Label.new()
	s_lbl.text = "MARKER SYMBOL"
	DetourUITheme.style_label(s_lbl, DetourUITheme.FONT_MONO_BOLD, 11, DetourUITheme.C_SILVER)
	side.add_child(s_lbl)

	var s_row := HBoxContainer.new()
	s_row.add_theme_constant_override("separation", 5)
	side.add_child(s_row)
	var stamp_defs := [["X HAZ", "X"], ["▲ CAMP", "SHELTER"], ["● ITEM", "SUPPLY"], ["★ OBJ", "STAR"]]
	for si in range(stamp_defs.size()):
		var sb := Button.new(); sb.text = String(stamp_defs[si][0])
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DetourUITheme.style_clean_button(sb, DetourUITheme.C_SILVER, 10)
		var s_code: String = String(stamp_defs[si][1])
		var s_idx: int = si
		sb.pressed.connect(func():
			_usgs_map.set_stamp_type(s_code)
			_usgs_map.set_tool_mode(UsgsMapController.ToolMode.PLACE_MARK)
			for j in range(_map_tool_btns.size()):
				DetourUITheme.style_clean_button(_map_tool_btns[j], DetourUITheme.C_FINE_GREEN if j == UsgsMapController.ToolMode.PLACE_MARK else DetourUITheme.C_SILVER, 10)
			for j in range(_map_stamp_btns.size()):
				DetourUITheme.style_clean_button(_map_stamp_btns[j], DetourUITheme.C_FINE_GREEN if j == s_idx else DetourUITheme.C_SILVER, 10)
		)
		s_row.add_child(sb)
		_map_stamp_btns.append(sb)

	# Grease Pencil Colors
	var p_lbl := Label.new()
	p_lbl.text = "GREASE PENCIL COLOR"
	DetourUITheme.style_label(p_lbl, DetourUITheme.FONT_MONO_BOLD, 11, DetourUITheme.C_SILVER)
	side.add_child(p_lbl)

	var phb := HBoxContainer.new()
	phb.add_theme_constant_override("separation", 6)
	side.add_child(phb)
	var pnames := ["RED", "BLUE", "YELLOW"]
	for pi in range(3):
		var b := Button.new(); b.text = pnames[pi]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DetourUITheme.style_clean_button(b, _pencil_color(pi), 10)
		var ci: int = pi
		b.pressed.connect(func(): _usgs_map.set_color_idx(ci))
		phb.add_child(b)
		_map_pencil_btns.append(b)

	side.add_child(DetourUITheme.make_hairline(250.0, Color(0.5, 0.55, 0.60, 0.25)))

	# Dead-Reckoning & Cleanup Buttons
	_map_pos_btn = Button.new()
	_map_pos_btn.text = "MARK CURRENT POS (DR FIX)"
	DetourUITheme.style_clean_button(_map_pos_btn, DetourUITheme.C_FINE_GREEN, 11)
	_map_pos_btn.pressed.connect(func():
		_usgs_map.mark_current_position()
		_play_ui_audio("paper_turn", -7.0)
	)
	side.add_child(_map_pos_btn)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	side.add_child(act_row)

	_map_undo_btn = Button.new(); _map_undo_btn.text = "UNDO LAST"
	_map_undo_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DetourUITheme.style_clean_button(_map_undo_btn, DetourUITheme.C_CAUTION_AMBER, 10)
	_map_undo_btn.pressed.connect(func():
		_usgs_map.undo_last_mark()
	)
	act_row.add_child(_map_undo_btn)

	_map_clr_btn = Button.new(); _map_clr_btn.text = "CLEAR ALL"
	_map_clr_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DetourUITheme.style_clean_button(_map_clr_btn, Color(0.85, 0.28, 0.24), 10)
	_map_clr_btn.pressed.connect(func():
		if _delta_store != null and _delta_store.map_strokes.is_empty():
			_on_inventory_action_feedback(false, "No grease-pencil marks or stamps on the map to clear.")
			return
		show_confirm_dialog(
			"ERASE ALL MAP MARKINGS?",
			"Permanently clears all hand-drawn grease-pencil routes and map stamps across the 64km Cascade Quadrangle.",
			"ERASE ALL",
			func():
				_usgs_map.clear_all_marks()
		)
	)
	act_row.add_child(_map_clr_btn)

	var leg := Label.new()
	leg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	leg.text = "PRE-PRINTED: Contours, Rivers, Roads, Power Lines, Relay Towers.\nUNDISCOVERED: Safe Houses, Outposts, Caches (mark manually)."
	DetourUITheme.style_label(leg, DetourUITheme.FONT_MONO, 10, Color(0.68, 0.72, 0.76, 0.85))
	side.add_child(leg)

	side.add_spacer(false)
	side.add_child(DetourUITheme.make_action_prompt("toggle_map", "Fold Paper Map", 20.0))


func _build_files_panel() -> void:
	_files_panel = PanelContainer.new()
	_files_panel.anchor_left = 0.04; _files_panel.anchor_right = 0.96
	_files_panel.anchor_top = 0.12; _files_panel.anchor_bottom = 0.95
	_files_panel.visible = false
	_files_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.03, 0.035, 0.042, 0.90), DetourUITheme.C_BORDER_SUBTLE, 20, 16))
	_sheets_safe_frame.add_child(_files_panel)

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

	_radio_jump_btn = Button.new()
	_radio_jump_btn.text = "[%s] OPEN HANDHELD RADIO TUNER" % InputRebindService.get_service().get_action_key_label("toggle_radio")
	DetourUITheme.style_clean_button(_radio_jump_btn, DetourUITheme.C_FINE_GREEN, 12)
	_radio_jump_btn.pressed.connect(func(): active_sheet = ActiveSheet.NONE; open_sheet(ActiveSheet.RADIO_FACE))
	left_col.add_child(_radio_jump_btn)

	# Right Document Archival Sheet (online CC0 ambientCG Paper003 seamless texture)
	_paper_sheet_panel = PanelContainer.new()
	_paper_sheet_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_paper_sheet_panel.size_flags_stretch_ratio = 1.25
	_paper_sheet_panel.clip_contents = true
	_paper_sheet_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.86, 0.83, 0.78, 0.98), Color(0.32, 0.29, 0.25, 0.88), 0, 0))
	hb.add_child(_paper_sheet_panel)

	var paper_bg := TextureRect.new()
	paper_bg.texture = DetourUITheme.tex(DetourUITheme.TEX_PAPER_SHEET)
	paper_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper_bg.stretch_mode = TextureRect.STRETCH_SCALE
	paper_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper_bg.modulate = Color(0.96, 0.94, 0.90, 0.55)
	_paper_sheet_panel.add_child(paper_bg)

	var paper_mc := MarginContainer.new()
	paper_mc.add_theme_constant_override("margin_left", 28)
	paper_mc.add_theme_constant_override("margin_right", 28)
	paper_mc.add_theme_constant_override("margin_top", 24)
	paper_mc.add_theme_constant_override("margin_bottom", 24)
	_paper_sheet_panel.add_child(paper_mc)

	var doc_vb := VBoxContainer.new()
	doc_vb.add_theme_constant_override("separation", 8)
	paper_mc.add_child(doc_vb)

	_file_detail_meta_lbl = Label.new()
	DetourUITheme.style_label(_file_detail_meta_lbl, DetourUITheme.FONT_TECH, 12, Color(0.36, 0.30, 0.24))
	doc_vb.add_child(_file_detail_meta_lbl)

	_file_detail_title_lbl = Label.new()
	_file_detail_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_file_detail_title_lbl, DetourUITheme.FONT_STAMP, 20, Color(0.14, 0.12, 0.10))
	doc_vb.add_child(_file_detail_title_lbl)

	doc_vb.add_child(DetourUITheme.make_hairline(360.0, Color(0.25, 0.22, 0.18, 0.45)))

	_file_detail_body = RichTextLabel.new()
	_file_detail_body.bbcode_enabled = true
	_file_detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	DetourUITheme.style_rich_text(_file_detail_body, DetourUITheme.FONT_MONO, 14, Color(0.18, 0.16, 0.14))
	doc_vb.add_child(_file_detail_body)


func open_latest_logbook_entry() -> void:
	if _delta_store != null and not _delta_store.logbook_entries.is_empty():
		_selected_log_idx = _delta_store.logbook_entries.size() - 1
	if active_sheet == ActiveSheet.LOGBOOK:
		_refresh_files_view()
	else:
		open_sheet(ActiveSheet.LOGBOOK)


func _refresh_files_view() -> void:
	if _file_list_box == null or _delta_store == null:
		return
	for c in _file_list_box.get_children():
		c.queue_free()
	_file_entry_btns.clear()
	var entries: Array = _delta_store.logbook_entries
	if entries.is_empty():
		return
	_selected_log_idx = clampi(_selected_log_idx, 0, entries.size() - 1)
	for i in range(entries.size()):
		var ent: Dictionary = entries[i]
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_ALL
		btn.text = "%02d · %s" % [i + 1, String(ent.get("title", "LOG"))]
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.clip_text = true
		DetourUITheme.style_clean_button(btn, DetourUITheme.C_BONE if i == _selected_log_idx else DetourUITheme.C_BORDER_SUBTLE, 12)
		var idx: int = i
		btn.pressed.connect(func():
			_selected_log_idx = idx
			_refresh_files_view()
		)
		_file_list_box.add_child(btn)
		_file_entry_btns.append(btn)

	for i in range(_file_entry_btns.size()):
		var b := _file_entry_btns[i]
		b.focus_mode = Control.FOCUS_ALL
		if i > 0:
			b.focus_neighbor_top = b.get_path_to(_file_entry_btns[i - 1])
		elif _tab_files_btn != null:
			b.focus_neighbor_top = b.get_path_to(_tab_files_btn)
		if i + 1 < _file_entry_btns.size():
			b.focus_neighbor_bottom = b.get_path_to(_file_entry_btns[i + 1])
		elif _radio_jump_btn != null:
			b.focus_neighbor_bottom = b.get_path_to(_radio_jump_btn)
	if _radio_jump_btn != null and not _file_entry_btns.is_empty():
		_radio_jump_btn.focus_neighbor_top = _radio_jump_btn.get_path_to(_file_entry_btns[_file_entry_btns.size() - 1])
	_hook_ui_buttons_in_subtree(_file_list_box)
	if active_sheet == ActiveSheet.LOGBOOK and _selected_log_idx < _file_entry_btns.size():
		_file_entry_btns[_selected_log_idx].call_deferred("grab_focus")

	var sel: Dictionary = entries[_selected_log_idx]
	_file_detail_meta_lbl.text = "%s  ·  %s  ·  WEATHER: %s" % [sel.get("date", ""), sel.get("time", ""), sel.get("weather", "")]
	_file_detail_title_lbl.text = String(sel.get("title", ""))
	_file_detail_body.text = "\n" + String(sel.get("body", ""))


func _build_radio_panel() -> void:
	_radio_panel = PanelContainer.new()
	_radio_panel.anchor_left = 0.20; _radio_panel.anchor_right = 0.80
	_radio_panel.anchor_top = 0.14; _radio_panel.anchor_bottom = 0.75
	_radio_panel.visible = false
	_radio_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.035, 0.040, 0.048, 0.94), Color(0.55, 0.58, 0.62, 0.65), 24, 20))
	_sheets_safe_frame.add_child(_radio_panel)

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
	tune_hb.add_theme_constant_override("separation", 6)
	vb.add_child(tune_hb)
	_radio_tune_btns.clear()
	for step_val in [-0.25, -0.05, -0.01, 0.01, 0.05, 0.25]:
		var btn := Button.new()
		btn.text = "%+.2f" % step_val
		btn.tooltip_text = "%+.2f MHz VFO tune step" % step_val
		DetourUITheme.style_clean_button(btn, DetourUITheme.C_BONE, 11)
		var dv: float = step_val
		btn.pressed.connect(func():
			if _inventory != null:
				_inventory.radio_freq_mhz = snappedf(clampf(_inventory.radio_freq_mhz + dv, 146.00, 152.00), 0.01)
				_refresh_radio_panel()
		)
		tune_hb.add_child(btn)
		_radio_tune_btns.append(btn)

	_radio_lock_bar = ProgressBar.new()
	_radio_lock_bar.max_value = 100.0
	_radio_lock_bar.custom_minimum_size = Vector2(0, 14)
	vb.add_child(_radio_lock_bar)

	_radio_status_lbl = Label.new()
	_radio_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_radio_status_lbl, DetourUITheme.FONT_MONO, 13, DetourUITheme.C_SILVER)
	vb.add_child(_radio_status_lbl)

	var cell_hb := HBoxContainer.new()
	cell_hb.add_theme_constant_override("separation", 10)
	vb.add_child(cell_hb)
	_radio_cell_lbl = Label.new()
	_radio_cell_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DetourUITheme.style_label(_radio_cell_lbl, DetourUITheme.FONT_MONO, 12, DetourUITheme.C_BONE)
	cell_hb.add_child(_radio_cell_lbl)
	_radio_battery_btn = Button.new(); _radio_battery_btn.text = "SWAP 6V CELL"
	DetourUITheme.style_clean_button(_radio_battery_btn, DetourUITheme.C_BONE, 11)
	_radio_battery_btn.pressed.connect(func():
		if _inventory != null:
			_inventory.swap_radio_battery()
			_refresh_radio_panel()
	)
	cell_hb.add_child(_radio_battery_btn)

	var vol_hb := HBoxContainer.new()
	vol_hb.add_theme_constant_override("separation", 10)
	vb.add_child(vol_hb)
	_radio_vol_lbl = Label.new()
	_radio_vol_lbl.custom_minimum_size = Vector2(180, 0)
	DetourUITheme.style_label(_radio_vol_lbl, DetourUITheme.FONT_MONO, 11, DetourUITheme.C_SILVER)
	vol_hb.add_child(_radio_vol_lbl)
	_radio_vol_slider = HSlider.new()
	_radio_vol_slider.min_value = 0.0; _radio_vol_slider.max_value = 1.0; _radio_vol_slider.step = 0.05
	_radio_vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_radio_vol_slider.value_changed.connect(func(v: float):
		if _inventory != null:
			_inventory.radio_volume = v
			_refresh_radio_panel()
	)
	vol_hb.add_child(_radio_vol_slider)

	var mask_hint := Label.new()
	mask_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mask_hint.text = "Tactical tradeoff: higher speaker gain eases dread but masks nearby footsteps, clicks, and blight rustling."
	DetourUITheme.style_label(mask_hint, DetourUITheme.FONT_MONO, 11, DetourUITheme.C_DIM)
	vb.add_child(mask_hint)

	var _radio_deploy_btn := Button.new()
	_radio_deploy_btn.text = "DEPLOY PORTABLE RADIO BOX"
	_radio_deploy_btn.name = "RadioDeployBtn"
	DetourUITheme.style_clean_button(_radio_deploy_btn, DetourUITheme.C_SILVER, 11)
	_radio_deploy_btn.pressed.connect(func():
		if _inventory != null and _radio_music_ref != null and _player != null:
			if _inventory.has_portable_radio_box:
				_inventory.has_portable_radio_box = false
				var drop_p := _player.global_position - Basis(Vector3.UP, _player.rotation.y).z * 1.1
				_radio_music_ref.deploy_portable_radio_box(drop_p)
				_show_toast("Deployed Portable Field Radio Box — running local carrier static.")
				_refresh_radio_panel()
			else:
				_show_toast("No portable radio box carried — pick one up at an Outpost or Relay shack.")
	)
	vb.add_child(_radio_deploy_btn)

	_radio_toggle_btn = Button.new(); _radio_toggle_btn.text = "TOGGLE AUDIO CARRIER"
	DetourUITheme.style_clean_button(_radio_toggle_btn, DetourUITheme.C_CAUTION_AMBER, 12)
	_radio_toggle_btn.pressed.connect(func():
		if _inventory != null:
			_inventory.radio_enabled = not _inventory.radio_enabled
			_refresh_radio_panel()
	)
	vb.add_child(_radio_toggle_btn)


func _refresh_radio_panel() -> void:
	if _inventory == null or _radio_freq_lbl == null:
		return
	var f: float = _inventory.radio_freq_mhz
	_radio_freq_lbl.text = "%.2f MHz" % f
	var match_txt: String = "STATIC CARRIER — Sweep 148.20..151.85 MHz (50 kHz grid) for powered relay locks."
	var sig_val: float = 12.0
	if _radio_music_ref != null:
		var rec := _radio_music_ref.compute_reception()
		sig_val = float(rec["signal"])
		match_txt = String(rec["status"])
	else:
		var tier_now: int = _delta_store.relay_escalation_tier if _delta_store != null else 0
		if absf(f - 148.42) < 0.025:
			sig_val = 42.0 if tier_now == 0 else minf(92.0, 42.0 + float(tier_now) * 16.0)
			if tier_now == 0:
				match_txt = "OFF-GRID SPLIT CARRIER (148.42 MHz) · +20 kHz above Ch. 5 · Faint single-click pulse, no voice."
			elif tier_now == 1:
				match_txt = "OFF-GRID SPLIT CARRIER (148.42 MHz) · Dry static click followed by clipped unmodulated hum."
			elif tier_now == 2:
				match_txt = "OFF-GRID SPLIT CARRIER (148.42 MHz) · Intermittent breathless carrier echo across ridge steel."
			else:
				match_txt = "OFF-GRID SPLIT CARRIER (148.42 MHz) · Continuous resonant lock converging north on Station HF-01."
		if _delta_store != null:
			for tid in _delta_store.activated_towers.keys():
				var t: Dictionary = _delta_store.activated_towers[tid]
				var tf: float = float(t["freq_mhz"])
				if absf(tf - f) < 0.024:
					sig_val = 96.0
					match_txt = "SIGNAL LOCKED: %s · Automated emergency beacon active." % t["name"]
					break
	_radio_lock_bar.value = sig_val
	_radio_status_lbl.text = match_txt
	if _radio_cell_lbl != null:
		_radio_cell_lbl.text = "RADIO CELL: %.0f%%  ·  SPARE 6V: %d  ·  %s" % [_inventory.radio_battery, _inventory.batteries, "ON" if _inventory.radio_enabled else "STANDBY"]
	if _radio_vol_lbl != null:
		_radio_vol_lbl.text = "SPEAKER GAIN: %.0f%%" % (_inventory.radio_volume * 100.0)
	if _radio_vol_slider != null and absf(_radio_vol_slider.value - _inventory.radio_volume) > 0.01:
		_radio_vol_slider.set_value_no_signal(_inventory.radio_volume)
	if _radio_toggle_btn != null:
		_radio_toggle_btn.text = "POWER OFF RECEIVER" if _inventory.radio_enabled else "POWER ON RECEIVER"
	var dep_btn := _radio_panel.find_child("RadioDeployBtn", true, false) as Button
	if dep_btn != null:
		dep_btn.disabled = not _inventory.has_portable_radio_box
		dep_btn.text = "DEPLOY PORTABLE RADIO BOX (CARRIED)" if _inventory.has_portable_radio_box else "NO PORTABLE RADIO BOX CARRIED"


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


func _build_hotbar_strip(_root: Control) -> void:
	_hotbar_wrap = CenterContainer.new()
	_hotbar_wrap.visible = false
	_hotbar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_hud_stack.add_child(_hotbar_wrap)

	_hotbar_strip = PanelContainer.new()
	_hotbar_strip.visible = false
	_hotbar_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hotbar_strip.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.02, 0.025, 0.032, 0.84), DetourUITheme.C_BORDER_SUBTLE, 10, 6))
	_hotbar_wrap.add_child(_hotbar_strip)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	_hotbar_strip.add_child(hb)

	for i in range(4):
		var sp := PanelContainer.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp.custom_minimum_size = Vector2(110, 60)
		sp.add_theme_stylebox_override("panel", DetourUITheme.make_slot_style(false))
		hb.add_child(sp)

		var cell := Control.new()
		cell.set_anchors_preset(Control.PRESET_FULL_RECT)
		sp.add_child(cell)

		var icon_tr := TextureRect.new()
		icon_tr.anchor_left = 0.12; icon_tr.anchor_right = 0.88
		icon_tr.anchor_top = 0.14; icon_tr.anchor_bottom = 0.74
		icon_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(icon_tr)

		var kl := Label.new()
		kl.text = "[%d]" % (i + 1)
		kl.anchor_left = 0.04; kl.anchor_right = 0.35
		kl.anchor_top = 0.02; kl.anchor_bottom = 0.30
		DetourUITheme.style_label(kl, DetourUITheme.FONT_TECH, 10, DetourUITheme.C_SILVER)
		cell.add_child(kl)

		var ql := Label.new()
		ql.text = ""
		ql.anchor_left = 0.55; ql.anchor_right = 0.96
		ql.anchor_top = 0.02; ql.anchor_bottom = 0.30
		ql.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		DetourUITheme.style_label(ql, DetourUITheme.FONT_TECH, 10, DetourUITheme.C_BONE)
		cell.add_child(ql)

		var nl := Label.new()
		nl.text = "EMPTY"
		nl.anchor_left = 0.04; nl.anchor_right = 0.96
		nl.anchor_top = 0.72; nl.anchor_bottom = 0.98
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		DetourUITheme.style_label(nl, DetourUITheme.FONT_MONO_BOLD, 10, DetourUITheme.C_BONE)
		cell.add_child(nl)

		_hotbar_strip_slots.append({"panel": sp, "icon": icon_tr, "key": kl, "qty": ql, "name": nl})


func _item_qty_short(iid: String) -> String:
	if _inventory == null:
		return ""
	match iid:
		"flashlight": return "%.0f%%" % _inventory.flashlight_battery
		"ration": return str(_inventory.rations)
		"water", "canteen": return "%.1fL" % (_inventory.clean_water_liters + _inventory.raw_water_liters)
		"medkit": return str(_inventory.medkits)
		"flare": return str(_inventory.road_flares)
		"battery": return str(_inventory.batteries)
		"diesel": return "%.0fL" % _inventory.diesel_liters
		"radio": return "%.1f" % _inventory.radio_freq_mhz
	return ""


func _refresh_hotbar_strip() -> void:
	if _inventory == null:
		return
	var inp_svc := InputRebindService.get_service()
	var q_acts := ["quick_slot_1", "quick_slot_2", "quick_slot_3", "quick_slot_4"]
	for i in range(mini(4, _hotbar_strip_slots.size())):
		var sl: Dictionary = _hotbar_strip_slots[i]
		var iid: String = _inventory.quick_slots[i] if i < _inventory.quick_slots.size() else ""
		var is_active: bool = (i == _inventory.active_hotbar_slot and _inventory.equipped_item_id == iid and iid != "")
		(sl["panel"] as PanelContainer).add_theme_stylebox_override("panel", DetourUITheme.make_slot_style(is_active))
		(sl["icon"] as TextureRect).texture = _get_item_icon(iid) if iid != "" else null
		(sl["qty"] as Label).text = _item_qty_short(iid)
		(sl["name"] as Label).text = iid.to_upper() if iid != "" else "EMPTY"
		var kl := sl["key"] as Label
		kl.text = "[%s]" % inp_svc.get_action_key_label(q_acts[i])
		kl.add_theme_color_override("font_color", DetourUITheme.resolve_text_color(DetourUITheme.C_FINE_GREEN if is_active else DetourUITheme.C_SILVER))


func _show_toast(msg: String, is_error: bool = false) -> void:
	if _toast_pill == null or _toast_lbl == null:
		return
	var border_col: Color = DetourUITheme.C_DANGER_RED if is_error else Color(0.62, 0.65, 0.68, 0.45)
	_toast_pill.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.02, 0.025, 0.03, 0.90), border_col, 14, 6))
	_toast_lbl.text = msg
	_toast_lbl.add_theme_color_override("font_color", DetourUITheme.resolve_text_color(DetourUITheme.C_DANGER_RED if is_error else DetourUITheme.C_BONE))
	if _toast_wrap != null:
		_toast_wrap.visible = true
	_toast_pill.visible = true
	_toast_timer = 3.4 if is_error else 3.0


func _on_inventory_action_feedback(ok: bool, msg: String) -> void:
	if ok:
		_hide_inline_error()
		if msg != "":
			_show_toast(msg, false)
	else:
		_play_ui_audio("ui_error", -4.0)
		if active_sheet != ActiveSheet.NONE:
			_show_inline_error(msg)
		else:
			_show_toast(msg, true)


func _show_inline_error(msg: String) -> void:
	if _inline_error_panel == null or _inline_error_lbl == null or msg == "":
		return
	_inline_error_lbl.text = "BLOCKED · " + msg
	_inline_error_panel.visible = true


func _hide_inline_error() -> void:
	if _inline_error_panel != null:
		_inline_error_panel.visible = false


func _build_inline_error_and_confirm_modal() -> void:
	# 1. Non-ephemeral inline requirement/error banner inside active sheet corridor
	var err_wrap := CenterContainer.new()
	err_wrap.anchor_left = 0.16; err_wrap.anchor_right = 0.84
	err_wrap.anchor_top = 0.892; err_wrap.anchor_bottom = 0.970
	err_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheets_safe_frame.add_child(err_wrap)

	_inline_error_panel = PanelContainer.new()
	_inline_error_panel.visible = false
	_inline_error_panel.custom_minimum_size = Vector2(460, 0)
	_inline_error_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.06, 0.02, 0.02, 0.94), DetourUITheme.C_DANGER_RED, 16, 7))
	err_wrap.add_child(_inline_error_panel)

	var err_hb := HBoxContainer.new()
	err_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	err_hb.add_theme_constant_override("separation", 12)
	_inline_error_panel.add_child(err_hb)

	_inline_error_lbl = Label.new()
	_inline_error_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inline_error_lbl.custom_minimum_size = Vector2(420, 0)
	_inline_error_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(_inline_error_lbl, DetourUITheme.FONT_MONO_BOLD, 12, DetourUITheme.C_CAUTION_AMBER)
	err_hb.add_child(_inline_error_lbl)

	var err_x := Button.new()
	err_x.text = "OK"
	DetourUITheme.style_clean_button(err_x, DetourUITheme.C_DANGER_RED, 10)
	err_x.pressed.connect(func():
		_hide_inline_error()
	)
	err_hb.add_child(err_x)

	# 2. Modal Confirmation Dialog over entire overlay backdrop
	_confirm_backdrop = ColorRect.new()
	_confirm_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_backdrop.color = Color(0.008, 0.010, 0.014, 0.72)
	_confirm_backdrop.visible = false
	_confirm_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay_backdrop.add_child(_confirm_backdrop)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_backdrop.add_child(cc)

	_confirm_panel = PanelContainer.new()
	_confirm_panel.custom_minimum_size = Vector2(460, 0)
	_confirm_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.035, 0.042, 0.052, 0.96), DetourUITheme.C_CAUTION_AMBER, 24, 20))
	cc.add_child(_confirm_panel)

	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 12)
	_confirm_panel.add_child(cvb)

	_confirm_title_lbl = Label.new()
	_confirm_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_confirm_title_lbl, DetourUITheme.FONT_HEADER, 20, DetourUITheme.C_CAUTION_AMBER)
	cvb.add_child(_confirm_title_lbl)

	cvb.add_child(DetourUITheme.make_hairline(380.0, Color(0.94, 0.68, 0.22, 0.55)))

	_confirm_body_lbl = Label.new()
	_confirm_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_body_lbl.custom_minimum_size = Vector2(410, 0)
	DetourUITheme.style_label(_confirm_body_lbl, DetourUITheme.FONT_MONO, 13, DetourUITheme.C_BONE)
	cvb.add_child(_confirm_body_lbl)

	var btn_hb := HBoxContainer.new()
	btn_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_hb.add_theme_constant_override("separation", 16)
	cvb.add_child(btn_hb)

	_confirm_ok_btn = Button.new()
	_confirm_ok_btn.text = "CONFIRM"
	_confirm_ok_btn.custom_minimum_size = Vector2(150, 34)
	_confirm_ok_btn.focus_mode = Control.FOCUS_ALL
	_confirm_ok_btn.set_meta(&"_dt_sfx_hooked", true)
	DetourUITheme.style_clean_button(_confirm_ok_btn, DetourUITheme.C_CAUTION_AMBER, 12)
	_confirm_ok_btn.pressed.connect(func():
		var cb := _confirm_callback
		_close_confirm_dialog(false)
		_play_ui_audio("ui_confirm", -3.0)
		if cb.is_valid():
			cb.call()
	)
	btn_hb.add_child(_confirm_ok_btn)

	_confirm_cancel_btn = Button.new()
	_confirm_cancel_btn.text = "CANCEL"
	_confirm_cancel_btn.custom_minimum_size = Vector2(150, 34)
	_confirm_cancel_btn.focus_mode = Control.FOCUS_ALL
	_confirm_cancel_btn.set_meta(&"_dt_sfx_hooked", true)
	DetourUITheme.style_clean_button(_confirm_cancel_btn, DetourUITheme.C_SILVER, 12)
	_confirm_cancel_btn.pressed.connect(func():
		_close_confirm_dialog(true)
	)
	btn_hb.add_child(_confirm_cancel_btn)

	_confirm_ok_btn.focus_neighbor_right = _confirm_ok_btn.get_path_to(_confirm_cancel_btn)
	_confirm_cancel_btn.focus_neighbor_left = _confirm_cancel_btn.get_path_to(_confirm_ok_btn)
	_confirm_ok_btn.focus_entered.connect(func(): _play_ui_audio("ui_hover", -10.0))
	_confirm_cancel_btn.focus_entered.connect(func(): _play_ui_audio("ui_hover", -10.0))


func show_confirm_dialog(title: String, body_text: String, confirm_label: String, on_confirm: Callable) -> void:
	if _confirm_backdrop == null:
		if on_confirm.is_valid():
			on_confirm.call()
		return
	var vp := get_viewport()
	_confirm_restore_focus = vp.gui_get_focus_owner() if vp != null else null
	_confirm_title_lbl.text = title
	_confirm_body_lbl.text = body_text
	_confirm_ok_btn.text = confirm_label
	_confirm_callback = on_confirm
	_confirm_backdrop.visible = true
	_play_ui_audio("ui_open", -4.0)
	_confirm_cancel_btn.call_deferred("grab_focus")


func _close_confirm_dialog(play_cancel_sfx: bool) -> void:
	if _confirm_backdrop == null:
		return
	var was_open: bool = _confirm_backdrop.visible
	_confirm_backdrop.visible = false
	_confirm_callback = Callable()
	if was_open and play_cancel_sfx:
		_play_ui_audio("ui_close", -5.0)
	if was_open and _confirm_restore_focus != null and is_instance_valid(_confirm_restore_focus):
		_confirm_restore_focus.call_deferred("grab_focus")
	_confirm_restore_focus = null


func _update_responsive_layout() -> void:
	var vp := get_viewport()
	var vp_size: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1600.0, 900.0)
	if vp_size.x < 100.0 or vp_size.y < 100.0:
		vp_size = Vector2(1600.0, 900.0)
	var safe: Rect2 = DetourUITheme.compute_safe_sheet_rect(vp_size, 1620.0, 22.0, 12.0)
	if _sheets_safe_frame != null:
		_sheets_safe_frame.position = safe.position
		_sheets_safe_frame.size = safe.size
	if _hud_safe_frame != null:
		_hud_safe_frame.position = safe.position
		_hud_safe_frame.size = safe.size


func apply_ui_accessibility() -> void:
	var st := UISettingsState.get_state()
	var hc: bool = st.high_contrast
	if _overlay_backdrop != null:
		_overlay_backdrop.color = Color(0.01, 0.012, 0.016, 0.90) if hc else DetourUITheme.C_VIGNETTE
	if _interact_pill != null:
		_interact_pill.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.025, 0.03, 0.035, 0.82), Color(0.75, 0.78, 0.82, 0.45), 14, 6))
	if _toast_pill != null:
		_toast_pill.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.02, 0.025, 0.03, 0.88), Color(0.62, 0.65, 0.68, 0.45), 14, 6))
	if _hotbar_strip != null:
		_hotbar_strip.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.02, 0.025, 0.032, 0.84), DetourUITheme.C_BORDER_SUBTLE, 10, 6))
	if _subtitle_panel != null:
		_subtitle_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.015, 0.020, 0.026, st.subtitle_bg_opacity), Color(0.50, 0.54, 0.58, 0.45), 16, 8))
	if _gear_panel != null:
		_gear_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.05, 0.07, 0.09, 0.78), Color(0.45, 0.52, 0.58, 0.42), 10, 8))
	if _camp_panel != null:
		_camp_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.05, 0.07, 0.09, 0.78), Color(0.45, 0.52, 0.58, 0.42), 10, 8))
	if _desc_panel != null:
		_desc_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.04, 0.05, 0.065, 0.78), Color(0.45, 0.52, 0.58, 0.42), 12, 10))
	if _map_panel != null:
		_map_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.03, 0.035, 0.042, 0.92), DetourUITheme.C_BORDER_SUBTLE, 18, 14))
	if _files_panel != null:
		_files_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.03, 0.035, 0.042, 0.90), DetourUITheme.C_BORDER_SUBTLE, 20, 16))
	if _paper_sheet_panel != null:
		_paper_sheet_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.86, 0.83, 0.78, 0.98), Color(0.32, 0.29, 0.25, 0.88), 0, 0))
	if _radio_panel != null:
		_radio_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.035, 0.040, 0.048, 0.94), Color(0.55, 0.58, 0.62, 0.65), 24, 20))
	if _inline_error_panel != null:
		_inline_error_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.06, 0.02, 0.02, 0.94), DetourUITheme.C_DANGER_RED, 16, 7))
	if _confirm_panel != null:
		_confirm_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.035, 0.042, 0.052, 0.96), DetourUITheme.C_CAUTION_AMBER, 24, 20))

	DetourUITheme.refresh_subtree_accessibility(self)
	_sync_header_tabs()
	_rebuild_subtitle_rows()
	if active_sheet == ActiveSheet.BAG_INSPECT:
		_refresh_inventory_view()


func show_caption(speaker: String, text: String, category: String = "voice", duration: float = 3.2) -> void:
	var st := UISettingsState.get_state()
	if not st.subtitles_enabled or text.strip_edges() == "":
		return
	if category == "sfx" and not st.audio_cue_captions:
		return
	for i in range(_subtitle_entries.size()):
		if String(_subtitle_entries[i]["speaker"]) == speaker and String(_subtitle_entries[i]["text"]) == text:
			_subtitle_entries[i]["ttl"] = duration
			_subtitle_entries[i]["max_ttl"] = duration
			_rebuild_subtitle_rows()
			return
	_subtitle_entries.append({
		"speaker": speaker,
		"text": text,
		"category": category,
		"ttl": duration,
		"max_ttl": duration,
	})
	while _subtitle_entries.size() > 3:
		_subtitle_entries.pop_front()
	_rebuild_subtitle_rows()


func _tick_captions(delta: float) -> void:
	if _subtitle_entries.is_empty():
		return
	var changed: bool = false
	for i in range(_subtitle_entries.size() - 1, -1, -1):
		var rem: float = float(_subtitle_entries[i]["ttl"]) - delta
		if rem <= 0.0:
			_subtitle_entries.remove_at(i)
			changed = true
		else:
			_subtitle_entries[i]["ttl"] = rem
	if changed:
		_rebuild_subtitle_rows()
	elif _subtitle_panel != null and not _subtitle_entries.is_empty():
		var top_rem: float = float(_subtitle_entries[_subtitle_entries.size() - 1]["ttl"])
		_subtitle_panel.modulate.a = clampf(top_rem / 0.45, 0.0, 1.0) if top_rem < 0.45 else 1.0


func _rebuild_subtitle_rows() -> void:
	if _subtitle_wrap == null or _subtitle_vbox == null:
		return
	var st := UISettingsState.get_state()
	if not st.subtitles_enabled or _subtitle_entries.is_empty():
		_subtitle_wrap.visible = false
		return
	for ch in _subtitle_vbox.get_children():
		ch.queue_free()
	for ent in _subtitle_entries:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cat: String = String(ent.get("category", "voice"))
		var spk: String = String(ent.get("speaker", "")).strip_edges()
		if spk != "":
			var spk_lbl := Label.new()
			spk_lbl.text = "[%s]" % spk
			var spk_col: Color = DetourUITheme.C_CAUTION_AMBER if cat == "sfx" else DetourUITheme.C_FINE_GREEN
			DetourUITheme.style_label(spk_lbl, DetourUITheme.FONT_TECH, 11, spk_col)
			row.add_child(spk_lbl)
		var txt_lbl := Label.new()
		txt_lbl.text = String(ent.get("text", ""))
		DetourUITheme.style_label(txt_lbl, DetourUITheme.FONT_MONO, 13, DetourUITheme.C_BONE)
		row.add_child(txt_lbl)
		_subtitle_vbox.add_child(row)
	_subtitle_panel.modulate.a = 1.0
	_subtitle_wrap.visible = true


func _on_input_bindings_changed() -> void:
	DetourUITheme.refresh_action_badges(self)
	var inp_svc := InputRebindService.get_service()
	if _radio_jump_btn != null:
		_radio_jump_btn.text = "[%s] OPEN HANDHELD RADIO TUNER" % inp_svc.get_action_key_label("toggle_radio")
	_refresh_hotbar_strip()
	if _inventory != null:
		_refresh_inventory_view()


func _link_lr(a: Control, b: Control) -> void:
	if a == null or b == null:
		return
	a.focus_neighbor_right = a.get_path_to(b)
	b.focus_neighbor_left = b.get_path_to(a)


func _link_tb(a: Control, b: Control) -> void:
	if a == null or b == null:
		return
	a.focus_neighbor_bottom = a.get_path_to(b)
	b.focus_neighbor_top = b.get_path_to(a)


func _wire_focus_row(row: Array[Button], wrap_x: bool = false) -> void:
	for i in range(row.size()):
		row[i].focus_mode = Control.FOCUS_ALL
		if i > 0:
			_link_lr(row[i - 1], row[i])
	if wrap_x and row.size() > 1:
		_link_lr(row[row.size() - 1], row[0])


func _wire_sheet_focus_graphs() -> void:
	# 0. Header Tabs
	_wire_focus_row([_tab_map_btn, _tab_inv_btn, _tab_files_btn], true)

	# 1. Inventory 4x4 Grid Matrix
	var cell_mat: Array = [[null, null, null, null], [null, null, null, null], [null, null, null, null], [null, null, null, null]]
	for slot in _grid_slots:
		var b: Button = slot["btn"] as Button
		b.focus_mode = Control.FOCUS_ALL
		var c: int = int(slot.get("col", 0))
		var r: int = int(slot.get("row", 0))
		var sp: int = int(slot.get("span", 1))
		for ci in range(sp):
			if r >= 0 and r < 4 and c + ci >= 0 and c + ci < 4:
				cell_mat[r][c + ci] = b

	# Inspector action bar & medical bar
	var act_row: Array[Button] = []
	if _eq_btn != null:
		act_row.append(_eq_btn)
	for sb in _hotbar_assign_btns:
		act_row.append(sb)
	if _drop_btn != null:
		act_row.append(_drop_btn)
	_wire_focus_row(act_row, false)

	var med_keys := ["bandage", "splint", "antibiotics", "electrolytes", "hand_warmer"]
	var med_arr: Array[Button] = []
	for mk in med_keys:
		if _med_btns.has(mk):
			med_arr.append(_med_btns[mk] as Button)
	_wire_focus_row(med_arr, false)

	for i in range(mini(act_row.size(), med_arr.size())):
		_link_tb(act_row[i], med_arr[i])
	if act_row.size() > med_arr.size() and not med_arr.is_empty():
		act_row[act_row.size() - 1].focus_neighbor_bottom = act_row[act_row.size() - 1].get_path_to(med_arr[med_arr.size() - 1])

	# Gear left column
	var gear_arr: Array[Button] = []
	for sn in ItemRegistry.GEAR_SLOTS_ORDER:
		if _gear_slot_btns.has(sn):
			var gb := _gear_slot_btns[sn] as Button
			gb.focus_mode = Control.FOCUS_ALL
			gear_arr.append(gb)
	if _gear_repair_btn != null:
		_gear_repair_btn.focus_mode = Control.FOCUS_ALL
		gear_arr.append(_gear_repair_btn)
	for gi in range(1, gear_arr.size()):
		_link_tb(gear_arr[gi - 1], gear_arr[gi])

	# D-Pad cross & Campcraft 5x2 right column
	var q_up: Button = _quick_nodes.get("up", {}).get("btn", null) as Button
	var q_left: Button = _quick_nodes.get("left", {}).get("btn", null) as Button
	var q_right: Button = _quick_nodes.get("right", {}).get("btn", null) as Button
	var q_down: Button = _quick_nodes.get("down", {}).get("btn", null) as Button
	for qb in [q_up, q_left, q_right, q_down]:
		if qb != null:
			qb.focus_mode = Control.FOCUS_ALL
	_link_lr(q_left, q_right)
	_link_tb(q_up, q_left)
	_link_tb(q_left, q_down)
	if q_up != null and q_right != null:
		q_right.focus_neighbor_top = q_right.get_path_to(q_up)
	if q_down != null and q_right != null:
		q_right.focus_neighbor_bottom = q_right.get_path_to(q_down)

	var camp_order := ["mre", "stew", "mix", "alpine", "raw", "tabs", "filter", "stove", "bivvy2", "bivvy6"]
	var camp_arr: Array[Button] = []
	for ck in camp_order:
		if _camp_btns.has(ck):
			var cb := _camp_btns[ck] as Button
			cb.focus_mode = Control.FOCUS_ALL
			camp_arr.append(cb)
	for ci in range(0, camp_arr.size(), 2):
		if ci + 1 < camp_arr.size():
			_link_lr(camp_arr[ci], camp_arr[ci + 1])
		if ci >= 2:
			_link_tb(camp_arr[ci - 2], camp_arr[ci])
		if ci + 1 < camp_arr.size() and ci >= 1:
			_link_tb(camp_arr[ci - 1], camp_arr[ci + 1])
	if q_down != null and camp_arr.size() >= 2:
		q_down.focus_neighbor_bottom = q_down.get_path_to(camp_arr[0])
		camp_arr[0].focus_neighbor_top = camp_arr[0].get_path_to(q_down)
		camp_arr[1].focus_neighbor_top = camp_arr[1].get_path_to(q_down)

	# Wire Grid cells to neighbors, Gear left, D-Pad right, Actions bottom, Header top
	for slot in _grid_slots:
		var b: Button = slot["btn"] as Button
		var c: int = int(slot.get("col", 0))
		var r: int = int(slot.get("row", 0))
		var sp: int = int(slot.get("span", 1))
		# Right neighbor
		if c + sp < 4 and cell_mat[r][c + sp] != null:
			b.focus_neighbor_right = b.get_path_to(cell_mat[r][c + sp])
		elif q_left != null:
			b.focus_neighbor_right = b.get_path_to(q_left)
		# Left neighbor
		if c > 0 and cell_mat[r][c - 1] != null:
			b.focus_neighbor_left = b.get_path_to(cell_mat[r][c - 1])
		elif not gear_arr.is_empty():
			var gi: int = mini(r, gear_arr.size() - 1)
			b.focus_neighbor_left = b.get_path_to(gear_arr[gi])
		# Down neighbor
		if r < 3 and cell_mat[r + 1][c] != null:
			b.focus_neighbor_bottom = b.get_path_to(cell_mat[r + 1][c])
		elif not act_row.is_empty():
			var ai: int = mini(c, act_row.size() - 1)
			b.focus_neighbor_bottom = b.get_path_to(act_row[ai])
		# Up neighbor
		if r > 0 and cell_mat[r - 1][c] != null:
			b.focus_neighbor_top = b.get_path_to(cell_mat[r - 1][c])
		elif _tab_inv_btn != null:
			b.focus_neighbor_top = b.get_path_to(_tab_inv_btn)

	for ai in range(act_row.size()):
		var bot_col: int = mini(ai, 3)
		if cell_mat[3][bot_col] != null:
			act_row[ai].focus_neighbor_top = act_row[ai].get_path_to(cell_mat[3][bot_col])
	for gi in range(gear_arr.size()):
		var gr: int = mini(gi, 3)
		if cell_mat[gr][0] != null:
			gear_arr[gi].focus_neighbor_right = gear_arr[gi].get_path_to(cell_mat[gr][0])
	if q_left != null and cell_mat[0][3] != null:
		q_left.focus_neighbor_left = q_left.get_path_to(cell_mat[0][3])
	if q_down != null and cell_mat[2][3] != null:
		q_down.focus_neighbor_left = q_down.get_path_to(cell_mat[2][3])
	for ci in range(0, camp_arr.size(), 2):
		if _drop_btn != null:
			camp_arr[ci].focus_neighbor_left = camp_arr[ci].get_path_to(_drop_btn)
	if _drop_btn != null and not camp_arr.is_empty():
		_drop_btn.focus_neighbor_right = _drop_btn.get_path_to(camp_arr[0])
	if _eq_btn != null and _gear_repair_btn != null:
		_eq_btn.focus_neighbor_left = _eq_btn.get_path_to(_gear_repair_btn)
		_gear_repair_btn.focus_neighbor_right = _gear_repair_btn.get_path_to(_eq_btn)
	if not med_arr.is_empty() and _gear_repair_btn != null:
		med_arr[0].focus_neighbor_left = med_arr[0].get_path_to(_gear_repair_btn)

	# 2. USGS Map Sidebar Focus Graph
	_wire_focus_row(_map_zoom_btns, false)
	_wire_focus_row(_map_tool_btns, false)
	_wire_focus_row(_map_stamp_btns, false)
	_wire_focus_row(_map_pencil_btns, false)
	var map_rows: Array = [_map_zoom_btns, _map_tool_btns, _map_stamp_btns, _map_pencil_btns]
	for mr_i in range(1, map_rows.size()):
		var prev_r: Array = map_rows[mr_i - 1]
		var cur_r: Array = map_rows[mr_i]
		for k in range(cur_r.size()):
			var pb := prev_r[mini(k, prev_r.size() - 1)] as Button
			var cb := cur_r[k] as Button
			cb.focus_neighbor_top = cb.get_path_to(pb)
		for k in range(prev_r.size()):
			var pb := prev_r[k] as Button
			var cb := cur_r[mini(k, cur_r.size() - 1)] as Button
			pb.focus_neighbor_bottom = pb.get_path_to(cb)
	if _map_pos_btn != null:
		_map_pos_btn.focus_mode = Control.FOCUS_ALL
		if not _map_pencil_btns.is_empty():
			_link_tb(_map_pencil_btns[0], _map_pos_btn)
		if _map_undo_btn != null and _map_clr_btn != null:
			_wire_focus_row([_map_undo_btn, _map_clr_btn], false)
			_link_tb(_map_pos_btn, _map_undo_btn)
			_map_clr_btn.focus_neighbor_top = _map_clr_btn.get_path_to(_map_pos_btn)

	# 3. Radio Tuner Focus Graph
	_wire_focus_row(_radio_tune_btns, false)
	if _radio_toggle_btn != null:
		_radio_toggle_btn.focus_mode = Control.FOCUS_ALL
		for tb in _radio_tune_btns:
			tb.focus_neighbor_bottom = tb.get_path_to(_radio_toggle_btn)
		if not _radio_tune_btns.is_empty():
			_radio_toggle_btn.focus_neighbor_top = _radio_toggle_btn.get_path_to(_radio_tune_btns[0])

	_hook_ui_buttons_in_subtree(self)


func _hook_ui_buttons_in_subtree(root_n: Node) -> void:
	var stack: Array[Node] = [root_n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Button:
			var b := cur as Button
			if not b.has_meta(&"_dt_sfx_hooked"):
				b.set_meta(&"_dt_sfx_hooked", true)
				b.mouse_entered.connect(func(): _play_ui_audio("ui_hover", -12.0))
				b.focus_entered.connect(func(): _play_ui_audio("ui_hover", -11.0))
				b.pressed.connect(func(): _play_ui_audio("ui_click", -7.0))
		for ch in cur.get_children():
			stack.append(ch)
