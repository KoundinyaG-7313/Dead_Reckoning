class_name ColdOpenSequence
extends CanvasLayer

signal cold_open_finished(escape_seconds: float, final_health: float)

enum Stage {
	SHOT_WRECKAGE,
	SHOT_FALLEN_SQUAD,
	SHOT_SURVIVOR_RISE,
	SHOT_HIGHWAY_HANDOFF,
	CUTOFF_DONE,
}

# Autonomous, cinematic ~21s convoy-crash opening sequence for Squad Hammer-1.
# Press [Space] or [Esc] at any time to skip cleanly straight into gameplay.
const SHOTS: Array[Dictionary] = [
	{
		"stage": Stage.SHOT_WRECKAGE,
		"dur": 5.2,
		"from_off": Vector3(-2.6, 2.05, 9.4),
		"to_off": Vector3(1.2, 1.80, 6.8),
		"look_from": Vector3(2.2, 1.32, -0.6),
		"look_to": Vector3(2.4, 1.42, -0.8),
		"fov_from": 46.0,
		"fov_to": 40.0,
		"speaker": "SECTOR COMMAND · 148.42 MHz",
		"line": "\"*click* — Bravo-Actual to Hammer-1, do you copy? Convoy beacon flatlined at Milepost 0... whole Cascade facility went dark.\"",
		"show_title": true,
		"sheltered": true,
	},
	{
		"stage": Stage.SHOT_FALLEN_SQUAD,
		"dur": 5.6,
		"from_off": Vector3(6.4, 1.65, 5.2),
		"to_off": Vector3(7.4, 1.55, -2.8),
		"look_from": Vector3(3.4, 0.65, 1.4),
		"look_to": Vector3(3.8, 0.68, -1.2),
		"fov_from": 42.0,
		"fov_to": 40.0,
		"speaker": "BRAVO-ACTUAL · 148.42 MHz",
		"line": "\"Say again, Hammer-1. If anyone made it out of that armored transport—check Miller, Reyes, and Chen for spare mags and medical.\"",
		"show_title": false,
		"sheltered": false,
	},
	{
		"stage": Stage.SHOT_SURVIVOR_RISE,
		"dur": 5.2,
		"from_off": Vector3(-2.8, 1.55, -7.0),
		"to_off": Vector3(0.4, 1.72, -7.4),
		"look_from": Vector3(1.6, 1.22, -1.6),
		"look_to": Vector3(1.4, 1.28, -2.2),
		"fov_from": 44.0,
		"fov_to": 48.0,
		"speaker": "BRAVO-ACTUAL · 148.42 MHz",
		"line": "\"Grab your sidearm [2], halogen torch [F], and tactical pack [Tab]. Fire only to survive—stay off the dark tree lines.\"",
		"show_title": false,
		"sheltered": false,
	},
	{
		"stage": Stage.SHOT_HIGHWAY_HANDOFF,
		"dur": 5.0,
		"from_off": Vector3(2.8, 3.65, -8.8),
		"to_off": Vector3(0.0, 1.48, 0.0), # dynamically blends to live gameplay camera!
		"look_from": Vector3(1.4, 1.15, -2.0),
		"look_to": Vector3(0.0, 1.30, -6.0),
		"fov_from": 50.0,
		"fov_to": 68.0,
		"speaker": "BRAVO-ACTUAL · 148.42 MHz",
		"line": "\"Power three valley relays to call extraction... Hammer-1, you're the last one on net. Good luck.\"",
		"show_title": false,
		"sheltered": false,
	},
]

var stage: int = Stage.SHOT_WRECKAGE
var escape_timer_sec: float = 0.0
var is_active: bool = true

var _player: ThirdPersonPlayer
var _inventory: SurvivalInventory
var _delta_store: ChunkDeltaStore
var _audio: WorldAudioController
var _crash_origin: Vector3 = Vector3.ZERO
var _exit_world_pos: Vector3 = Vector3.ZERO
var _van_node: Node3D

var _shot_idx: int = 0
var _shot_t: float = 0.0
var _orig_fov: float = 68.0
var _storm_swelled: bool = false

var _fade_rect: ColorRect
var _bar_top: ColorRect
var _bar_bot: ColorRect
var _title_box: VBoxContainer
var _subtitle_box: PanelContainer
var _speaker_lbl: Label
var _sub_lbl: Label
var _skip_lbl: Label


func setup(p_player: ThirdPersonPlayer, p_inv: SurvivalInventory, p_store: ChunkDeltaStore, crash_local_origin: Vector3, exit_local_pos: Vector3, skip_immediate: bool = false, p_audio: WorldAudioController = null) -> void:
	_player = p_player
	_inventory = p_inv
	_delta_store = p_store
	_audio = p_audio
	_crash_origin = crash_local_origin
	_exit_world_pos = exit_local_pos
	layer = 14

	_build_ui()

	if skip_immediate or (_delta_store != null and _delta_store.cold_open_completed):
		force_complete_immediately()
		return

	_locate_live_van_nodes()
	if _player != null:
		_player.controls_locked = true
		_player.visible = true
		_player.global_position = _get_van_exit_pos()
		if _player.camera != null:
			_orig_fov = _player.camera.fov
		if _player.spring_arm != null:
			_player.spring_arm.position = Vector3.ZERO
			_player.spring_arm.spring_length = 0.0
		if _player.rig != null:
			_player.rig.set_first_person_mode(false)
			_player.rig.play_locomotion(0.0, true, false, false, 0.0, true)

	if _audio != null:
		_audio.force_sheltered = true
		_audio.play_world_sfx_3d("van_warning", _crash_origin + Vector3(0.5, 1.3, 0.0), -5.0)
		_audio.play_voice_tag("gasp", -3.0, 0.94)

	_enter_shot(0)


func force_complete_immediately() -> void:
	is_active = false
	stage = Stage.CUTOFF_DONE
	if _audio != null:
		_audio.force_sheltered = false
	if _player != null:
		_player.visible = true
		_player.global_position = _get_van_exit_pos()
		if _player.camera != null:
			_player.camera.fov = _orig_fov
		_player._apply_camera_mode()
		_player.controls_locked = false
		if _player.camera_pivot != null:
			_player.camera_pivot.global_position = _player.global_position + Vector3(0.0, 1.32, 0.0)
			_player.camera_pivot.rotation = Vector3(_player._pitch, _player._yaw, 0.0)
		if not DisplayServer.get_name().contains("headless") and not OS.has_environment("NO_MOUSE_CAPTURE"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _delta_store != null and not _delta_store.cold_open_completed:
		_delta_store.cold_open_completed = true
		_delta_store.cold_open_escape_sec = 0.0
	if _inventory != null:
		_inventory.apply_cold_open_escape_time(0.0)
	cold_open_finished.emit(escape_timer_sec, _inventory.health if _inventory != null else 100.0)
	visible = false
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if not is_active:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not event.is_echo():
		var kc := (event as InputEventKey).keycode
		if kc == KEY_SPACE or kc == KEY_ESCAPE or kc == KEY_ENTER:
			get_viewport().set_input_as_handled()
			force_complete_immediately()


func _process(delta: float) -> void:
	if not is_active:
		return
	escape_timer_sec += delta
	_shot_t += delta

	if _shot_idx >= SHOTS.size():
		force_complete_immediately()
		return

	var sh: Dictionary = SHOTS[_shot_idx]
	var dur: float = float(sh["dur"])
	var raw_u: float = clampf(_shot_t / dur, 0.0, 1.0)
	# Smooth cinematic cubic ease-in-out
	var u: float = raw_u * raw_u * (3.0 - 2.0 * raw_u)

	# Fade from black over first 1.6s of shot 0
	if _fade_rect != null:
		if _shot_idx == 0:
			_fade_rect.color.a = clampf(1.0 - (_shot_t / 1.55), 0.0, 1.0)
		else:
			_fade_rect.color.a = 0.0

	# Storm swell & subtle impact shake on shot 1 entry
	if _shot_idx == 1 and not _storm_swelled:
		_storm_swelled = true
		if _audio != null:
			_audio.force_sheltered = false
			_audio.play_world_sfx_3d("van_door_kick", _crash_origin, 3.0)
			_audio.play_world_sfx_3d("van_door_open", _crash_origin, 2.0)

	# Title card fade (Shot 0 only)
	if _title_box != null:
		if bool(sh["show_title"]):
			var t_in: float = clampf((_shot_t - 0.8) / 1.1, 0.0, 1.0)
			var t_out: float = clampf((dur - _shot_t) / 0.9, 0.0, 1.0)
			_title_box.modulate.a = minf(t_in, t_out)
			_title_box.visible = true
		else:
			_title_box.visible = false

	# Subtitle fade
	if _subtitle_box != null:
		var s_in: float = clampf(_shot_t / 0.55, 0.0, 1.0)
		var s_out: float = clampf((dur - _shot_t) / 0.55, 0.0, 1.0)
		_subtitle_box.modulate.a = minf(s_in, s_out)
		_subtitle_box.visible = UISettingsState.get_state().subtitles_enabled

	# Retract 2.39:1 letterbox bars smoothly across the final 2.0s of handoff shot
	var bar_pct: float = 0.115
	if _shot_idx == SHOTS.size() - 1 and raw_u > 0.60:
		var r := clampf((raw_u - 0.60) / 0.40, 0.0, 1.0)
		bar_pct = lerpf(0.115, 0.0, r * r * (3.0 - 2.0 * r))
	if _bar_top != null:
		_bar_top.anchor_bottom = bar_pct
	if _bar_bot != null:
		_bar_bot.anchor_top = 1.0 - bar_pct

	# Smooth camera choreography + subtle organic breathing handheld tremor
	if _player != null and _player.camera_pivot != null:
		var from_p: Vector3 = _crash_origin + (sh["from_off"] as Vector3)
		var to_p: Vector3 = _crash_origin + (sh["to_off"] as Vector3)
		var look_from: Vector3 = _crash_origin + (sh["look_from"] as Vector3)
		var look_to: Vector3 = _crash_origin + (sh["look_to"] as Vector3)

		if _shot_idx == SHOTS.size() - 1:
			var p_pos := _get_van_exit_pos()
			var yaw_f := Basis(Vector3.UP, _player._yaw)
			to_p = p_pos + Vector3(0.0, 1.48, 0.0) + (yaw_f * Vector3(0.0, 0.0, 2.4))
			look_to = p_pos + Vector3(0.0, 1.32, 0.0) + (yaw_f * Vector3(0.0, 0.0, -5.0))

		var breath := Vector3(
			sin(escape_timer_sec * 1.15) * 0.032,
			sin(escape_timer_sec * 1.65) * 0.022,
			cos(escape_timer_sec * 0.95) * 0.020
		)
		var cam_pos := from_p.lerp(to_p, u) + breath * (1.0 - (u if _shot_idx == SHOTS.size() - 1 else 0.0))
		var look_at_p := look_from.lerp(look_to, u)
		_player.camera_pivot.global_position = cam_pos
		_player.camera_pivot.look_at(look_at_p, Vector3.UP)
		if _player.camera != null:
			_player.camera.fov = lerpf(float(sh["fov_from"]), float(sh["fov_to"]), u)

	if _shot_t >= dur:
		_shot_idx += 1
		if _shot_idx >= SHOTS.size():
			force_complete_immediately()
		else:
			_enter_shot(_shot_idx)


func _enter_shot(idx: int) -> void:
	_shot_idx = idx
	_shot_t = 0.0
	var sh: Dictionary = SHOTS[idx]
	stage = int(sh["stage"])
	if _audio != null:
		_audio.force_sheltered = bool(sh["sheltered"])
		_audio.play_world_sfx_3d("radio_squelch", _crash_origin, -5.5)
	if _speaker_lbl != null:
		_speaker_lbl.text = String(sh["speaker"])
	if _sub_lbl != null:
		_sub_lbl.text = _format_line(String(sh["line"]))


func _format_line(raw: String) -> String:
	var inp := InputRebindService.get_service()
	return (raw
		.replace("[F]", "[%s]" % inp.get_action_key_label("toggle_flashlight"))
		.replace("[Tab]", "[%s]" % inp.get_action_key_label("toggle_inventory")))


func _locate_live_van_nodes() -> void:
	var tree_root := get_tree().get_root()
	if tree_root == null:
		return
	_van_node = tree_root.find_child("WreckedCargoVan", true, false) as Node3D


func _get_van_exit_pos() -> Vector3:
	if _van_node != null and is_instance_valid(_van_node):
		var em := _van_node.get_node_or_null("ExitShoulderMarker") as Node3D
		if em != null:
			return em.global_position
	return _exit_world_pos


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# 2.39:1 cinema letterbox bars
	_bar_top = ColorRect.new()
	_bar_top.anchor_left = 0.0; _bar_top.anchor_right = 1.0
	_bar_top.anchor_top = 0.0; _bar_top.anchor_bottom = 0.115
	_bar_top.color = Color(0.0, 0.0, 0.0, 1.0)
	_bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_bar_top)

	_bar_bot = ColorRect.new()
	_bar_bot.anchor_left = 0.0; _bar_bot.anchor_right = 1.0
	_bar_bot.anchor_top = 0.885; _bar_bot.anchor_bottom = 1.0
	_bar_bot.color = Color(0.0, 0.0, 0.0, 1.0)
	_bar_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_bar_bot)

	# Full-screen fade from black
	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fade_rect)

	# Atmospheric opening title card (upper-center above truck silhouette)
	var title_wrap := CenterContainer.new()
	title_wrap.anchor_left = 0.1; title_wrap.anchor_right = 0.9
	title_wrap.anchor_top = 0.18; title_wrap.anchor_bottom = 0.36
	title_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(title_wrap)

	_title_box = VBoxContainer.new()
	_title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_box.add_theme_constant_override("separation", 4)
	_title_box.modulate.a = 0.0
	title_wrap.add_child(_title_box)

	var loc_lbl := Label.new()
	loc_lbl.text = "CASCADE SECTOR 04 · SAT OCT 24 1998 · 21:42 PDT"
	loc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(loc_lbl, DetourUITheme.FONT_TECH, 12, Color(0.76, 0.80, 0.82))
	_title_box.add_child(loc_lbl)

	var main_lbl := Label.new()
	main_lbl.text = "DEAD RECKONING"
	main_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(main_lbl, DetourUITheme.FONT_HEADER, 44, Color(0.92, 0.93, 0.91))
	_title_box.add_child(main_lbl)

	var sub_tag := Label.new()
	sub_tag.text = "SQUAD HAMMER-1 · SOLE SURVIVOR"
	sub_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(sub_tag, DetourUITheme.FONT_MONO, 12, Color(0.78, 0.42, 0.34))
	_title_box.add_child(sub_tag)

	# Subtitle panel inside bottom safe zone
	var sub_wrap := CenterContainer.new()
	sub_wrap.anchor_left = 0.12; sub_wrap.anchor_right = 0.88
	sub_wrap.anchor_top = 0.74; sub_wrap.anchor_bottom = 0.87
	sub_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sub_wrap)

	_subtitle_box = PanelContainer.new()
	_subtitle_box.custom_minimum_size = Vector2(560, 0)
	_subtitle_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_box.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.015, 0.018, 0.022, 0.78), Color(0.42, 0.46, 0.48, 0.28), 18, 10))
	sub_wrap.add_child(_subtitle_box)

	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 3)
	_subtitle_box.add_child(rvb)

	_speaker_lbl = Label.new()
	_speaker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(_speaker_lbl, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_FINE_GREEN)
	rvb.add_child(_speaker_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.custom_minimum_size = Vector2(600, 0)
	DetourUITheme.style_label(_sub_lbl, DetourUITheme.FONT_MONO, 14, DetourUITheme.C_BONE)
	rvb.add_child(_sub_lbl)

	# Subtle skip hint anchored inside bottom letterbox bar
	_skip_lbl = Label.new()
	_skip_lbl.text = "[SPACE / ESC] SKIP"
	_skip_lbl.anchor_left = 0.78; _skip_lbl.anchor_right = 0.98
	_skip_lbl.anchor_top = 0.91; _skip_lbl.anchor_bottom = 0.98
	_skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(_skip_lbl, DetourUITheme.FONT_TECH, 11, Color(0.62, 0.65, 0.67, 0.75))
	root.add_child(_skip_lbl)
