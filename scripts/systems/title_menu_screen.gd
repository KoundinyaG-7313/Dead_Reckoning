class_name TitleMenuScreen
extends Node3D

## Main Title Screen, Continue / New Deployment / Load Slots / Unified Settings / Credits.
## Renders an atmospheric 1998 Cascade rainstorm night vignette with live ember flare beacon,
## plays sourced CC0 UI & Ambience audio, and launches cleanly into CascadeWorld.tscn.

enum RightPage {
	BRIEFING,
	NEW_GAME,
	LOAD_GAME,
	SETTINGS,
	CREDITS,
}

var active_page: int = RightPage.BRIEFING

var _beacon_light: OmniLight3D
var _ui_player: AudioStreamPlayer
var _amb_player: AudioStreamPlayer
var _ui_banks: Dictionary = {}
var _elapsed: float = 0.0

var _ui_layer: CanvasLayer
var _safe_frame: Control
var _continue_btn: Button
var _new_game_btn: Button
var _load_game_btn: Button
var _settings_btn: Button
var _credits_btn: Button
var _quit_btn: Button
var _continue_meta_lbl: Label

var _right_panel: PanelContainer
var _right_title_lbl: Label
var _right_pages: Array[Control] = []
var _status_lbl: Label

# New Deployment controls
var _seed_edit: LineEdit
var _skip_cold_open_chk: CheckButton
var _preset_btn: Button
var _selected_preset: String = "standard"

# Load & Settings & Credits containers
var _slots_vb: VBoxContainer
var _settings_panel: SettingsPanel
var _credits_rtl: RichTextLabel

# Confirm modal
var _modal_backdrop: ColorRect
var _modal_title_lbl: Label
var _modal_body_lbl: Label
var _modal_ok_btn: Button
var _modal_cancel_btn: Button
var _modal_cb: Callable

# Boot content advisory splash
var _advisory_layer: Control
var _advisory_timer: float = 3.4
var _advisory_active: bool = false


func _ready() -> void:
	get_tree().paused = false
	InputRebindService.ensure_actions()
	var gs := GameSettingsService.get_service()
	gs.apply_audio_settings()
	UISettingsState.get_state()

	if not DisplayServer.get_name().contains("headless") and not OS.has_environment("NO_MOUSE_CAPTURE"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if OS.has_environment("SKIP_TITLE"):
		call_deferred("_launch_world_direct")
		return

	_build_3d_backdrop()
	_load_title_audio()
	_build_ui()

	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_update_responsive_layout):
		vp.size_changed.connect(_update_responsive_layout)
	var ui_st := UISettingsState.get_state()
	if not ui_st.settings_changed.is_connected(_apply_accessibility):
		ui_st.settings_changed.connect(_apply_accessibility)
	if not tree_exiting.is_connected(_on_exiting):
		tree_exiting.connect(_on_exiting)

	_update_responsive_layout()
	_apply_accessibility()
	_refresh_continue_state()
	if not OS.has_environment("SKIP_ADVISORY") and not DisplayServer.get_name().contains("headless"):
		_build_content_advisory()


func _on_exiting() -> void:
	var ui_st := UISettingsState.get_state()
	if ui_st.settings_changed.is_connected(_apply_accessibility):
		ui_st.settings_changed.disconnect(_apply_accessibility)


func _launch_world_direct() -> void:
	get_tree().change_scene_to_file("res://scenes/CascadeWorld.tscn")


func _process(delta: float) -> void:
	_elapsed += delta
	if _beacon_light != null and is_instance_valid(_beacon_light):
		var pulse := 0.82 + 0.18 * sin(_elapsed * 7.3) * cos(_elapsed * 13.1)
		_beacon_light.light_energy = 3.2 * pulse
	if _advisory_active and _advisory_layer != null:
		_advisory_timer -= delta
		if _advisory_timer < 0.7:
			_advisory_layer.modulate.a = clampf(_advisory_timer / 0.7, 0.0, 1.0)
		if _advisory_timer <= 0.0:
			dismiss_advisory()


func dismiss_advisory() -> void:
	_advisory_active = false
	if _advisory_layer != null and is_instance_valid(_advisory_layer):
		_advisory_layer.visible = false
		_advisory_layer.queue_free()
		_advisory_layer = null


func _build_content_advisory() -> void:
	_advisory_active = true
	_advisory_timer = 3.4
	var wrap := ColorRect.new()
	wrap.name = "ContentAdvisorySplash"
	wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.color = Color(0.012, 0.015, 0.020, 1.0)
	wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	wrap.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			dismiss_advisory()
	)
	_ui_layer.add_child(wrap)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.add_child(cc)

	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(680, 0)
	vb.add_theme_constant_override("separation", 14)
	cc.add_child(vb)

	var tag := Label.new()
	tag.text = "CONTENT & ACCESSIBILITY ADVISORY"
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(tag, DetourUITheme.FONT_HEADER, 22, DetourUITheme.C_CAUTION_AMBER)
	vb.add_child(tag)

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.text = (
		"Dead Reckoning contains atmospheric psychological horror, flickering flashlight effects, sudden radio static, "
		+ "and depictions of backcountry injury and deceased personnel.\n\n"
		+ "Headphones recommended. Photosensitivity (torch flicker), dread audio intensity, subtitles, text size, "
		+ "high-contrast mode, and survival tuning can all be adjusted inside Settings."
	)
	DetourUITheme.style_label(body, DetourUITheme.FONT_MONO, 13, DetourUITheme.C_BONE)
	vb.add_child(body)

	var hint := Label.new()
	hint.text = "PRESS ANY KEY OR CLICK TO CONTINUE"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(hint, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_SILVER)
	vb.add_child(hint)
	_advisory_layer = wrap


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ek := event as InputEventKey
	if not ek.pressed or ek.echo:
		return
	if _advisory_active:
		dismiss_advisory()
		get_viewport().set_input_as_handled()
		return
	if active_page == RightPage.SETTINGS and _settings_panel != null and _settings_panel.is_listening_for_key():
		if _settings_panel.handle_key_capture_input(ek):
			get_viewport().set_input_as_handled()
		return
	if _modal_backdrop != null and _modal_backdrop.visible and ek.keycode == KEY_ESCAPE:
		_close_modal(true)
		get_viewport().set_input_as_handled()


func _build_3d_backdrop() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.010, 0.015, 0.022)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.06, 0.09, 0.13)
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.042
	env.fog_light_color = Color(0.05, 0.08, 0.12)
	var we := WorldEnvironment.new()
	we.name = "TitleAtmosphere"
	we.environment = env
	add_child(we)

	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(-1.4, 1.45, 5.2)
	cam.look_at(Vector3(0.8, 1.3, -8.0), Vector3.UP)

	var ground := MeshInstance3D.new()
	var pl := PlaneMesh.new(); pl.size = Vector2(80.0, 80.0)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.035, 0.042, 0.038)
	gmat.roughness = 0.28
	ground.mesh = pl
	ground.material_override = gmat
	add_child(ground)

	# Silhouette pine tree clusters using real sourced CC0 fir mesh if available
	if not DisplayServer.get_name().contains("headless") and ResourceLoader.exists("res://assets/models/trees_hd/pnw_fir_01.res"):
		var fir_mesh := ResourceLoader.load("res://assets/models/trees_hd/pnw_fir_01.res") as Mesh
		if fir_mesh != null:
			for pos in [Vector3(-4.5, 0.0, -7.5), Vector3(3.8, 0.0, -8.5), Vector3(-1.2, 0.0, -13.0), Vector3(6.2, 0.0, -14.0), Vector3(-6.8, 0.0, -15.5)]:
				var mi := MeshInstance3D.new()
				mi.mesh = fir_mesh
				mi.position = pos
				mi.rotation.y = pos.x * 0.7
				add_child(mi)

	# Road flare / beacon glow on wet Highway 9 asphalt
	_beacon_light = OmniLight3D.new()
	_beacon_light.position = Vector3(1.6, 0.55, -2.6)
	_beacon_light.light_color = Color(0.98, 0.42, 0.16)
	_beacon_light.light_energy = 3.2
	_beacon_light.omni_range = 16.0
	add_child(_beacon_light)

	var rain := GPUParticles3D.new()
	rain.position = Vector3(0.0, 5.5, -2.5)
	rain.amount = 360
	rain.lifetime = 0.8
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(8.0, 1.0, 8.0)
	pm.direction = Vector3(0.08, -1.0, 0.04)
	pm.initial_velocity_min = 12.0
	pm.initial_velocity_max = 15.0
	rain.process_material = pm
	var bm := BoxMesh.new(); bm.size = Vector3(0.005, 0.22, 0.005)
	rain.draw_pass_1 = bm
	add_child(rain)


func _load_title_audio() -> void:
	_ui_player = AudioStreamPlayer.new()
	_ui_player.bus = &"UI" if AudioServer.get_bus_index("UI") >= 0 else &"Master"
	add_child(_ui_player)

	for tag in ["ui_hover", "ui_click", "ui_confirm", "ui_error", "ui_tab", "ui_open", "ui_close"]:
		var dir_p: String = "res://assets/audio/ui/" + String(tag)
		if DirAccess.dir_exists_absolute(dir_p):
			var da := DirAccess.open(dir_p)
			var list: Array[AudioStream] = []
			if da != null:
				da.list_dir_begin()
				var fn := da.get_next()
				while fn != "":
					if not fn.begins_with(".") and (fn.ends_with(".wav") or fn.ends_with(".ogg")) and not fn.ends_with(".import"):
						var st := ResourceLoader.load(dir_p + "/" + fn) as AudioStream
						if st != null:
							list.append(st)
					fn = da.get_next()
			if not list.is_empty():
				_ui_banks[tag] = list

	if not DisplayServer.get_name().contains("headless"):
		var rain_loop_p := "res://assets/audio/weather/rain_heavy_loop.ogg"
		if ResourceLoader.exists(rain_loop_p):
			var rs := ResourceLoader.load(rain_loop_p) as AudioStream
			if rs != null:
				_amb_player = AudioStreamPlayer.new()
				_amb_player.bus = &"Ambience" if AudioServer.get_bus_index("Ambience") >= 0 else &"Master"
				_amb_player.stream = rs
				_amb_player.volume_db = -14.0
				add_child(_amb_player)
				_amb_player.play()


func _play_ui_sfx(tag: String, vol_db: float = -5.0) -> void:
	if not is_inside_tree() or _ui_player == null or not _ui_player.is_inside_tree() or not _ui_banks.has(tag):
		return
	var arr: Array = _ui_banks[tag]
	if arr.is_empty():
		return
	_ui_player.stream = arr[randi() % arr.size()] as AudioStream
	_ui_player.volume_db = vol_db
	_ui_player.play()


func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 10
	add_child(_ui_layer)

	var grad := ColorRect.new()
	grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	grad.color = Color(0.012, 0.015, 0.020, 0.56)
	_ui_layer.add_child(grad)

	_safe_frame = Control.new()
	_safe_frame.name = "TitleSafeFrame"
	_ui_layer.add_child(_safe_frame)

	var main_hb := HBoxContainer.new()
	main_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_hb.add_theme_constant_override("separation", 22)
	_safe_frame.add_child(main_hb)

	# Left Dossier Nav Column
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(400, 0)
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.026, 0.032, 0.040, 0.92), DetourUITheme.C_BORDER_SUBTLE, 24, 22))
	main_hb.add_child(left_panel)

	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 10)
	left_panel.add_child(lvb)

	var brand := Label.new()
	brand.text = "DEAD RECKONING"
	DetourUITheme.style_label(brand, DetourUITheme.FONT_HEADER, 34, DetourUITheme.C_BONE)
	lvb.add_child(brand)

	var sub_b := Label.new()
	sub_b.text = "THE DETOUR · CASCADE EXCLUSION ZONE"
	DetourUITheme.style_label(sub_b, DetourUITheme.FONT_TECH, 12, DetourUITheme.C_CAUTION_AMBER)
	lvb.add_child(sub_b)

	var sub_d := Label.new()
	sub_d.text = "OCT 24, 1998 · SITE BLACKWOOD · SECTOR 04"
	DetourUITheme.style_label(sub_d, DetourUITheme.FONT_MONO, 11, DetourUITheme.C_SILVER)
	lvb.add_child(sub_d)

	lvb.add_child(DetourUITheme.make_hairline(300.0, Color(0.55, 0.60, 0.65, 0.35)))

	_continue_btn = Button.new()
	_continue_btn.text = "CONTINUE FIELD LOG"
	_continue_btn.custom_minimum_size = Vector2(0, 42)
	DetourUITheme.style_clean_button(_continue_btn, DetourUITheme.C_FINE_GREEN, 13)
	_continue_btn.pressed.connect(_on_continue_pressed)
	lvb.add_child(_continue_btn)

	_continue_meta_lbl = Label.new()
	_continue_meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_continue_meta_lbl, DetourUITheme.FONT_MONO, 11, DetourUITheme.C_SILVER)
	lvb.add_child(_continue_meta_lbl)

	_new_game_btn = _make_nav_btn(lvb, "NEW FIELD DEPLOYMENT", DetourUITheme.C_BONE, func(): _select_page(RightPage.NEW_GAME))
	_load_game_btn = _make_nav_btn(lvb, "LOAD FIELD LOG", DetourUITheme.C_BONE, func(): _select_page(RightPage.LOAD_GAME))
	_settings_btn = _make_nav_btn(lvb, "SETTINGS", DetourUITheme.C_BONE, func(): _select_page(RightPage.SETTINGS))
	_credits_btn = _make_nav_btn(lvb, "CREDITS & LICENSES", DetourUITheme.C_SILVER, func(): _select_page(RightPage.CREDITS))

	var sp := Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lvb.add_child(sp)

	_quit_btn = _make_nav_btn(lvb, "QUIT TO DESKTOP", DetourUITheme.C_DANGER_RED, _on_quit_pressed)

	# Right Content Panel
	_right_panel = PanelContainer.new()
	_right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_panel.clip_contents = true
	_right_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.026, 0.032, 0.040, 0.90), DetourUITheme.C_BORDER_SUBTLE, 24, 22))
	main_hb.add_child(_right_panel)

	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 10)
	_right_panel.add_child(rvb)

	_right_title_lbl = Label.new()
	DetourUITheme.style_label(_right_title_lbl, DetourUITheme.FONT_HEADER, 22, DetourUITheme.C_BONE)
	rvb.add_child(_right_title_lbl)
	rvb.add_child(DetourUITheme.make_hairline(600.0, Color(0.55, 0.60, 0.65, 0.35)))

	var stack := MarginContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rvb.add_child(stack)

	_right_pages.clear()
	_right_pages.append(_build_briefing_page(stack))
	_right_pages.append(_build_new_game_page(stack))
	_right_pages.append(_build_load_page(stack))
	_right_pages.append(_build_settings_page(stack))
	_right_pages.append(_build_credits_page(stack))

	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_status_lbl, DetourUITheme.FONT_MONO, 12, DetourUITheme.C_CAUTION_AMBER)
	rvb.add_child(_status_lbl)

	_build_modal()
	_hook_buttons(_ui_layer)
	_select_page(RightPage.BRIEFING, false)


func _make_nav_btn(parent: Control, label: String, accent: Color, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(0, 38)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	DetourUITheme.style_clean_button(b, accent, 12)
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


func _select_page(page_idx: int, play_sfx: bool = true) -> void:
	active_page = clampi(page_idx, 0, RightPage.CREDITS)
	if play_sfx:
		_play_ui_sfx("ui_tab", -6.0)
	var titles := [
		"DISPATCH SITUATION BRIEFING · HIGHWAY 9",
		"NEW FIELD DEPLOYMENT",
		"LOAD SAVED FIELD LOG",
		"FULL ENGINE & SURVIVAL SETTINGS",
		"CREDITS & CC0 ASSET ATTRIBUTION",
	]
	if _right_title_lbl != null:
		_right_title_lbl.text = titles[active_page]
	for i in range(_right_pages.size()):
		_right_pages[i].visible = (i == active_page)
	if active_page == RightPage.LOAD_GAME:
		_refresh_load_slots()
	elif active_page == RightPage.SETTINGS and _settings_panel != null:
		_settings_panel.refresh_all()
	elif active_page == RightPage.CREDITS and _credits_rtl != null:
		_credits_rtl.text = AssetLedgerParser.build_credits_bbcode()


func _build_briefing_page(parent: Control) -> Control:
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.visible = false
	DetourUITheme.style_rich_text(rtl, DetourUITheme.FONT_MONO, 13, DetourUITheme.C_BONE)
	rtl.text = (
		"[color=#f0ad38][b]INCIDENT LOG · SAT, OCT 24, 1998 — 17:42 PDT[/b][/color]\n"
		+ "Heavy rain rolling across Highway 9. Twelve days after Alder-Vane sealed Project Blackwood beneath Sector 04, Recon Squad HAMMER-1 crashed on the perimeter road when something pale crossed their headlights.\n\n"
		+ "• [b]OBJECTIVE:[/b] Survive hypothermia and dehydration across the 64 × 64 km Exclusion Zone, power three valley RF relay towers with Diesel and Spark Plugs, and follow 148.42 MHz routing north to USGS Station HF-01.\n\n"
		+ "• [b]NAVIGATION:[/b] Use your paper USGS 1:24,000 quad map [M], grease pencils, carved tree blazes, and lensatic compass [B] (mind geomagnetic fault anomalies).\n\n"
		+ "• [b]DIEGETIC INTERFACE:[/b] No passive health or warmth bars. Inspect vitals, clothing layers, wet conditions, and campcraft directly in your pack [TAB]."
	)
	parent.add_child(rtl)
	return rtl


func _build_new_game_page(parent: Control) -> Control:
	var vb := VBoxContainer.new()
	vb.visible = false
	vb.add_theme_constant_override("separation", 12)
	parent.add_child(vb)

	var s_row := HBoxContainer.new(); s_row.add_theme_constant_override("separation", 10); vb.add_child(s_row)
	var s_lbl := Label.new(); s_lbl.text = "CASCADE BASIN SEED:"; s_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DetourUITheme.style_label(s_lbl, DetourUITheme.FONT_MONO, 12, DetourUITheme.C_SILVER); s_row.add_child(s_lbl)
	_seed_edit = LineEdit.new(); _seed_edit.text = "4041994"; _seed_edit.custom_minimum_size = Vector2(150, 32)
	s_row.add_child(_seed_edit)
	var rnd_b := Button.new(); rnd_b.text = "RANDOMIZE"; rnd_b.custom_minimum_size = Vector2(110, 32)
	DetourUITheme.style_clean_button(rnd_b, DetourUITheme.C_SILVER, 11)
	rnd_b.pressed.connect(func(): _seed_edit.text = str(1000000 + (randi() % 8999999)))
	s_row.add_child(rnd_b)

	_skip_cold_open_chk = CheckButton.new()
	_skip_cold_open_chk.text = "SKIP CONVOY CRASH CINEMATIC (START OUTSIDE AT KM 0)"
	_skip_cold_open_chk.button_pressed = false
	vb.add_child(_skip_cold_open_chk)

	var p_row := HBoxContainer.new(); p_row.add_theme_constant_override("separation", 10); vb.add_child(p_row)
	var p_lbl := Label.new(); p_lbl.text = "SURVIVAL TUNING PRESET:"; p_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DetourUITheme.style_label(p_lbl, DetourUITheme.FONT_MONO, 12, DetourUITheme.C_SILVER); p_row.add_child(p_lbl)
	_preset_btn = Button.new(); _preset_btn.text = "STANDARD (1.00x)"; _preset_btn.custom_minimum_size = Vector2(210, 32)
	DetourUITheme.style_clean_button(_preset_btn, DetourUITheme.C_BONE, 11)
	_preset_btn.pressed.connect(func():
		var order := ["standard", "forgiving", "harsh"]
		_selected_preset = order[(order.find(_selected_preset) + 1) % order.size()]
		var gs := GameSettingsService.get_service()
		match _selected_preset:
			"forgiving":
				_preset_btn.text = "FORGIVING (0.70x)"
				gs.set_value("cold_drain_mult", 0.70, false, false)
				gs.set_value("hunger_thirst_mult", 0.70, false, false)
				gs.set_value("battery_drain_mult", 0.70, true, false)
			"harsh":
				_preset_btn.text = "HARSH WINTER (1.25x)"
				gs.set_value("cold_drain_mult", 1.25, false, false)
				gs.set_value("hunger_thirst_mult", 1.25, false, false)
				gs.set_value("battery_drain_mult", 1.25, true, false)
			_:
				_preset_btn.text = "STANDARD (1.00x)"
				gs.set_value("cold_drain_mult", 1.0, false, false)
				gs.set_value("hunger_thirst_mult", 1.0, false, false)
				gs.set_value("battery_drain_mult", 1.0, true, false)
	)
	p_row.add_child(_preset_btn)

	var go_btn := Button.new()
	go_btn.text = "BEGIN DEPLOYMENT · ENTER HIGHWAY 9"
	go_btn.custom_minimum_size = Vector2(0, 42)
	DetourUITheme.style_clean_button(go_btn, DetourUITheme.C_FINE_GREEN, 13)
	go_btn.pressed.connect(_on_start_new_game)
	vb.add_child(go_btn)
	return vb


func _build_load_page(parent: Control) -> Control:
	var sc := ScrollContainer.new()
	sc.visible = false
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)
	_slots_vb = VBoxContainer.new()
	_slots_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slots_vb.add_theme_constant_override("separation", 10)
	sc.add_child(_slots_vb)
	return sc


func _refresh_load_slots() -> void:
	if _slots_vb == null:
		return
	for ch in _slots_vb.get_children():
		_slots_vb.remove_child(ch)
		ch.queue_free()

	for info in SaveSlotManager.list_all_slots(true):
		var slot_id := String(info["slot_id"])
		var exists := bool(info["exists"])
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.05, 0.06, 0.08, 0.88), DetourUITheme.C_BORDER_SUBTLE, 14, 10))
		_slots_vb.add_child(card)
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); card.add_child(row)
		var tv := VBoxContainer.new(); tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(tv)

		var tl := Label.new(); tl.text = String(info["label"]) + ("" if exists else "  ·  [EMPTY]")
		DetourUITheme.style_label(tl, DetourUITheme.FONT_TECH, 13, DetourUITheme.C_BONE if exists else DetourUITheme.C_DIM); tv.add_child(tl)
		var ml := Label.new()
		ml.text = ("%s · %s · %s  |  UTM (%.0f, %.0f)  |  Relays %d/3  |  %s" % [String(info["date_str"]), String(info["time_str"]), String(info["weather_str"]), float(info["utm_x"]), float(info["utm_z"]), int(info["relays_online"]), SaveSlotManager.format_playtime(float(info["playtime_sec"]))]) if exists else "No field log saved in this slot."
		DetourUITheme.style_label(ml, DetourUITheme.FONT_MONO, 11, DetourUITheme.C_SILVER if exists else DetourUITheme.C_DIM); tv.add_child(ml)

		var lb := Button.new(); lb.text = "DEPLOY"; lb.custom_minimum_size = Vector2(96, 30); lb.disabled = not exists
		DetourUITheme.style_clean_button(lb, DetourUITheme.C_FINE_GREEN, 11)
		lb.pressed.connect(func():
			SaveSlotManager.pending_launch = {"mode": "load", "slot_id": slot_id, "seed": int(info["world_seed"]), "skip_cold_open": true}
			_play_ui_sfx("ui_confirm", -4.0)
			get_tree().change_scene_to_file("res://scenes/CascadeWorld.tscn")
		)
		row.add_child(lb)

		if exists and slot_id != "legacy":
			var db := Button.new(); db.text = "DELETE"; db.custom_minimum_size = Vector2(78, 30)
			DetourUITheme.style_clean_button(db, DetourUITheme.C_DANGER_RED, 11)
			db.pressed.connect(func():
				_show_modal("DELETE %s?" % String(info["label"]), "Permanently remove this saved expedition file?", "DELETE", func():
					SaveSlotManager.delete_slot(slot_id)
					_refresh_load_slots()
					_refresh_continue_state()
				)
			)
			row.add_child(db)
	_hook_buttons(_slots_vb)


func _build_settings_page(parent: Control) -> Control:
	_settings_panel = SettingsPanel.new()
	_settings_panel.visible = false
	_settings_panel.sfx_requested.connect(func(tag: String, vol_db: float): _play_ui_sfx(tag, vol_db))
	_settings_panel.status_message.connect(func(msg: String, _is_err: bool):
		if _status_lbl != null:
			_status_lbl.text = msg
	)
	_settings_panel.confirm_requested.connect(func(title: String, body: String, ok_lbl: String, cb: Callable): _show_modal(title, body, ok_lbl, cb))
	parent.add_child(_settings_panel)
	return _settings_panel


func _build_credits_page(parent: Control) -> Control:
	_credits_rtl = RichTextLabel.new()
	_credits_rtl.visible = false
	_credits_rtl.bbcode_enabled = true
	DetourUITheme.style_rich_text(_credits_rtl, DetourUITheme.FONT_MONO, 12, DetourUITheme.C_BONE)
	_credits_rtl.text = AssetLedgerParser.build_credits_bbcode()
	parent.add_child(_credits_rtl)
	return _credits_rtl


func _build_modal() -> void:
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.008, 0.010, 0.014, 0.76)
	_modal_backdrop.visible = false
	_modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_ui_layer.add_child(_modal_backdrop)

	var cc := CenterContainer.new(); cc.set_anchors_preset(Control.PRESET_FULL_RECT); _modal_backdrop.add_child(cc)
	var mp := PanelContainer.new(); mp.custom_minimum_size = Vector2(460, 0)
	mp.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.035, 0.042, 0.052, 0.97), DetourUITheme.C_CAUTION_AMBER, 24, 20))
	cc.add_child(mp)
	var cvb := VBoxContainer.new(); cvb.add_theme_constant_override("separation", 12); mp.add_child(cvb)
	_modal_title_lbl = Label.new(); _modal_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(_modal_title_lbl, DetourUITheme.FONT_HEADER, 20, DetourUITheme.C_CAUTION_AMBER); cvb.add_child(_modal_title_lbl)
	_modal_body_lbl = Label.new(); _modal_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _modal_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _modal_body_lbl.custom_minimum_size = Vector2(400, 0)
	DetourUITheme.style_label(_modal_body_lbl, DetourUITheme.FONT_MONO, 13, DetourUITheme.C_BONE); cvb.add_child(_modal_body_lbl)
	var bhb := HBoxContainer.new(); bhb.alignment = BoxContainer.ALIGNMENT_CENTER; bhb.add_theme_constant_override("separation", 16); cvb.add_child(bhb)
	_modal_ok_btn = Button.new(); _modal_ok_btn.custom_minimum_size = Vector2(140, 34)
	DetourUITheme.style_clean_button(_modal_ok_btn, DetourUITheme.C_CAUTION_AMBER, 12)
	_modal_ok_btn.pressed.connect(func():
		var cb := _modal_cb
		_close_modal(false)
		_play_ui_sfx("ui_confirm", -4.0)
		if cb.is_valid():
			cb.call()
	)
	bhb.add_child(_modal_ok_btn)
	_modal_cancel_btn = Button.new(); _modal_cancel_btn.text = "CANCEL"; _modal_cancel_btn.custom_minimum_size = Vector2(140, 34)
	DetourUITheme.style_clean_button(_modal_cancel_btn, DetourUITheme.C_SILVER, 12)
	_modal_cancel_btn.pressed.connect(func(): _close_modal(true))
	bhb.add_child(_modal_cancel_btn)


func _show_modal(title_txt: String, body_txt: String, ok_lbl: String, cb: Callable) -> void:
	_modal_title_lbl.text = title_txt
	_modal_body_lbl.text = body_txt
	_modal_ok_btn.text = ok_lbl
	_modal_cb = cb
	_modal_backdrop.visible = true
	_modal_cancel_btn.grab_focus()


func _close_modal(play_cancel: bool) -> void:
	_modal_cb = Callable()
	if _modal_backdrop != null:
		_modal_backdrop.visible = false
	if play_cancel:
		_play_ui_sfx("ui_close", -6.0)


func _refresh_continue_state() -> void:
	var latest := SaveSlotManager.get_most_recent_slot()
	var has_save := not latest.is_empty()
	if _continue_btn != null:
		_continue_btn.disabled = not has_save
		if has_save:
			_continue_btn.grab_focus()
		elif _new_game_btn != null:
			_new_game_btn.grab_focus()
	if _continue_meta_lbl != null:
		if has_save:
			_continue_meta_lbl.text = "%s · %s · %s · Relays %d/3" % [String(latest["label"]), String(latest["date_str"]), String(latest["time_str"]), int(latest["relays_online"])]
		else:
			_continue_meta_lbl.text = "No prior expedition save detected."


func _on_continue_pressed() -> void:
	var latest := SaveSlotManager.get_most_recent_slot()
	if latest.is_empty():
		return
	SaveSlotManager.pending_launch = {"mode": "continue", "slot_id": String(latest["slot_id"]), "seed": int(latest["world_seed"]), "skip_cold_open": true}
	_play_ui_sfx("ui_confirm", -4.0)
	get_tree().change_scene_to_file("res://scenes/CascadeWorld.tscn")


func _on_start_new_game() -> void:
	var raw_seed := _seed_edit.text.strip_edges() if _seed_edit != null else "4041994"
	var seed_val: int = int(raw_seed) if raw_seed.is_valid_int() else abs(raw_seed.hash())
	if seed_val == 0:
		seed_val = 4041994
	var skip_co := _skip_cold_open_chk.button_pressed if _skip_cold_open_chk != null else false
	SaveSlotManager.pending_launch = {"mode": "new", "seed": seed_val, "skip_cold_open": skip_co}
	_play_ui_sfx("ui_confirm", -4.0)
	get_tree().change_scene_to_file("res://scenes/CascadeWorld.tscn")


func _on_quit_pressed() -> void:
	_show_modal("QUIT DEAD RECKONING?", "Exit to desktop now?", "QUIT", func(): get_tree().quit())


func _update_responsive_layout() -> void:
	if _safe_frame == null:
		return
	var vp := get_viewport()
	var vp_size := vp.get_visible_rect().size if vp != null else Vector2(1600.0, 900.0)
	if vp_size.x < 100.0 or vp_size.y < 100.0:
		vp_size = Vector2(1600.0, 900.0)
	var safe := DetourUITheme.compute_safe_sheet_rect(vp_size, 1460.0, 28.0, 22.0)
	_safe_frame.position = safe.position
	_safe_frame.size = safe.size


func _apply_accessibility() -> void:
	if _ui_layer != null:
		DetourUITheme.refresh_subtree_accessibility(_ui_layer)
	if _settings_panel != null:
		_settings_panel.refresh_all()


func _hook_buttons(root_n: Node) -> void:
	var stack: Array[Node] = [root_n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Button:
			var b := cur as Button
			if not b.has_meta(&"_dt_sfx_hooked"):
				b.set_meta(&"_dt_sfx_hooked", true)
				b.mouse_entered.connect(func(): _play_ui_sfx("ui_hover", -12.0))
				b.focus_entered.connect(func(): _play_ui_sfx("ui_hover", -11.0))
				b.pressed.connect(func(): _play_ui_sfx("ui_click", -7.0))
		for ch in cur.get_children():
			stack.append(ch)
