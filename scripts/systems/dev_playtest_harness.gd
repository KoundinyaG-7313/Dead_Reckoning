class_name DevPlaytestHarness
extends CanvasLayer

## Minimal Phase 1 dev/playtest pause, quick-save/load, volume & sky/season tester overlay.
## Replaced by full menus and settings in Phase 6.

var is_open: bool = false

var _world: CascadeWorldBuilder
var _panel: PanelContainer
var _status_lbl: Label
var _feedback_lbl: Label
var _master_slider: HSlider
var _sfx_slider: HSlider


func setup(p_world: CascadeWorldBuilder) -> void:
	_world = p_world
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ek: InputEventKey = event as InputEventKey
	if not ek.pressed or ek.echo:
		return

	if ek.keycode == KEY_F1 or ek.keycode == KEY_P:
		toggle_menu()
		get_viewport().set_input_as_handled()
	elif ek.keycode == KEY_F5:
		quick_save()
		get_viewport().set_input_as_handled()
	elif ek.keycode == KEY_F9:
		quick_load()
		get_viewport().set_input_as_handled()


func toggle_menu() -> void:
	is_open = not is_open
	_panel.visible = is_open
	get_tree().paused = is_open
	if _world != null and _world.player != null:
		_world.player.mouse_look_locked = is_open
	if not DisplayServer.get_name().contains("headless") and not OS.has_environment("NO_MOUSE_CAPTURE"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if is_open else Input.MOUSE_MODE_CAPTURED
	if is_open:
		_refresh_status()


func quick_save() -> void:
	if _world == null or _world.delta_store == null or _world.player == null:
		return
	var wp: Vector3 = _world.get_player_world_position()
	_world.delta_store.capture_runtime_state(wp, _world.player.rotation.y, _world.inventory, _world.clock_weather)
	var err: Error = _world.delta_store.save_to_disk()
	var msg: String = "Quick-saved at (%.0f, %.0f)" % [wp.x, wp.z] if err == OK else "Save failed (err %d)" % err
	_set_feedback(msg)


func quick_load() -> void:
	if _world == null or _world.delta_store == null or _world.player == null:
		return
	if not _world.delta_store.load_from_disk():
		_set_feedback("No compatible 64km save found.")
		return

	var ps: Dictionary = _world.delta_store.player_state
	if ps.has("world_pos") and (ps["world_pos"] as Array).size() >= 3:
		var pa: Array = ps["world_pos"]
		_world.teleport_player_to_world(Vector2(float(pa[0]), float(pa[2])))
		_world.player.set_initial_heading(float(ps.get("yaw", 0.0)))

	if _world.inventory != null and not ps.is_empty():
		var inv: SurvivalInventory = _world.inventory
		inv.health = float(ps.get("health", inv.health))
		inv.hunger = float(ps.get("hunger", inv.hunger))
		inv.thirst = float(ps.get("thirst", inv.thirst))
		inv.energy = float(ps.get("energy", inv.energy))
		inv.warmth = float(ps.get("warmth", inv.warmth))
		inv.hours_awake = float(ps.get("hours_awake", inv.hours_awake))
		inv.flashlight_battery = float(ps.get("flashlight_battery", inv.flashlight_battery))
		inv.rations = int(ps.get("rations", inv.rations))
		inv.clean_water_liters = float(ps.get("clean_water_liters", inv.clean_water_liters))
		inv.raw_water_liters = float(ps.get("raw_water_liters", inv.raw_water_liters))
		inv.medkits = int(ps.get("medkits", inv.medkits))
		inv.batteries = int(ps.get("batteries", inv.batteries))
		inv.road_flares = int(ps.get("road_flares", inv.road_flares))
		inv.diesel_liters = float(ps.get("diesel_liters", inv.diesel_liters))
		inv.spark_plugs = int(ps.get("spark_plugs", inv.spark_plugs))
		inv.has_compass = bool(ps.get("has_compass", inv.has_compass))
		inv.has_rucksack = bool(ps.get("has_rucksack", inv.has_rucksack))
		inv.has_duffel = bool(ps.get("has_duffel", inv.has_duffel))
		inv.radio_freq_mhz = float(ps.get("radio_freq_mhz", inv.radio_freq_mhz))
		inv.vitals_changed.emit()

	var cs: Dictionary = _world.delta_store.clock_state
	if _world.clock_weather != null and not cs.is_empty():
		_world.clock_weather.day_index = int(cs.get("day_index", 0))
		_world.clock_weather.time_of_day_sec = float(cs.get("time_of_day_sec", 17.0 * 3600.0 + 42.0 * 60.0))
		_world.clock_weather.weather = int(cs.get("weather", WorldClockWeather.WeatherState.HEAVY_RAIN))
		_world.clock_weather.snow_cover = float(cs.get("snow_cover", 0.0))
		_apply_sky_now()

	if _world.interaction != null:
		_world.interaction._sync_all_active_landmarks()

	_set_feedback("Loaded saved world state.")
	_refresh_status()


func _apply_sky_now() -> void:
	if _world == null or _world.clock_weather == null:
		return
	var moon := _world.get_node_or_null("MoonlightKey") as DirectionalLight3D
	var rim := _world.get_node_or_null("CanopySkyRim") as DirectionalLight3D
	var env_n := _world.get_node_or_null("CascadeAtmosphere") as WorldEnvironment
	_world.clock_weather.advance(0.0, moon, rim, env_n, _world.rain_particles, _world.snow_particles)
	_refresh_status()


func _set_hour(hour_f: float) -> void:
	if _world == null or _world.clock_weather == null:
		return
	_world.clock_weather.time_of_day_sec = fposmod(hour_f, 24.0) * 3600.0
	_apply_sky_now()
	_set_feedback("Time set to %s" % _world.clock_weather.get_time_string())


func _jump_season(days_offset: int, label_name: String) -> void:
	if _world == null or _world.clock_weather == null:
		return
	var cur_h: float = _world.clock_weather.time_of_day_sec / 3600.0
	_world.clock_weather.set_date_offset_for_season(days_offset, cur_h, _world.clock_weather.weather)
	_apply_sky_now()
	_set_feedback("%s (%s)" % [label_name, _world.clock_weather.get_date_string()])


func _cycle_weather() -> void:
	if _world == null or _world.clock_weather == null:
		return
	var next_w: int = (_world.clock_weather.weather + 1) % 7
	var cur_h: float = _world.clock_weather.time_of_day_sec / 3600.0
	_world.clock_weather.set_date_offset_for_season(_world.clock_weather.day_index, cur_h, next_w)
	_apply_sky_now()
	_set_feedback("Weather: %s" % _world.clock_weather.get_weather_string())


func _refresh_status() -> void:
	if _status_lbl == null or _world == null:
		return
	var wp: Vector3 = _world.get_player_world_position()
	var ch: Vector2i = _world.floating_origin.world_to_chunk(wp) if _world.floating_origin != null else Vector2i.ZERO
	var dt: String = "--"
	var sky_meta: String = ""
	if _world.clock_weather != null:
		dt = "%s %s (%s)" % [_world.clock_weather.get_date_string(), _world.clock_weather.get_time_string(), _world.clock_weather.get_weather_string()]
		sky_meta = "\nSEASON: %s  |  MOON: %s" % [_world.clock_weather.get_season_name(), _world.clock_weather.get_moon_phase_name()]
	var relays: int = _world.delta_store.get_activated_tower_count() if _world.delta_store != null else 0
	var tier: int = _world.delta_store.get_relay_escalation_tier() if _world.delta_store != null else 0
	_status_lbl.text = "POS: %.0f, %.0f  |  CHUNK: %d, %d\nCLOCK: %s%s\nRELAYS: %d  |  ESCALATION TIER: %d" % [wp.x, wp.z, ch.x, ch.y, dt, sky_meta, relays, tier]


func _set_feedback(msg: String) -> void:
	if _feedback_lbl != null:
		_feedback_lbl.text = msg
	if _world != null and _world.diegetic_ui != null:
		_world.diegetic_ui._show_toast(msg)


func _on_master_vol_changed(val: float) -> void:
	AudioServer.set_bus_mute(0, val <= 0.01)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, val)))


func _on_sfx_vol_changed(val: float) -> void:
	for bname in ["Ambience", "Weather", "Footsteps", "WorldSFX"]:
		var idx: int = AudioServer.get_bus_index(bname)
		if idx >= 0:
			AudioServer.set_bus_mute(idx, val <= 0.01)
			AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.001, val)))


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5; _panel.anchor_right = 0.5
	_panel.anchor_top = 0.5; _panel.anchor_bottom = 0.5
	_panel.offset_left = -245; _panel.offset_right = 245
	_panel.offset_top = -255; _panel.offset_bottom = 255
	_panel.visible = false
	_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.03, 0.035, 0.042, 0.94), DetourUITheme.C_BORDER_SUBTLE, 22, 18))
	add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 9)
	_panel.add_child(vb)

	var hdr := Label.new()
	hdr.text = "PLAYTEST PAUSE  [P / F1]"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(hdr, DetourUITheme.FONT_HEADER, 18, DetourUITheme.C_BONE)
	vb.add_child(hdr)

	_status_lbl = Label.new()
	DetourUITheme.style_label(_status_lbl, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_SILVER)
	vb.add_child(_status_lbl)

	vb.add_child(DetourUITheme.make_hairline(430.0, Color(0.5, 0.55, 0.60, 0.35)))

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	vb.add_child(btn_row)

	var save_btn := Button.new()
	save_btn.text = "QUICK SAVE [F5]"
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DetourUITheme.style_clean_button(save_btn, DetourUITheme.C_FINE_GREEN, 12)
	save_btn.pressed.connect(quick_save)
	btn_row.add_child(save_btn)

	var load_btn := Button.new()
	load_btn.text = "QUICK LOAD [F9]"
	load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DetourUITheme.style_clean_button(load_btn, DetourUITheme.C_CAUTION_AMBER, 12)
	load_btn.pressed.connect(quick_load)
	btn_row.add_child(load_btn)

	# Sky / Time / Season Dev Tester
	var sky_lbl := Label.new()
	sky_lbl.text = "SKYBOX TESTER (TIME / SEASON / WEATHER)"
	DetourUITheme.style_label(sky_lbl, DetourUITheme.FONT_MONO, 11, DetourUITheme.C_SILVER)
	vb.add_child(sky_lbl)

	var time_row := HBoxContainer.new()
	time_row.add_theme_constant_override("separation", 6)
	vb.add_child(time_row)
	for pair in [["DAWN", 6.8], ["NOON", 12.2], ["DUSK", 17.6], ["NIGHT", 23.0]]:
		var b := Button.new()
		b.text = String(pair[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DetourUITheme.style_clean_button(b, DetourUITheme.C_SILVER, 11)
		var h_val: float = float(pair[1])
		b.pressed.connect(func(): _set_hour(h_val))
		time_row.add_child(b)

	var season_row := HBoxContainer.new()
	season_row.add_theme_constant_override("separation", 6)
	vb.add_child(season_row)
	for spair in [["OCT", 0], ["DEC", 58], ["APR", 175], ["JUL", 265]]:
		var sb := Button.new()
		sb.text = String(spair[0])
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DetourUITheme.style_clean_button(sb, DetourUITheme.C_SILVER, 11)
		var d_off: int = int(spair[1])
		var s_lbl_txt: String = String(spair[0])
		sb.pressed.connect(func(): _jump_season(d_off, s_lbl_txt))
		season_row.add_child(sb)

	var wx_btn := Button.new()
	wx_btn.text = "CYCLE WEATHER"
	DetourUITheme.style_clean_button(wx_btn, DetourUITheme.C_CAUTION_AMBER, 11)
	wx_btn.pressed.connect(_cycle_weather)
	vb.add_child(wx_btn)

	vb.add_child(DetourUITheme.make_hairline(430.0, Color(0.5, 0.55, 0.60, 0.25)))

	var m_lbl := Label.new()
	m_lbl.text = "MASTER VOLUME"
	DetourUITheme.style_label(m_lbl, DetourUITheme.FONT_MONO, 11, DetourUITheme.C_SILVER)
	vb.add_child(m_lbl)
	_master_slider = HSlider.new()
	_master_slider.min_value = 0.0; _master_slider.max_value = 1.0; _master_slider.step = 0.05; _master_slider.value = 1.0
	_master_slider.value_changed.connect(_on_master_vol_changed)
	vb.add_child(_master_slider)

	var s_lbl := Label.new()
	s_lbl.text = "WORLD / SFX VOLUME"
	DetourUITheme.style_label(s_lbl, DetourUITheme.FONT_MONO, 11, DetourUITheme.C_SILVER)
	vb.add_child(s_lbl)
	_sfx_slider = HSlider.new()
	_sfx_slider.min_value = 0.0; _sfx_slider.max_value = 1.0; _sfx_slider.step = 0.05; _sfx_slider.value = 1.0
	_sfx_slider.value_changed.connect(_on_sfx_vol_changed)
	vb.add_child(_sfx_slider)

	_feedback_lbl = Label.new()
	_feedback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(_feedback_lbl, DetourUITheme.FONT_MONO, 11, DetourUITheme.C_FINE_GREEN)
	vb.add_child(_feedback_lbl)

	var res_btn := Button.new()
	res_btn.text = "RESUME"
	DetourUITheme.style_clean_button(res_btn, DetourUITheme.C_BONE, 13)
	res_btn.pressed.connect(toggle_menu)
	vb.add_child(res_btn)