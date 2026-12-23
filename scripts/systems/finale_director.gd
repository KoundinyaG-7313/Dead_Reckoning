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
	DEBRIEF_SHOWN,
}

const FINALE_BEATS: Array[Dictionary] = [
	{
		"dur": 5.8,
		"speaker": "STATION HF-01 · 148.42 MHz",
		"line": "*click* — \"North Switchback—\" [wet static pop] \"—relay horns one, two, three locked. Concrete bowl resonant.\""
	},
	{
		"dur": 6.2,
		"speaker": "STATION HF-01 · 148.42 MHz",
		"line": "*click* — \"No Yakima desk on this band since Monday 19:15. No air-rescue crystal. No helicopter inbound.\""
	},
	{
		"dur": 6.2,
		"speaker": "STATION HF-01 · 148.42 MHz",
		"line": "*click* — \"Thank you, Forestry Unit-4. Drop that heavy duffel... step down past the hatch bolts.\""
	},
	{
		"dur": 5.5,
		"speaker": "CARRIER · 148.42 MHz",
		"line": "*click* — [three slow taps across steel lattice — exact pitch of your own watch ticking] \"...Good luck.\""
	},
]

var stage: int = ClimaxStage.NONE
var finale_world_pos: Vector3 = Vector3.ZERO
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
				break

	_build_rotor_audio()
	_build_debrief_overlay()


func _build_rotor_audio() -> void:
	_rotor_player = AudioStreamPlayer3D.new()
	_rotor_player.name = "HF01PhantomRotor3D"
	_rotor_player.bus = &"Threats" if AudioServer.get_bus_index("Threats") >= 0 else &"Master"
	_rotor_player.unit_size = 18.0
	_rotor_player.max_distance = 80.0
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
	hdr.text = "INCIDENT FILE CLOSED · CASCADE DISTRICT 4 (OCT 1998)"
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
	if stage == ClimaxStage.CONSOLE_EXCHANGE or stage == ClimaxStage.BLACKOUT_SILENCE or stage == ClimaxStage.DEBRIEF_SHOWN:
		return false
	_begin_climax_sequence()
	return true


func inspect_hf01_hatch() -> void:
	if _delta_store == null:
		return
	_delta_store.finale_state["hf_hatch_inspected"] = true
	var msg := "Six heavy 1962 hex bolts lie in descending size order on damp concrete beside the steel hatch. Outer padlock remains snapped shut."
	if not _delta_store.discovered_clues.has("hf01_hatch_bolts"):
		_delta_store.discovered_clues["hf01_hatch_bolts"] = {
			"clue_key": "hf01_hatch_bolts",
			"title": "STATION HF-01 HATCH BOLTS",
			"pin_label": "UNBOLTED LOCKED HATCH",
			"category": "triangulation",
			"reveals_hf": true,
			"world_pos": [finale_world_pos.x, finale_world_pos.y, finale_world_pos.z],
		}
		if _clock != null:
			_delta_store.add_log_entry(_clock.get_date_string(), _clock.get_time_string(), _clock.get_weather_string(), "STATION HF-01 INSPECTION HATCH", msg)
	if _ui != null:
		_ui._show_toast(msg)


func _begin_climax_sequence() -> void:
	stage = ClimaxStage.CONSOLE_EXCHANGE
	_beat_idx = 0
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
	if _beat_idx >= FINALE_BEATS.size():
		_begin_blackout()
		return
	var b: Dictionary = FINALE_BEATS[_beat_idx]
	_beat_timer = float(b["dur"])
	if _radio_music != null:
		_radio_music.register_external_broadcast(148.42, String(b["speaker"]), String(b["line"]), _beat_timer, true)
	if _strain != null:
		_strain.add_strain(12.0)


func _begin_blackout() -> void:
	stage = ClimaxStage.BLACKOUT_SILENCE
	_blackout_timer = 3.2
	_blackout_layer.visible = true
	_debrief_panel.visible = false
	if _radio_music != null:
		_radio_music.clear_external_broadcast()
		_radio_music.set_music_override("ending")
	if _rotor_player != null:
		_rotor_player.stop()
	if _player != null:
		_player.flashlight_enabled = false
		_player.controls_locked = true


func show_debrief_now() -> void:
	stage = ClimaxStage.DEBRIEF_SHOWN
	_delta_store.finale_state["stage"] = "completed"
	_delta_store.finale_state["ending_id"] = "hf01_bell_rang"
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
	var hatch_txt := "YES (hex bolts photographed in descending order)" if bool(_delta_store.finale_state.get("hf_hatch_inspected", false)) else "NO"
	var ptime := SaveSlotManager.format_playtime(_world.session_playtime_sec if _world != null else 0.0)

	_debrief_rtl.text = (
		"[color=#f0ad38][b]STATUS:[/b] UNIT-4 UNACCOUNTED FOR — NO RECOVERY FLIGHT DISPATCHED[/color]\n\n"
		+ "[b]DEBRIEF RECORD[/b]\n"
		+ "• Days Logged in Basin: [b]%d[/b]  ·  Real Time: [b]%s[/b]\n"
		+ "• RF Relays Energized: [b]%d / 3[/b] (014° / 322° / 248°)\n"
		+ "• Field Clues Archived: [b]%d[/b]  ·  HF-01 Hatch Inspected: [b]%s[/b]\n"
		+ "• Off-Grid 148.42 MHz Transmissions Logged: [b]%d[/b]\n"
		+ "• Blight Contacts: [b]%d[/b]  ·  Treeline Sightings: [b]%d[/b]\n\n"
		+ "[i]Search note appended to District 4 file, Nov 02, 1998:[/i]\n"
		+ "Found three valley repeaters humming at idle with fresh diesel poured straight into dry housings. No aircraft entered the basin. At Station HF-01, Unit-4's halogen torch stood upright on the dead console desk beside an empty duffel strap and six bolts lined up neatly by size.\n\n"
		+ "Receiver dial remained locked at [b]148.42 MHz[/b]. Battery warm. Single click logged at 04:11."
	) % [days, ptime, relays, clues, hatch_txt, calls, b_hits, sightings]
	debrief_opened.emit()


func _physics_process(delta: float) -> void:
	if _delta_store == null:
		return

	# Subtle progressive fog/atmosphere oppression from relay_escalation_tier (1 -> 3)
	var tier: int = _delta_store.relay_escalation_tier
	if _env != null and _env.environment != null and tier > 0:
		var target_fog := _base_fog_density + float(tier) * 0.0014
		_env.environment.fog_density = lerpf(_env.environment.fog_density, maxf(_env.environment.fog_density, target_fog), delta * 0.25)

	if stage == ClimaxStage.NONE and tier >= 3 and _player != null and _world != null and _world.floating_origin != null:
		var wp := _world.floating_origin.local_to_world(_player.global_position)
		if Vector2(wp.x - finale_world_pos.x, wp.z - finale_world_pos.z).length() < 34.0:
			stage = ClimaxStage.APPROACH_BOWL
			if _rotor_player != null and _rotor_player.stream != null and not _rotor_player.playing:
				_rotor_player.volume_db = -14.0
				_rotor_player.play()
			if _ui != null:
				_ui._show_toast("Station HF-01 concrete bowl humming beneath your boots...")

	if stage == ClimaxStage.APPROACH_BOWL or stage == ClimaxStage.CONSOLE_EXCHANGE:
		_rotor_phase += delta * 1.15
		if _rotor_player != null and _player != null:
			# Phantom circling acoustic pan overhead (echoing Helo 6B without a helicopter)
			_rotor_player.global_position = _player.global_position + Vector3(cos(_rotor_phase) * 20.0, 14.0, sin(_rotor_phase) * 20.0)
			_rotor_player.volume_db = lerpf(_rotor_player.volume_db, -11.0 if stage == ClimaxStage.CONSOLE_EXCHANGE else -16.0, delta * 1.5)

	if stage == ClimaxStage.CONSOLE_EXCHANGE:
		_beat_timer -= delta
		if _beat_timer <= 0.0:
			_beat_idx += 1
			_apply_next_beat()
	elif stage == ClimaxStage.BLACKOUT_SILENCE:
		_blackout_timer -= delta
		_blackout_rect.color.a = clampf(1.0 - (_blackout_timer / 3.2), 0.0, 0.96)
		if _blackout_timer <= 0.0:
			show_debrief_now()
