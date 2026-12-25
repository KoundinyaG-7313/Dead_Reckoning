class_name FinaleDirector
extends Node

## Relay Escalation & Station HF-01 Climax Finale + End-of-Run Debrief.
## Shifts carrier/atmosphere subtly with relay_escalation_tier (1 -> 3), then runs the
## playable Station HF-01 finale exchange, perimeter Woodland Being silhouettes, blackout,
## and end-of-run debrief transcript without over-explaining the beings.

signal debrief_opened()

enum ClimaxStage {
	NONE,
	APPROACH_BOWL,
	CONSOLE_EXCHANGE,
	BLACKOUT_SILENCE,
	PURGE_FADE,
	ESCAPE_FADE,
	GAME_OVER,
	DEBRIEF_SHOWN,
}

const FINALE_BEATS_STANDARD: Array[Dictionary] = [
	{
		"dur": 5.6,
		"clip_id": "finale_std_01",
		"speaker": "ALDER-VANE NET · 148.42 MHz",
		"line": "\"Telemetry received. Director Kessler confirms Sub-Level 04 hatch status: UNSEALED.\""
	},
	{
		"dur": 6.0,
		"clip_id": "finale_std_02",
		"speaker": "ALDER-VANE NET · 148.42 MHz",
		"line": "\"Abort rescue approach. Wildfire sterilization drop shifted to 06:00 hrs. Thank you, Corporal.\""
	},
	{
		"dur": 5.8,
		"clip_id": "finale_std_03",
		"tape_id": "tape_tier0_coldstorage",
		"speaker": "SUBJECT 01 · 148.42 MHz",
		"line": "[metal studs groan beneath the hatch] \"...Gate is open now. Please send a medic. It's cold.\""
	},
	{
		"dur": 5.2,
		"tape_id": "tape_tier3_hatch",
		"speaker": "BLACKWOOD · 148.42 MHz",
		"line": "[heavy steel hinges slam upward behind your lantern — breathing closes in from the fog]"
	},
]

const FINALE_BEATS_CARRIER_LOCK: Array[Dictionary] = [
	{
		"dur": 5.8,
		"clip_id": "finale_lock_01",
		"speaker": "BIO-SCREEN · 148.42 MHz",
		"line": "\"ALERT — HAMMER-1 telemetry flags VANCE, D. — POSITIVE. Elevated BW-9 neural spore load detected.\""
	},
	{
		"dur": 6.0,
		"clip_id": "finale_lock_02",
		"speaker": "ALDER-VANE NET · 148.42 MHz",
		"line": "\"Evacuation LOCKED. Specimen reclassified: SUBJECT 08. Maintain perimeter lights.\""
	},
	{
		"dur": 5.2,
		"clip_id": "finale_lock_03",
		"tape_id": "tape_tier1_ducts",
		"speaker": "SUBJECT 01 · 148.42 MHz",
		"line": "[tall pale silhouettes step quietly inside the beam without squinting] \"...Welcome down to Level Four.\""
	},
]

var stage: int = ClimaxStage.NONE
var finale_world_pos: Vector3 = Vector3.ZERO
var secret_exit_world_pos: Vector3 = Vector3.ZERO
var secret_exit_outward_dir: Vector2 = Vector2(0.0, -1.0)
var _escape_triggered: bool = false
var _carrier_lock_route: bool = false
var _active_beats: Array[Dictionary] = []
var _ending_cam: Camera3D = null
var _ending_cam_start: Vector3 = Vector3.ZERO
var _ending_cam_end: Vector3 = Vector3.ZERO
var _ending_cam_look: Vector3 = Vector3.ZERO
var _ending_fade_dur: float = 3.2
var _beat_idx: int = 0
var _beat_timer: float = 0.0
var _blackout_timer: float = 0.0
var _rotor_phase: float = 0.0

var _world: CascadeWorldBuilder
var _player: ThirdPersonPlayer
var _inventory: SurvivalInventory
var _delta_store: ChunkDeltaStore
var _clock: WorldClockWeather
var _radio_music: RadioMusicSystem
var _strain: MentalStrainSystem
var _threats: ThreatsSystem
var _ui: DiegeticUIOverlays
var _env: WorldEnvironment

var _rotor_player: AudioStreamPlayer3D
var _blackout_layer: CanvasLayer
var _blackout_rect: ColorRect
var _debrief_panel: PanelContainer
var _debrief_rtl: RichTextLabel
var _base_fog_density: float = 0.0042


func setup(
	p_world: CascadeWorldBuilder,
	p_player: ThirdPersonPlayer,
	p_inventory: SurvivalInventory,
	p_delta_store: ChunkDeltaStore,
	p_clock: WorldClockWeather,
	p_radio_music: RadioMusicSystem,
	p_strain: MentalStrainSystem,
	p_threats: ThreatsSystem,
	p_ui: DiegeticUIOverlays,
	p_env: WorldEnvironment
) -> void:
	_world = p_world
	_player = p_player
	_inventory = p_inventory
	_delta_store = p_delta_store
	_clock = p_clock
	_radio_music = p_radio_music
	_strain = p_strain
	_threats = p_threats
	_ui = p_ui
	_env = p_env
	if _env != null and _env.environment != null:
		_base_fog_density = _env.environment.fog_density

	if _world != null and _world.blueprint != null:
		for st in _world.blueprint.structures:
			if int(st["kind"]) == WorldBlueprint.StructureKind.FINALE_CACHE:
				finale_world_pos = st["pos"]
			elif bool(st.get("is_mountain_exit", false)):
				secret_exit_world_pos = st["pos"]
				var v := Vector2(secret_exit_world_pos.x, secret_exit_world_pos.z)
				if v.length_squared() > 1.0:
					secret_exit_outward_dir = v.normalized()

	_build_rotor_audio()
	_build_debrief_overlay()


func _build_rotor_audio() -> void:
	_rotor_player = AudioStreamPlayer3D.new()
	_rotor_player.name = "HF01PhantomRotor3D"
	_rotor_player.bus = &"Threats" if AudioServer.get_bus_index("Threats") >= 0 else &"Master"
	WorldAudioController.configure_spatial_player(_rotor_player, 18.0, 86.0, 3800.0, -22.0, 1.25, true)
	_rotor_player.volume_db = -60.0
	_rotor_player.pitch_scale = 0.42
	var hum_s := ResourceLoader.load("res://assets/audio/sfx/van_warning/Vehicle_Car_Warning_Interior_Loop_Mono_01.wav") as AudioStream
	if hum_s != null:
		_rotor_player.stream = hum_s
		_rotor_player.finished.connect(func():
			if is_instance_valid(_rotor_player) and stage in [ClimaxStage.APPROACH_BOWL, ClimaxStage.CONSOLE_EXCHANGE]:
				_rotor_player.play()
		)
	add_child(_rotor_player)


func _build_debrief_overlay() -> void:
	_blackout_layer = CanvasLayer.new()
	_blackout_layer.name = "FinaleDebriefLayer"
	_blackout_layer.layer = 95
	_blackout_layer.visible = false
	add_child(_blackout_layer)

	_blackout_rect = ColorRect.new()
	_blackout_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blackout_rect.color = Color(0.01, 0.012, 0.016, 0.0)
	_blackout_layer.add_child(_blackout_rect)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blackout_layer.add_child(cc)

	_debrief_panel = PanelContainer.new()
	_debrief_panel.custom_minimum_size = Vector2(760, 520)
	_debrief_panel.visible = false
	_debrief_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.028, 0.032, 0.038, 0.96), DetourUITheme.C_CAUTION_AMBER, 28, 24))
	cc.add_child(_debrief_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	_debrief_panel.add_child(vb)

	var hdr := Label.new()
	hdr.text = "ALDER-VANE INCIDENT FILE · SITE BLACKWOOD (OCT 1998)"
	DetourUITheme.style_label(hdr, DetourUITheme.FONT_STAMP, 20, DetourUITheme.C_CAUTION_AMBER)
	vb.add_child(hdr)
	vb.add_child(DetourUITheme.make_hairline(660.0, Color(0.75, 0.62, 0.36, 0.35)))

	_debrief_rtl = RichTextLabel.new()
	_debrief_rtl.bbcode_enabled = true
	_debrief_rtl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	DetourUITheme.style_rich_text(_debrief_rtl, DetourUITheme.FONT_MONO, 13, DetourUITheme.C_BONE)
	vb.add_child(_debrief_rtl)

	var btn_hb := HBoxContainer.new()
	btn_hb.alignment = BoxContainer.ALIGNMENT_END
	btn_hb.add_theme_constant_override("separation", 12)
	vb.add_child(btn_hb)

	var new_btn := Button.new()
	new_btn.text = "NEW FIELD DEPLOYMENT"
	DetourUITheme.style_clean_button(new_btn, DetourUITheme.C_FINE_GREEN, 12)
	new_btn.pressed.connect(func():
		SaveSlotManager.pending_launch = {"mode": "new", "seed": 1000000 + (randi() % 8999999), "skip_cold_open": false}
		get_tree().change_scene_to_file("res://scenes/CascadeWorld.tscn")
	)
	btn_hb.add_child(new_btn)

	var title_btn := Button.new()
	title_btn.text = "RETURN TO TITLE"
	DetourUITheme.style_clean_button(title_btn, DetourUITheme.C_BONE, 12)
	title_btn.pressed.connect(func():
		get_tree().change_scene_to_file("res://scenes/TitleMenu.tscn")
	)
	btn_hb.add_child(title_btn)


func trigger_console_interaction() -> bool:
	if _delta_store == null:
		return false
	var tier: int = _delta_store.relay_escalation_tier
	if tier < 3:
		if _ui != null:
			_ui._show_toast("Station HF-01 console dead (%d / 3 valley relays feeding carrier)." % tier)
		return false
	if stage in [ClimaxStage.CONSOLE_EXCHANGE, ClimaxStage.BLACKOUT_SILENCE, ClimaxStage.PURGE_FADE, ClimaxStage.ESCAPE_FADE, ClimaxStage.DEBRIEF_SHOWN]:
		return false
	_begin_climax_sequence()
	return true


func trigger_purge_ending() -> bool:
	if _delta_store == null:
		return false
	var tier: int = _delta_store.relay_escalation_tier
	if tier < 3:
		if _ui != null:
			_ui._show_toast("Thermal purge breaker cold — bring all 3 relays online (%d / 3) to load Sub-Level 04." % tier)
		return false
	if stage in [ClimaxStage.CONSOLE_EXCHANGE, ClimaxStage.BLACKOUT_SILENCE, ClimaxStage.PURGE_FADE, ClimaxStage.ESCAPE_FADE, ClimaxStage.DEBRIEF_SHOWN]:
		return false
	stage = ClimaxStage.PURGE_FADE
	_ending_fade_dur = 4.2
	_blackout_timer = _ending_fade_dur
	_blackout_layer.visible = true
	_debrief_panel.visible = false
	_blackout_rect.color = Color(0.06, 0.045, 0.032, 0.0)
	if _rotor_player != null:
		_rotor_player.stop()
	if _radio_music != null:
		_radio_music.clear_external_broadcast()
		_radio_music.play_radio_clip("", "tape_breaker_arc", 0.5)
		_radio_music.set_music_override("shelter")
	if _world != null and _world.world_audio != null:
		_world.world_audio.play_ui_sfx("breaker_throw", -1.0)
	if _player != null:
		_player.add_camera_impulse(0.85)
		_player.controls_locked = true
		_player.mouse_look_locked = true
		_start_ending_camera(Vector3(0.0, 2.2, 1.8), Vector3(-6.0, 7.5, 11.0), Vector3(0.0, 1.6, 0.0))
	if _ui != null:
		_ui.hide_broadcast_caption()
		_ui._show_toast("Thermal purge fired — 480V arcing down into Sub-Level 04 diesel tanks...")
	return true


func _start_ending_camera(local_start_off: Vector3, local_end_off: Vector3, look_off: Vector3) -> void:
	if _player == null:
		return
	if _ending_cam == null:
		_ending_cam = Camera3D.new()
		_ending_cam.name = "FinaleEndingCamera"
		_ending_cam.fov = 54.0
		add_child(_ending_cam)
	var base := _player.global_position
	_ending_cam_start = base + local_start_off
	_ending_cam_end = base + local_end_off
	_ending_cam_look = base + look_off
	_ending_cam.global_position = _ending_cam_start
	if _ending_cam_start.distance_squared_to(_ending_cam_look) > 0.04:
		_ending_cam.look_at(_ending_cam_look, Vector3.UP)
	_ending_cam.current = true


func inspect_hf01_hatch() -> void:
	if _delta_store == null:
		return
	_delta_store.finale_state["hf_hatch_inspected"] = true
	var msg := "Steel studs around the Sub-Level 04 hatch are sheared upward from underneath. Warm vapor smelling of formaldehyde curls through the split gasket."
	if not _delta_store.discovered_clues.has("hf01_hatch_bolts"):
		_delta_store.discovered_clues["hf01_hatch_bolts"] = {
			"clue_key": "hf01_hatch_bolts",
			"title": "SUB-LEVEL 04 ACCESS HATCH",
			"pin_label": "BREACHED FROM BELOW",
			"category": "triangulation",
			"reveals_hf": true,
			"world_pos": [finale_world_pos.x, finale_world_pos.y, finale_world_pos.z],
		}
		if _clock != null:
			_delta_store.add_log_entry(_clock.get_date_string(), _clock.get_time_string(), _clock.get_weather_string(), "SUB-LEVEL 04 ACCESS HATCH", msg)
	if _ui != null:
		_ui._show_toast(msg)


func _begin_climax_sequence() -> void:
	stage = ClimaxStage.CONSOLE_EXCHANGE
	_beat_idx = 0
	var calls := int(_delta_store.finale_state.get("radio_calls_answered", 0)) if _delta_store != null else 0
	var b_hits := int(_delta_store.finale_state.get("blight_hits", 0)) if _delta_store != null else 0
	var st_val := _strain.strain if _strain != null else 0.0
	_carrier_lock_route = (st_val >= 60.0 or b_hits >= 2 or calls >= 3)
	_active_beats = FINALE_BEATS_CARRIER_LOCK if _carrier_lock_route else FINALE_BEATS_STANDARD
	_delta_store.finale_state["stage"] = "climax_active"
	if _inventory != null:
		_inventory.radio_freq_mhz = 148.42
		_inventory.radio_enabled = true
	if _radio_music != null:
		_radio_music.set_music_override("finale")
	if _threats != null:
		_threats.spawn_hf01_perimeter_ring(finale_world_pos, 16.5, 4)
	if _rotor_player != null and _rotor_player.stream != null and not _rotor_player.playing:
		_rotor_player.volume_db = -18.0
		_rotor_player.play()
	_apply_next_beat()


func _apply_next_beat() -> void:
	if _beat_idx >= _active_beats.size():
		_begin_blackout()
		return
	var b: Dictionary = _active_beats[_beat_idx]
	_beat_timer = float(b["dur"])
	if _radio_music != null:
		_radio_music.register_external_broadcast(148.42, String(b["speaker"]), String(b["line"]), _beat_timer, true, String(b.get("clip_id", "")), String(b.get("tape_id", "")))
	if _strain != null:
		_strain.add_strain(10.0)


func _begin_blackout() -> void:
	stage = ClimaxStage.BLACKOUT_SILENCE
	_ending_fade_dur = 3.6
	_blackout_timer = _ending_fade_dur
	_blackout_layer.visible = true
	_debrief_panel.visible = false
	_blackout_rect.color = Color(0.10, 0.075, 0.035, 0.0) if _carrier_lock_route else Color(0.01, 0.012, 0.016, 0.0)
	if _radio_music != null:
		_radio_music.clear_external_broadcast()
		_radio_music.set_music_override("ending")
	if _rotor_player != null:
		_rotor_player.stop()
	if _player != null:
		_player.flashlight_enabled = false
		_player.controls_locked = true
		_start_ending_camera(Vector3(0.4, 1.4, 1.2), Vector3(1.8, 0.85, 3.6), Vector3(0.0, 4.8, -4.0))


func trigger_mountain_escape_ending() -> bool:
	if _delta_store == null:
		return false
	if stage in [ClimaxStage.CONSOLE_EXCHANGE, ClimaxStage.BLACKOUT_SILENCE, ClimaxStage.PURGE_FADE, ClimaxStage.ESCAPE_FADE, ClimaxStage.DEBRIEF_SHOWN]:
		return false
	_escape_triggered = true
	stage = ClimaxStage.ESCAPE_FADE
	_ending_fade_dur = 2.8
	_blackout_timer = _ending_fade_dur
	_blackout_layer.visible = true
	_debrief_panel.visible = false
	_blackout_rect.color = Color(0.032, 0.042, 0.052, 0.0)
	if _radio_music != null:
		_radio_music.clear_external_broadcast()
		_radio_music.set_music_override("shelter")
	if _rotor_player != null:
		_rotor_player.stop()
	if _player != null:
		_player.controls_locked = true
		_start_ending_camera(Vector3(0.0, 1.7, 2.5), Vector3(2.0, 4.5, 8.5), Vector3(0.0, 1.6, -4.0))
	if _ui != null:
		_ui.hide_broadcast_caption()
		_ui._show_toast("You step past the outer pass marker toward the Yakima ridge road...")
	return true


func show_escape_debrief_now() -> void:
	stage = ClimaxStage.DEBRIEF_SHOWN
	_delta_store.finale_state["stage"] = "completed"
	_delta_store.finale_state["ending_id"] = "escaped_mountain_pass"
	_blackout_layer.visible = true
	_blackout_rect.color = Color(0.032, 0.042, 0.052, 0.94)
	_debrief_panel.visible = true
	if _ui != null:
		_ui.hide_broadcast_caption()
	if _player != null:
		_player.mouse_look_locked = true
		if not DisplayServer.get_name().contains("headless") and not OS.has_environment("NO_MOUSE_CAPTURE"):
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var days := (_clock.day_index + 1) if _clock != null else 1
	var relays := _delta_store.get_activated_tower_count()
	var clues := _delta_store.discovered_clues.size()
	var calls := int(_delta_store.finale_state.get("radio_calls_answered", 0))
	var b_hits := int(_delta_store.finale_state.get("blight_hits", 0))
	var sightings := int(_delta_store.finale_state.get("being_sightings", 0))
	var ptime := SaveSlotManager.format_playtime(_world.session_playtime_sec if _world != null else 0.0)

	var ending_header := "ENDING: QUARANTINE FUGITIVE — SITE BLACKWOOD UNRESOLVED"
	var ending_note := ""
	if relays == 0:
		ending_note = (
			"Broke out past Capt. Brandt's north gate barricade before dawn without lighting a single relay. "
			+ "Military police picked Vance up on Highway 9 with mud-caked boots and zero paperwork.\n\n"
			+ "Forty-eight hours later, yellow ochre mold bloomed across the Yakima motor-pool drainage grate."
		)
	elif relays < 3:
		ending_note = (
			"Escaped past the north checkpoint leaving %d perimeter relay(s) humming inside the fog. "
			+ "Alder-Vane burned the triage tents the next afternoon and sealed the file under chemical spill.\n\n"
			+ "Bloodwork drawn at quarantine triage flagged trace BW-9 spores beneath Vance's fingernails."
		) % relays
	else:
		ending_header = "ENDING: QUARANTINE FUGITIVE — OUTBREAK ESCAPED"
		ending_note = (
			"Powered all three Blackwood relays and bolted north before pulling either HF-01 switch. "
			+ "By morning, motorists on Interstate 82 reported pale deer standing motionless past the exit ramps.\n\n"
			+ "Vance made it out alive. So did what was underneath the concrete hatch."
		)

	_debrief_rtl.text = (
		"[color=#79c993][b]%s[/b][/color]\n\n" % ending_header
		+ "[b]SECRET ENDING · OUTER MOUNTAIN PASS[/b]\n"
		+ "• Days Logged in Basin: [b]%d[/b]  ·  Real Time: [b]%s[/b]\n" % [days, ptime]
		+ "• RF Relays Energized: [b]%d / 3[/b]\n" % relays
		+ "• Field Clues Archived: [b]%d[/b]  ·  148.42 MHz Calls Logged: [b]%d[/b]\n" % [clues, calls]
		+ "• Blight Contacts: [b]%d[/b]  ·  Treeline Sightings: [b]%d[/b]\n\n" % [b_hits, sightings]
		+ "[i]Yakima Sector Recovery Note, Oct 1998:[/i]\n"
		+ ending_note
	)
	debrief_opened.emit()


func trigger_game_over(cause_text: String = "") -> void:
	if stage in [ClimaxStage.GAME_OVER, ClimaxStage.DEBRIEF_SHOWN, ClimaxStage.PURGE_FADE, ClimaxStage.ESCAPE_FADE, ClimaxStage.CONSOLE_EXCHANGE, ClimaxStage.BLACKOUT_SILENCE]:
		return
	stage = ClimaxStage.GAME_OVER
	if _rotor_player != null:
		_rotor_player.stop()
	if _radio_music != null:
		_radio_music.clear_external_broadcast()
		_radio_music.set_music_override("ending")
	if _ui != null:
		_ui.hide_broadcast_caption()
	if _player != null:
		_player.controls_locked = true
		_player.mouse_look_locked = true
		if not DisplayServer.get_name().contains("headless") and not OS.has_environment("NO_MOUSE_CAPTURE"):
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_blackout_layer.visible = true
	_blackout_rect.color = Color(0.032, 0.010, 0.010, 0.92)
	_debrief_panel.visible = true

	var cause := cause_text
	if cause == "":
		if _inventory != null and _inventory.last_damage_source != "":
			cause = _inventory.last_damage_source
		elif _inventory != null and _inventory.hypothermia_stage >= 2:
			cause = "Severe Hypothermia"
		elif _inventory != null and _inventory.bleeding_severity > 10.0:
			cause = "Untreated Blood Loss"
		elif _inventory != null and (_inventory.hunger <= 1.0 or _inventory.thirst <= 1.0):
			cause = "Exposure & Dehydration"
		else:
			cause = "Critical Trauma in Exclusion Zone"

	var days := (_clock.day_index + 1) if _clock != null else 1
	var relays := _delta_store.get_activated_tower_count() if _delta_store != null else 0
	var clues := _delta_store.discovered_clues.size() if _delta_store != null else 0
	var ptime := SaveSlotManager.format_playtime(_world.session_playtime_sec if _world != null else 0.0)
	_debrief_rtl.text = (
		"[color=#d94b3d][b]SIGNAL LOST — HAMMER-1 KIA[/b][/color]\n\n"
		+ "[b]CAUSE:[/b] %s\n" % cause
		+ "• Days Survived: [b]%d[/b]  ·  Real Time: [b]%s[/b]\n" % [days, ptime]
		+ "• Perimeter Relays Online: [b]%d / 3[/b]  ·  Alder-Vane Files: [b]%d[/b]\n\n" % [relays, clues]
		+ "[i]Project Blackwood remains uncontained. Load your latest field save or redeploy.[/i]"
	)
	var parent_hb := _debrief_panel.find_children("*", "HBoxContainer", true, false)
	if not parent_hb.is_empty():
		var hb := parent_hb[0] as HBoxContainer
		var recent := SaveSlotManager.get_most_recent_slot()
		var has_save: bool = bool(recent.get("exists", false))
		var existing_btn := hb.get_node_or_null("LoadLastSaveBtn") as Button
		if existing_btn == null:
			var load_b := Button.new()
			load_b.name = "LoadLastSaveBtn"
			load_b.text = "LOAD LAST SAVE"
			DetourUITheme.style_clean_button(load_b, DetourUITheme.C_CAUTION_AMBER, 12)
			load_b.disabled = not has_save
			load_b.pressed.connect(func():
				var rec := SaveSlotManager.get_most_recent_slot()
				if bool(rec.get("exists", false)):
					SaveSlotManager.pending_launch = {"mode": "load", "slot_id": String(rec["slot_id"]), "seed": int(rec.get("world_seed", 4041994)), "skip_cold_open": true}
					get_tree().change_scene_to_file("res://scenes/CascadeWorld.tscn")
			)
			hb.add_child(load_b)
			hb.move_child(load_b, 0)
		else:
			existing_btn.disabled = not has_save
	debrief_opened.emit()


func show_purge_debrief_now() -> void:
	stage = ClimaxStage.DEBRIEF_SHOWN
	_delta_store.finale_state["stage"] = "completed"
	_delta_store.finale_state["ending_id"] = "hf01_basin_sealed"
	_blackout_layer.visible = true
	_blackout_rect.color = Color(0.04, 0.038, 0.032, 0.95)
	_debrief_panel.visible = true
	if _ui != null:
		_ui.hide_broadcast_caption()
	if _player != null:
		_player.mouse_look_locked = true
		if not DisplayServer.get_name().contains("headless") and not OS.has_environment("NO_MOUSE_CAPTURE"):
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var days := (_clock.day_index + 1) if _clock != null else 1
	var clues := _delta_store.discovered_clues.size()
	var calls := int(_delta_store.finale_state.get("radio_calls_answered", 0))
	var b_hits := int(_delta_store.finale_state.get("blight_hits", 0))
	var sightings := int(_delta_store.finale_state.get("being_sightings", 0))
	var ptime := SaveSlotManager.format_playtime(_world.session_playtime_sec if _world != null else 0.0)
	_debrief_rtl.text = (
		"[color=#9fd3b4][b]ENDING: BLACKWOOD STERILIZED — SITE 04 BURNED CLEAN[/b][/color]\n\n"
		+ "[b]DEBRIEF RECORD · HAMMER-1 (CPL. D. VANCE)[/b]\n"
		+ "• Days Survived: [b]%d[/b]  ·  Real Time: [b]%s[/b]\n" % [days, ptime]
		+ "• Purge Manifold: [b]480V THERMAL OVERLOAD FIRED[/b]\n"
		+ "• Alder-Vane Files Recovered: [b]%d[/b]  ·  148.42 MHz Intercepts: [b]%d[/b]\n" % [clues, calls]
		+ "• BW-9 Contacts: [b]%d[/b]  ·  Vector Sightings: [b]%d[/b]\n\n" % [b_hits, sightings]
		+ "[i]Declassified Annex Summary, Nov 04, 1998:[/i]\n"
		+ "Thermal purge beneath Station HF-01 collapsed Sub-Level 04 at 03:14, turning the mycelial core to dry ash and severing all three perimeter relays permanently. The wildfire drop was cancelled.\n\n"
		+ "Project Blackwood is dead. No remains of Cpl. D. Vance were ever recovered from the basin."
	)
	debrief_opened.emit()


func show_debrief_now() -> void:
	stage = ClimaxStage.DEBRIEF_SHOWN
	_delta_store.finale_state["stage"] = "completed"
	_delta_store.finale_state["ending_id"] = "hf01_carrier_lock" if _carrier_lock_route else "hf01_bell_rang"
	_blackout_layer.visible = true
	_blackout_rect.color.a = 0.94
	_debrief_panel.visible = true
	if _ui != null:
		_ui.hide_broadcast_caption()
	if _player != null:
		_player.mouse_look_locked = true
		if not DisplayServer.get_name().contains("headless") and not OS.has_environment("NO_MOUSE_CAPTURE"):
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var days := (_clock.day_index + 1) if _clock != null else 1
	var relays := _delta_store.get_activated_tower_count()
	var clues := _delta_store.discovered_clues.size()
	var calls := int(_delta_store.finale_state.get("radio_calls_answered", 0))
	var b_hits := int(_delta_store.finale_state.get("blight_hits", 0))
	var sightings := int(_delta_store.finale_state.get("being_sightings", 0))
	var hatch_txt := "YES (studs bent upward from below)" if bool(_delta_store.finale_state.get("hf_hatch_inspected", false)) else "NO"
	var ptime := SaveSlotManager.format_playtime(_world.session_playtime_sec if _world != null else 0.0)
	var bearing_parts: Array[String] = []
	var origin_cp: Vector3 = _world.blueprint.crash_site_pos if (_world != null and _world.blueprint != null) else Vector3.ZERO
	for tk in _delta_store.activated_towers.keys():
		var tw: Dictionary = _delta_store.activated_towers[tk]
		var tp: Vector3 = tw["pos"]
		var deg: int = posmod(int(round(rad_to_deg(atan2(tp.x - origin_cp.x, -(tp.z - origin_cp.z))))), 360)
		bearing_parts.append("%03d°" % deg)
	var bearings_str: String = (" (%s)" % " / ".join(bearing_parts)) if not bearing_parts.is_empty() else ""

	if _carrier_lock_route:
		_debrief_rtl.text = (
			"[color=#e8a84a][b]ENDING: SUBJECT 08 — BW-9 INFECTION CONFIRMED[/b][/color]\n\n"
			+ "[b]DEBRIEF RECORD · HAMMER-1 (QUARANTINE HOLD)[/b]\n"
			+ "• Days Survived: [b]%d[/b]  ·  Real Time: [b]%s[/b]\n" % [days, ptime]
			+ "• Perimeter Relays Energized: [b]%d / 3[/b]%s\n" % [relays, bearings_str]
			+ "• Alder-Vane Files: [b]%d[/b]  ·  Hatch Inspected: [b]%s[/b]\n" % [clues, hatch_txt]
			+ "• 148.42 MHz Intercepts: [b]%d[/b]  ·  BW-9 Contacts: [b]%d[/b]\n\n" % [calls, b_hits]
			+ "[i]Alder-Vane Bio-Screening Log, Oct 31, 1998:[/i]\n"
			+ "Remote telemetry from Station HF-01 returned positive neural-mycelial load for Cpl. D. Vance. Evacuation denied. Specimen locked inside Sector 04 as Subject 08.\n\n"
			+ "Two weeks later, Subject 08 began repeating Sgt. Miller's callsign cleanly across 148.42 MHz."
		)
	else:
		_debrief_rtl.text = (
			"[color=#f0ad38][b]ENDING: CONTAINMENT BREACHED — SITE 04 UNSEALED[/b][/color]\n\n"
			+ "[b]DEBRIEF RECORD · HAMMER-1[/b]\n"
			+ "• Days Survived: [b]%d[/b]  ·  Real Time: [b]%s[/b]\n" % [days, ptime]
			+ "• Perimeter Relays Energized: [b]%d / 3[/b]%s\n" % [relays, bearings_str]
			+ "• Alder-Vane Files: [b]%d[/b]  ·  Hatch Inspected: [b]%s[/b]\n" % [clues, hatch_txt]
			+ "• 148.42 MHz Intercepts: [b]%d[/b]  ·  Vector Sightings: [b]%d[/b]\n\n" % [calls, sightings]
			+ "[i]Pentagon After-Action File, Nov 02, 1998:[/i]\n"
			+ "Transmitting telemetry from HF-01 tripped Kessler's sterilization abort window. By the time clean-up crews reached Highway 9, the Sub-Level 04 hatch stood folded backward into the rain.\n\n"
			+ "Six pale figures were spotted crossing the river bridge south toward town. Zero bodies found."
		)
	debrief_opened.emit()


func _physics_process(delta: float) -> void:
	if _delta_store == null:
		return

	# Subtle progressive fog/atmosphere oppression from relay_escalation_tier (1 -> 3)
	var tier: int = _delta_store.relay_escalation_tier
	if _env != null and _env.environment != null:
		var target_fog := _base_fog_density + float(tier) * 0.0014
		_env.environment.fog_density = lerpf(_env.environment.fog_density, target_fog, minf(1.0, delta * 0.45))

	if stage == ClimaxStage.NONE and tier >= 3 and _player != null and _world != null and _world.floating_origin != null:
		var wp := _world.floating_origin.local_to_world(_player.global_position)
		if Vector2(wp.x - finale_world_pos.x, wp.z - finale_world_pos.z).length() < 34.0:
			stage = ClimaxStage.APPROACH_BOWL
			if _rotor_player != null and _rotor_player.stream != null and not _rotor_player.playing:
				_rotor_player.volume_db = -14.0
				_rotor_player.play()
			if _ui != null:
				_ui._show_toast("Station HF-01 concrete bowl humming beneath your boots...")

	# Secret ending: physically hiking outward past the ONE mountain-facing Quarantine Gate
	if (not _escape_triggered) and stage in [ClimaxStage.NONE, ClimaxStage.APPROACH_BOWL] and secret_exit_world_pos != Vector3.ZERO and _player != null and _world != null and _world.floating_origin != null:
		var wp_e := _world.floating_origin.local_to_world(_player.global_position)
		var delta_e := Vector2(wp_e.x - secret_exit_world_pos.x, wp_e.z - secret_exit_world_pos.z)
		if delta_e.length() < 65.0 and delta_e.dot(secret_exit_outward_dir) > 12.0:
			trigger_mountain_escape_ending()

	if stage == ClimaxStage.APPROACH_BOWL or stage == ClimaxStage.CONSOLE_EXCHANGE:
		_rotor_phase += delta * 1.15
		if _rotor_player != null and _player != null:
			# Phantom circling acoustic pan overhead (echoing Helo 6B without a helicopter)
			_rotor_player.global_position = _player.global_position + Vector3(cos(_rotor_phase) * 20.0, 14.0, sin(_rotor_phase) * 20.0)
			var base_r := -11.0 if stage == ClimaxStage.CONSOLE_EXCHANGE else -16.0
			var wa := _world.world_audio if _world != null else null
			var r_occ := wa.sample_occlusion_to(_rotor_player.global_position) if wa != null else 0.0
			_rotor_player.attenuation_filter_cutoff_hz = lerpf(3800.0, 1050.0, r_occ)
			_rotor_player.volume_db = lerpf(_rotor_player.volume_db, base_r - r_occ * 6.5, delta * 1.5)

	if stage == ClimaxStage.CONSOLE_EXCHANGE:
		_beat_timer -= delta
		if _beat_timer <= 0.0:
			_beat_idx += 1
			_apply_next_beat()
	elif stage == ClimaxStage.BLACKOUT_SILENCE:
		_blackout_timer -= delta
		var frac: float = clampf(1.0 - (_blackout_timer / maxf(0.1, _ending_fade_dur)), 0.0, 1.0)
		_blackout_rect.color.a = frac * 0.96
		if _ending_cam != null and _ending_cam.current:
			_ending_cam.global_position = _ending_cam_start.lerp(_ending_cam_end, smoothstep(0.0, 1.0, frac))
			if _ending_cam.global_position.distance_squared_to(_ending_cam_look) > 0.04:
				_ending_cam.look_at(_ending_cam_look, Vector3.UP)
		if _blackout_timer <= 0.0:
			show_debrief_now()
	elif stage == ClimaxStage.PURGE_FADE:
		_blackout_timer -= delta
		var frac_p: float = clampf(1.0 - (_blackout_timer / maxf(0.1, _ending_fade_dur)), 0.0, 1.0)
		_blackout_rect.color.a = frac_p * 0.95
		if _ending_cam != null and _ending_cam.current:
			_ending_cam.global_position = _ending_cam_start.lerp(_ending_cam_end, smoothstep(0.0, 1.0, frac_p))
			if _ending_cam.global_position.distance_squared_to(_ending_cam_look) > 0.04:
				_ending_cam.look_at(_ending_cam_look, Vector3.UP)
		if _blackout_timer <= 0.0:
			show_purge_debrief_now()
	elif stage == ClimaxStage.ESCAPE_FADE:
		_blackout_timer -= delta
		var frac_e: float = clampf(1.0 - (_blackout_timer / maxf(0.1, _ending_fade_dur)), 0.0, 1.0)
		_blackout_rect.color.a = frac_e * 0.95
		if _ending_cam != null and _ending_cam.current:
			_ending_cam.global_position = _ending_cam_start.lerp(_ending_cam_end, smoothstep(0.0, 1.0, frac_e))
			if _ending_cam.global_position.distance_squared_to(_ending_cam_look) > 0.04:
				_ending_cam.look_at(_ending_cam_look, Vector3.UP)
		if _blackout_timer <= 0.0:
			show_escape_debrief_now()
