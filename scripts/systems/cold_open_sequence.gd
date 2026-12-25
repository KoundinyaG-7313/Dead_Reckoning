class_name ColdOpenSequence
extends CanvasLayer

signal cold_open_finished(escape_seconds: float, final_health: float)

enum Stage {
	IMPACT_SEATBELT,
	GRAB_BAGS,
	CROUCH_ACROSS,
	KICK_DOOR,
	RADIO_NARRATION,
	GOOD_LUCK_FADE,
	CUTOFF_DONE,
}

# Single non-repeating Dispatch Radio Narration after stepping onto highway in the rain.
# Note the subtle single handset click (*click*) and Monday's stale phrasing ("Highway 9 just dropped")
# - reads as storm-night urgency on playthrough #1, flips cold once District 4 files are read.
const DISPATCH_BEATS: Array[Dictionary] = [
	{
		"dur": 7.0,
		"line": "DISPATCH [148.42 MHz]: \"*click* — Forestry Unit-4, do you copy? Highway 9 just dropped past the North Switchback... whole Detour Shortcut grid went dark.\""
	},
	{
		"dur": 7.2,
		"line": "DISPATCH: \"Grab your halogen torch [F] and check your pack [Tab]. Drop that heavy duffel [H] whenever you need two hands for your paper quad map [M].\""
	},
	{
		"dur": 6.8,
		"line": "DISPATCH: \"Follow the highway north or bushwhack to a Safe House stove before hypothermia sets in. Power three valley relays to call chopper extraction... Good luck.\""
	},
]

var stage: int = Stage.IMPACT_SEATBELT
var escape_timer_sec: float = 0.0
var is_active: bool = true

var _player: ThirdPersonPlayer
var _inventory: SurvivalInventory
var _delta_store: ChunkDeltaStore
var _audio: WorldAudioController
var _van_cab_pos: Vector3 = Vector3.ZERO
var _exit_world_pos: Vector3 = Vector3.ZERO

var _van_node: Node3D
var _door_hinge: Node3D
var _cam_tween: Tween
var _door_animating: bool = false
var _smoke_cough_timer: float = 5.5

var _radio_beat_idx: int = 0
var _radio_beat_timer: float = 0.0
var _luck_timer: float = 0.0

var _vignette: ColorRect
var _cab_strip: PanelContainer
var _cab_header_lbl: Label
var _cab_key_badge: Control
var _cab_prompt_lbl: Label
var _cab_timer_lbl: Label
var _smoke_bar: ProgressBar

var _radio_subtitle_box: PanelContainer
var _radio_speaker_lbl: Label
var _radio_text_lbl: Label


func setup(p_player: ThirdPersonPlayer, p_inv: SurvivalInventory, p_store: ChunkDeltaStore, crash_local_origin: Vector3, exit_local_pos: Vector3, skip_immediate: bool = false, p_audio: WorldAudioController = null) -> void:
	_player = p_player
	_inventory = p_inv
	_delta_store = p_store
	_audio = p_audio
	_van_cab_pos = crash_local_origin + Vector3(0.0, 0.35, 0.0)
	_exit_world_pos = exit_local_pos
	layer = 12

	_build_ui()

	if skip_immediate or (_delta_store != null and _delta_store.cold_open_completed):
		force_complete_immediately()
		return

	_locate_live_van_nodes()

	if _audio != null:
		_audio.force_sheltered = true
		var dash_pos := _get_van_marker_pos("DriverEyeMarker", crash_local_origin + Vector3(-0.35, 1.48, 0.35)) + Vector3(0.0, -0.25, -0.65)
		_audio.play_world_sfx_3d("van_warning", dash_pos, -6.0)
		_audio.play_voice_tag("gasp", -5.0, 0.96)

	if _player != null:
		_player.controls_locked = true
		_player.visible = false
		_player.global_position = _van_cab_pos
		if _player.spring_arm != null:
			_player.spring_arm.position = Vector3.ZERO
			_player.spring_arm.spring_length = 0.0
		_snap_camera_to_van_marker("DriverEyeMarker", crash_local_origin + Vector3(-0.35, 1.48, 0.35), crash_local_origin + Vector3(-0.9, 1.35, -3.5))
	_refresh_stage_text()


func force_complete_immediately() -> void:
	is_active = false
	stage = Stage.CUTOFF_DONE
	if _audio != null:
		_audio.force_sheltered = false
	if _player != null:
		_player.visible = true
		_player._apply_camera_mode()
		_player.controls_locked = false
		_player.global_position = _get_van_exit_pos()
		if _player.camera_pivot != null:
			_player.camera_pivot.global_position = _player.global_position + Vector3(0.0, 1.32, 0.0)
			_player.camera_pivot.rotation = Vector3(_player._pitch, _player._yaw, 0.0)
	if _delta_store != null and not _delta_store.cold_open_completed:
		_delta_store.cold_open_completed = true
		_delta_store.cold_open_escape_sec = 6.0
	if _inventory != null:
		_inventory.apply_cold_open_escape_time(6.0)
	visible = false
	queue_free()


func _process(delta: float) -> void:
	if not is_active:
		return
	if stage < Stage.RADIO_NARRATION:
		escape_timer_sec += delta
		_smoke_cough_timer -= delta
		if _smoke_cough_timer <= 0.0:
			_smoke_cough_timer = randf_range(6.0, 10.5)
			if _audio != null:
				_audio.play_voice_tag("cough", -6.0, randf_range(0.95, 1.04))
		if _vignette != null:
			var pulse: float = 0.24 + 0.08 * sin(escape_timer_sec * 4.4)
			_vignette.color = Color(0.04, 0.015, 0.01, pulse)
		if _cab_timer_lbl != null:
			_cab_timer_lbl.text = "SMOKE EXPOSURE · %.1fs" % escape_timer_sec
		if _smoke_bar != null:
			_smoke_bar.value = clampf((escape_timer_sec / 26.0) * 100.0, 4.0, 100.0)
	elif stage == Stage.RADIO_NARRATION:
		var ui_open: bool = false
		var pnode := get_parent()
		if pnode != null and pnode is CascadeWorldBuilder:
			var dui := (pnode as CascadeWorldBuilder).diegetic_ui
			if dui != null and dui.active_sheet != DiegeticUIOverlays.ActiveSheet.NONE:
				ui_open = true
			var pm := (pnode as CascadeWorldBuilder).pause_menu
			if pm != null and pm.is_open:
				ui_open = true
		if _radio_subtitle_box != null:
			_radio_subtitle_box.visible = (not ui_open) and UISettingsState.get_state().subtitles_enabled
		_radio_beat_timer -= delta
		if _radio_beat_timer <= 0.0:
			_radio_beat_idx += 1
			if _radio_beat_idx >= DISPATCH_BEATS.size():
				_begin_good_luck_cutoff()
			else:
				_apply_radio_beat()
	elif stage == Stage.GOOD_LUCK_FADE:
		_luck_timer -= delta
		if _radio_subtitle_box != null:
			_radio_subtitle_box.modulate.a = clampf(_luck_timer / 1.4, 0.0, 1.0)
		if _luck_timer <= 0.0:
			_permanently_cutoff_hud()


func _unhandled_input(event: InputEvent) -> void:
	if not is_active or _door_animating:
		return
	if event.is_echo() or not event.is_pressed():
		return

	match stage:
		Stage.IMPACT_SEATBELT:
			if event.is_action_pressed("toggle_flashlight") or event.is_action_pressed("interact") or (event is InputEventKey and (event as InputEventKey).keycode == KEY_F):
				if _audio != null:
					_audio.play_gear_sfx("van_seatbelt", 1.0, 1.0)
				stage = Stage.GRAB_BAGS
				_animate_camera_to_van_marker("GrabBagMarker", 0.42, Vector3(0.0, -0.45, 0.0))
				_refresh_stage_text()
				get_viewport().set_input_as_handled()
		Stage.GRAB_BAGS:
			if event.is_action_pressed("interact") or (event is InputEventKey and (event as InputEventKey).keycode == KEY_E):
				if _audio != null:
					_audio.play_gear_sfx("van_body_move", 0.5, 0.96)
					_audio.play_gear_sfx("pickup", -2.0, 0.94)
				stage = Stage.CROUCH_ACROSS
				_animate_camera_to_van_marker("CrouchDoorMarker", 0.48, Vector3(0.0, 0.0, 0.0))
				_refresh_stage_text()
				get_viewport().set_input_as_handled()
		Stage.CROUCH_ACROSS:
			if event.is_action_pressed("crouch_toggle") or (event is InputEventKey and (event as InputEventKey).keycode == KEY_C):
				if _audio != null:
					_audio.play_gear_sfx("van_body_move", 1.0, 1.04)
					_audio.play_voice_tag("breath_exertion", -6.0, 1.0)
				stage = Stage.KICK_DOOR
				_animate_camera_to_van_marker("DoorKickMarker", 0.35, Vector3(0.0, 0.0, 0.0))
				_refresh_stage_text()
				get_viewport().set_input_as_handled()
		Stage.KICK_DOOR:
			if event.is_action_pressed("jump") or event.is_action_pressed("interact"):
				_play_door_kick_and_exit()
				get_viewport().set_input_as_handled()


func _locate_live_van_nodes() -> void:
	var tree_root := get_tree().get_root()
	if tree_root == null:
		return
	_van_node = tree_root.find_child("WreckedCargoVan", true, false) as Node3D
	if _van_node != null:
		_door_hinge = _van_node.get_node_or_null("PassengerDoorHinge") as Node3D


func _get_van_marker_pos(marker_name: String, fallback_pos: Vector3) -> Vector3:
	if _van_node != null and is_instance_valid(_van_node):
		var mk := _van_node.get_node_or_null(marker_name) as Node3D
		if mk != null:
			return mk.global_position
	return fallback_pos


func _get_van_exit_pos() -> Vector3:
	if _van_node != null and is_instance_valid(_van_node):
		var em := _van_node.get_node_or_null("ExitShoulderMarker") as Node3D
		if em != null:
			return em.global_position
	return _exit_world_pos


func _snap_camera_to_van_marker(marker_name: String, fallback_pos: Vector3, fallback_look: Vector3) -> void:
	if _player == null or _player.camera_pivot == null:
		return
	_locate_live_van_nodes()
	if _van_node != null and is_instance_valid(_van_node):
		var mk := _van_node.get_node_or_null(marker_name) as Node3D
		if mk != null:
			_player.camera_pivot.global_transform = mk.global_transform
			return
	_player.camera_pivot.global_position = fallback_pos
	_player.camera_pivot.look_at(fallback_look, Vector3.UP)


func _animate_camera_to_van_marker(marker_name: String, dur: float, offset_euler: Vector3) -> void:
	if _player == null or _player.camera_pivot == null:
		return
	_locate_live_van_nodes()
	if _van_node == null or not is_instance_valid(_van_node):
		return
	var mk := _van_node.get_node_or_null(marker_name) as Node3D
	if mk == null:
		return
	if _cam_tween != null and is_instance_valid(_cam_tween):
		_cam_tween.kill()
	_cam_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cam_tween.tween_property(_player.camera_pivot, "global_position", mk.global_position, dur)
	var target_q: Quaternion = mk.global_transform.basis.get_rotation_quaternion() * Quaternion.from_euler(offset_euler)
	_cam_tween.tween_property(_player.camera_pivot, "quaternion", target_q, dur)


func _play_door_kick_and_exit() -> void:
	# Play heavy metal kick + door swing + vocal effort + let storm audio rush in!
	if _audio != null:
		_audio.force_sheltered = false
		var door_pos := _door_hinge.global_position if (_door_hinge != null and is_instance_valid(_door_hinge)) else _get_van_exit_pos()
		_audio.play_world_sfx_3d("van_door_kick", door_pos, 4.0)
		_audio.play_world_sfx_3d("van_door_open", door_pos, 3.0)
		_audio.play_world_sfx_3d("breaker_throw", door_pos, 0.5)
		_audio.play_voice_tag("jump_effort", -2.5, 0.95)

	if DisplayServer.get_name().contains("headless") or _van_node == null or not is_instance_valid(_van_node):
		_step_out_into_rain()
		return

	_door_animating = true
	if _cab_strip != null:
		_cab_strip.visible = false
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _door_hinge != null and is_instance_valid(_door_hinge):
		tw.tween_property(_door_hinge, "rotation:y", 1.18, 0.42)
	var exit_pos: Vector3 = _get_van_exit_pos()
	if _player != null and _player.camera_pivot != null:
		tw.tween_property(_player.camera_pivot, "global_position", exit_pos + Vector3(0.0, 1.42, 0.0), 0.72)
	tw.chain().tween_callback(func():
		_door_animating = false
		_step_out_into_rain()
	)


func _step_out_into_rain() -> void:
	stage = Stage.RADIO_NARRATION
	if _audio != null:
		_audio.force_sheltered = false
	var out_pos: Vector3 = _get_van_exit_pos()
	if _door_hinge != null and is_instance_valid(_door_hinge):
		_door_hinge.rotation.y = 1.18
	if _player != null:
		_player.visible = true
		_player._apply_camera_mode()
		_player.controls_locked = false
		_player.global_position = out_pos
		if _player.camera_pivot != null:
			_player.camera_pivot.global_position = out_pos + Vector3(0.0, 1.32, 0.0)
			_player.camera_pivot.rotation = Vector3(_player._pitch, _player._yaw, 0.0)
		if not DisplayServer.get_name().contains("headless") and not OS.has_environment("NO_MOUSE_CAPTURE"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if _inventory != null:
		_inventory.apply_cold_open_escape_time(escape_timer_sec)
	if _delta_store != null:
		_delta_store.cold_open_completed = true
		_delta_store.cold_open_escape_sec = escape_timer_sec

	if _cab_strip != null:
		_cab_strip.visible = false
	if _vignette != null:
		_vignette.visible = false
	var pw := get_parent()
	if pw is CascadeWorldBuilder:
		SaveSlotManager.save_to_slot("autosave", pw as CascadeWorldBuilder)
	_radio_beat_idx = 0
	_apply_radio_beat()


func _format_dispatch_line(raw: String) -> String:
	var inp := InputRebindService.get_service()
	return (raw
		.replace("[F]", "[%s]" % inp.get_action_key_label("toggle_flashlight"))
		.replace("[Tab]", "[%s]" % inp.get_action_key_label("toggle_inventory"))
		.replace("[H]", "[%s]" % inp.get_action_key_label("toggle_duffel"))
		.replace("[M]", "[%s]" % inp.get_action_key_label("toggle_map")))


func _apply_radio_beat() -> void:
	if _radio_subtitle_box == null or _radio_beat_idx >= DISPATCH_BEATS.size():
		return
	if _audio != null:
		var r_pos := _get_van_marker_pos("GrabBagMarker", _get_van_exit_pos())
		_audio.play_world_sfx_3d("radio_squelch", r_pos, -6.0)
	var beat: Dictionary = DISPATCH_BEATS[_radio_beat_idx]
	_radio_beat_timer = float(beat["dur"])
	_radio_speaker_lbl.text = "RADIO CARRIER · 148.42 MHz"
	_radio_text_lbl.text = _format_dispatch_line(String(beat["line"]))
	_radio_subtitle_box.visible = UISettingsState.get_state().subtitles_enabled
	_radio_subtitle_box.modulate.a = 1.0


func _begin_good_luck_cutoff() -> void:
	stage = Stage.GOOD_LUCK_FADE
	_luck_timer = 1.65


func _permanently_cutoff_hud() -> void:
	stage = Stage.CUTOFF_DONE
	is_active = false
	cold_open_finished.emit(escape_timer_sec, _inventory.health if _inventory != null else 100.0)
	visible = false
	queue_free()


func _refresh_stage_text() -> void:
	if _cab_strip == null:
		return
	_cab_strip.visible = (stage < Stage.RADIO_NARRATION)
	match stage:
		Stage.IMPACT_SEATBELT:
			_cab_header_lbl.text = "CARGO VAN CAB · HIGHWAY 9 DETOUR DROPOFF"
			_cab_key_badge.set_meta(&"_dt_act_badge", "toggle_flashlight")
			_cab_prompt_lbl.text = "UNBUCKLE JAMMED SEATBELT"
		Stage.GRAB_BAGS:
			_cab_header_lbl.text = "LIVE WIRE ARCING ON WET ASPHALT AHEAD"
			_cab_key_badge.set_meta(&"_dt_act_badge", "interact")
			_cab_prompt_lbl.text = "GRAB RUCKSACK & DUFFEL FROM SEAT"
		Stage.CROUCH_ACROSS:
			_cab_header_lbl.text = "DRIVER COLUMN PINNED · SLIDE ACROSS FLOOR"
			_cab_key_badge.set_meta(&"_dt_act_badge", "crouch_toggle")
			_cab_prompt_lbl.text = "DUCK PAST CENTER CONSOLE"
		Stage.KICK_DOOR:
			_cab_header_lbl.text = "PASSENGER LATCH BENT BY GUARDRAIL"
			_cab_key_badge.set_meta(&"_dt_act_badge", "jump")
			_cab_prompt_lbl.text = "KICK OPEN PASSENGER DOOR"
	DetourUITheme.update_action_badge(_cab_key_badge)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.color = Color(0.03, 0.01, 0.01, 0.28)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_vignette)

	var cab_wrap := CenterContainer.new()
	cab_wrap.anchor_left = 0.08; cab_wrap.anchor_right = 0.92
	cab_wrap.anchor_top = 0.72; cab_wrap.anchor_bottom = 0.92
	cab_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cab_wrap)

	_cab_strip = PanelContainer.new()
	_cab_strip.custom_minimum_size = Vector2(460, 0)
	_cab_strip.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.025, 0.030, 0.035, 0.86), DetourUITheme.C_BORDER_SUBTLE, 20, 12))
	cab_wrap.add_child(_cab_strip)

	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 6)
	_cab_strip.add_child(cvb)

	_cab_header_lbl = Label.new()
	_cab_header_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(_cab_header_lbl, DetourUITheme.FONT_MONO, 11, DetourUITheme.C_SILVER)
	cvb.add_child(_cab_header_lbl)

	var action_hb := HBoxContainer.new()
	action_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	action_hb.add_theme_constant_override("separation", 10)
	cvb.add_child(action_hb)
	_cab_key_badge = DetourUITheme.make_action_badge("toggle_flashlight", 30.0)
	action_hb.add_child(_cab_key_badge)
	_cab_prompt_lbl = Label.new()
	DetourUITheme.style_label(_cab_prompt_lbl, DetourUITheme.FONT_HEADER, 18, DetourUITheme.C_BONE)
	action_hb.add_child(_cab_prompt_lbl)

	var timer_hb := HBoxContainer.new()
	timer_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	timer_hb.add_theme_constant_override("separation", 10)
	cvb.add_child(timer_hb)
	_cab_timer_lbl = Label.new()
	DetourUITheme.style_label(_cab_timer_lbl, DetourUITheme.FONT_TECH, 11, Color(0.84, 0.34, 0.28))
	timer_hb.add_child(_cab_timer_lbl)
	_smoke_bar = ProgressBar.new()
	_smoke_bar.custom_minimum_size = Vector2(180, 6)
	_smoke_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new(); bar_bg.bg_color = Color(0.10, 0.11, 0.12)
	var bar_fg := StyleBoxFlat.new(); bar_fg.bg_color = Color(0.84, 0.28, 0.22)
	_smoke_bar.add_theme_stylebox_override("background", bar_bg)
	_smoke_bar.add_theme_stylebox_override("fill", bar_fg)
	timer_hb.add_child(_smoke_bar)

	var sub_wrap := CenterContainer.new()
	sub_wrap.anchor_left = 0.14; sub_wrap.anchor_right = 0.86
	sub_wrap.anchor_top = 0.72; sub_wrap.anchor_bottom = 0.84
	sub_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sub_wrap)

	_radio_subtitle_box = PanelContainer.new()
	_radio_subtitle_box.custom_minimum_size = Vector2(520, 0)
	_radio_subtitle_box.visible = false
	_radio_subtitle_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio_subtitle_box.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.015, 0.020, 0.024, UISettingsState.get_state().subtitle_bg_opacity), Color(0.45, 0.48, 0.52, 0.35), 18, 10))
	sub_wrap.add_child(_radio_subtitle_box)

	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 4)
	_radio_subtitle_box.add_child(rvb)

	_radio_speaker_lbl = Label.new()
	_radio_speaker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(_radio_speaker_lbl, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_FINE_GREEN)
	rvb.add_child(_radio_speaker_lbl)

	_radio_text_lbl = Label.new()
	_radio_text_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_radio_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radio_text_lbl.custom_minimum_size = Vector2(560, 0)
	DetourUITheme.style_label(_radio_text_lbl, DetourUITheme.FONT_MONO, 14, DetourUITheme.C_BONE)
	rvb.add_child(_radio_text_lbl)

	var st := UISettingsState.get_state()
	if not st.settings_changed.is_connected(_apply_ui_accessibility):
		st.settings_changed.connect(_apply_ui_accessibility)
	var inp := InputRebindService.get_service()
	if not inp.bindings_changed.is_connected(_refresh_stage_text):
		inp.bindings_changed.connect(_refresh_stage_text)
	if not tree_exiting.is_connected(_on_cold_open_exiting):
		tree_exiting.connect(_on_cold_open_exiting)


func _on_cold_open_exiting() -> void:
	var st := UISettingsState.get_state()
	if st.settings_changed.is_connected(_apply_ui_accessibility):
		st.settings_changed.disconnect(_apply_ui_accessibility)
	var inp := InputRebindService.get_service()
	if inp.bindings_changed.is_connected(_refresh_stage_text):
		inp.bindings_changed.disconnect(_refresh_stage_text)


func _apply_ui_accessibility() -> void:
	var st := UISettingsState.get_state()
	if _cab_strip != null:
		_cab_strip.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.025, 0.030, 0.035, 0.86), DetourUITheme.C_BORDER_SUBTLE, 20, 12))
	if _radio_subtitle_box != null:
		_radio_subtitle_box.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.015, 0.020, 0.024, st.subtitle_bg_opacity), Color(0.45, 0.48, 0.52, 0.35), 18, 10))
		if stage == Stage.RADIO_NARRATION:
			_radio_subtitle_box.visible = st.subtitles_enabled
	DetourUITheme.refresh_subtree_accessibility(self)