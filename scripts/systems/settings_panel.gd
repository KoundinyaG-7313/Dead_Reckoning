class_name SettingsPanel
extends VBoxContainer

## Unified Settings Panel shared by TitleScreen and PauseMenuOverlay.
## Covers Audio Buses, Display & Forward+ Quality, Controls & Key Remapping,
## and Accessibility & Survival/Horror Tuning.

signal status_message(msg: String, is_err: bool)
signal sfx_requested(tag: String, vol_db: float)
signal confirm_requested(title: String, body: String, confirm_text: String, on_confirm: Callable)

enum SubTab {
	AUDIO,
	DISPLAY,
	CONTROLS,
	ACCESSIBILITY,
}

var active_subtab: int = SubTab.AUDIO

var _subtab_btns: Array[Button] = []
var _pages: Array[Control] = []

# Audio value labels & mute buttons
var _audio_rows: Dictionary = {} # prop -> {"slider": HSlider, "val": Label, "mute": Button}

# Display controls
var _disp_mode_btn: Button
var _disp_res_btn: Button
var _disp_vsync_btn: Button
var _disp_qual_btn: Button

# Camera & Controls
var _cam_sens_lbl: Label
var _cam_invert_btn: Button
var _cam_fov_lbl: Label
var _cam_bob_lbl: Label
var _cam_persp_btn: Button
var _remap_btns: Dictionary = {} # action -> Button
var _listening_action: String = ""

# Accessibility & Survival
var _acc_scale_lbl: Label
var _acc_hc_btn: Button
var _acc_sub_btn: Button
var _acc_cue_btn: Button
var _acc_opac_lbl: Label
var _surv_cold_lbl: Label
var _surv_hunger_lbl: Label
var _surv_batt_lbl: Label
var _surv_flicker_lbl: Label
var _surv_dread_lbl: Label


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_build_ui()


func _ready() -> void:
	var gs := GameSettingsService.get_service()
	if not gs.settings_changed.is_connected(refresh_all):
		gs.settings_changed.connect(refresh_all)
	var ui_st := UISettingsState.get_state()
	if not ui_st.settings_changed.is_connected(refresh_all):
		ui_st.settings_changed.connect(refresh_all)
	var inp := InputRebindService.get_service()
	if not inp.bindings_changed.is_connected(refresh_controls_list):
		inp.bindings_changed.connect(refresh_controls_list)
	if not tree_exiting.is_connected(_on_exiting):
		tree_exiting.connect(_on_exiting)
	refresh_all()


func _on_exiting() -> void:
	var gs := GameSettingsService.get_service()
	if gs.settings_changed.is_connected(refresh_all):
		gs.settings_changed.disconnect(refresh_all)
	var ui_st := UISettingsState.get_state()
	if ui_st.settings_changed.is_connected(refresh_all):
		ui_st.settings_changed.disconnect(refresh_all)
	var inp := InputRebindService.get_service()
	if inp.bindings_changed.is_connected(refresh_controls_list):
		inp.bindings_changed.disconnect(refresh_controls_list)


func is_listening_for_key() -> bool:
	return _listening_action != ""


func handle_key_capture_input(event: InputEvent) -> bool:
	if _listening_action == "" or not (event is InputEventKey):
		return false
	var ek := event as InputEventKey
	if not ek.pressed or ek.echo:
		return false
	var kc := int(ek.keycode)
	if kc == KEY_ESCAPE:
		_listening_action = ""
		refresh_controls_list()
		sfx_requested.emit("ui_close", -6.0)
		status_message.emit("Key remapping cancelled.", false)
		return true
	_attempt_rebind(_listening_action, kc)
	return true


func select_subtab(idx: int, play_sfx: bool = true) -> void:
	_listening_action = ""
	active_subtab = clampi(idx, 0, SubTab.ACCESSIBILITY)
	if play_sfx:
		sfx_requested.emit("ui_tab", -6.0)
	for i in range(_subtab_btns.size()):
		DetourUITheme.style_tab_button(_subtab_btns[i], i == active_subtab)
	for i in range(_pages.size()):
		_pages[i].visible = (i == active_subtab)
	refresh_all()


func grab_initial_focus() -> void:
	if active_subtab < _subtab_btns.size():
		_subtab_btns[active_subtab].grab_focus()


func _build_ui() -> void:
	var tabs_row := HBoxContainer.new()
	tabs_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs_row.add_theme_constant_override("separation", 8)
	add_child(tabs_row)

	var names := ["AUDIO", "DISPLAY & GRAPHICS", "CONTROLS & CAMERA", "ACCESSIBILITY & SURVIVAL"]
	_subtab_btns.clear()
	for i in range(names.size()):
		var b := Button.new()
		b.text = names[i]
		b.focus_mode = Control.FOCUS_ALL
		var ti := i
		b.pressed.connect(func(): select_subtab(ti))
		tabs_row.add_child(b)
		_subtab_btns.append(b)
	for i in range(1, _subtab_btns.size()):
		_subtab_btns[i - 1].focus_neighbor_right = _subtab_btns[i - 1].get_path_to(_subtab_btns[i])
		_subtab_btns[i].focus_neighbor_left = _subtab_btns[i].get_path_to(_subtab_btns[i - 1])

	add_child(DetourUITheme.make_hairline(600.0, Color(0.55, 0.60, 0.65, 0.30)))

	var stack := MarginContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(stack)

	_pages.clear()
	_pages.append(_build_audio_page(stack))
	_pages.append(_build_display_page(stack))
	_pages.append(_build_controls_page(stack))
	_pages.append(_build_accessibility_page(stack))
	_hook_buttons_recursive(self)
	select_subtab(SubTab.AUDIO, false)


func _make_scroll_page(parent: Control) -> Array:
	var sc := ScrollContainer.new()
	sc.visible = false
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 9)
	sc.add_child(vb)
	return [sc, vb]


func _make_row(vb: VBoxContainer, label_txt: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)
	var lbl := Label.new()
	lbl.text = label_txt
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DetourUITheme.style_label(lbl, DetourUITheme.FONT_MONO, 12, DetourUITheme.C_SILVER)
	row.add_child(lbl)
	return row


func _make_stepper(vb: VBoxContainer, label_txt: String, on_dec: Callable, on_inc: Callable, val_width: float = 78.0) -> Label:
	var r := _make_row(vb, label_txt)
	var dec_b := Button.new(); dec_b.text = " - "; dec_b.custom_minimum_size = Vector2(32, 28)
	DetourUITheme.style_clean_button(dec_b, DetourUITheme.C_SILVER, 12)
	dec_b.pressed.connect(func():
		on_dec.call()
		sfx_requested.emit("ui_confirm", -6.0)
	)
	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(val_width, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(val_lbl, DetourUITheme.FONT_TECH, 13, DetourUITheme.C_BONE)
	var inc_b := Button.new(); inc_b.text = " + "; inc_b.custom_minimum_size = Vector2(32, 28)
	DetourUITheme.style_clean_button(inc_b, DetourUITheme.C_SILVER, 12)
	inc_b.pressed.connect(func():
		on_inc.call()
		sfx_requested.emit("ui_confirm", -6.0)
	)
	r.add_child(dec_b); r.add_child(val_lbl); r.add_child(inc_b)
	dec_b.focus_neighbor_right = dec_b.get_path_to(inc_b)
	inc_b.focus_neighbor_left = inc_b.get_path_to(dec_b)
	return val_lbl


func _build_audio_page(parent: Control) -> Control:
	var pair := _make_scroll_page(parent)
	var sc: ScrollContainer = pair[0]
	var vb: VBoxContainer = pair[1]
	var gs := GameSettingsService.get_service()

	var defs := [
		["vol_master", "mute_master", "MASTER VOLUME (ALL BUSES)"],
		["vol_dialogue", "mute_dialogue", "DIALOGUE & DISPATCH RADIO"],
		["vol_ambience", "mute_ambience", "FOREST AMBIENCE & WEATHER"],
		["vol_music", "mute_music", "ORIGINAL SCORE (MUSIC BUS)"],
		["vol_effects", "mute_effects", "WORLD SFX, FOOTSTEPS & UI"],
	]
	_audio_rows.clear()
	for d in defs:
		var vprop := String(d[0])
		var mprop := String(d[1])
		var row := _make_row(vb, String(d[2]))
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 100.0
		sl.step = 5.0
		sl.custom_minimum_size = Vector2(180, 24)
		sl.value_changed.connect(func(v: float):
			gs.set_value(vprop, v / 100.0, true, false)
		)
		var vlbl := Label.new()
		vlbl.custom_minimum_size = Vector2(54, 0)
		vlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		DetourUITheme.style_label(vlbl, DetourUITheme.FONT_TECH, 13, DetourUITheme.C_BONE)
		var mb := Button.new()
		mb.custom_minimum_size = Vector2(84, 28)
		mb.pressed.connect(func():
			var cur := bool(gs.get(mprop))
			gs.set_value(mprop, not cur, true, false)
			sfx_requested.emit("ui_confirm", -6.0)
		)
		row.add_child(sl); row.add_child(vlbl); row.add_child(mb)
		_audio_rows[vprop] = {"slider": sl, "val": vlbl, "mute": mb, "mute_prop": mprop}

	var rst := Button.new()
	rst.text = "RESET AUDIO LEVELS TO DEFAULTS"
	rst.custom_minimum_size = Vector2(0, 32)
	DetourUITheme.style_clean_button(rst, DetourUITheme.C_SILVER, 11)
	rst.pressed.connect(func():
		for d in defs:
			gs.set_value(String(d[1]), false, false, false)
		gs.set_value("vol_master", 0.90, false, false)
		gs.set_value("vol_dialogue", 0.95, false, false)
		gs.set_value("vol_ambience", 0.85, false, false)
		gs.set_value("vol_music", 0.80, false, false)
		gs.set_value("vol_effects", 0.90, true, false)
		sfx_requested.emit("ui_confirm", -4.0)
		status_message.emit("Audio mixer restored to defaults.", false)
	)
	vb.add_child(rst)
	return sc


func _build_display_page(parent: Control) -> Control:
	var pair := _make_scroll_page(parent)
	var sc: ScrollContainer = pair[0]
	var vb: VBoxContainer = pair[1]
	var gs := GameSettingsService.get_service()

	var r_dm := _make_row(vb, "DISPLAY MODE")
	_disp_mode_btn = Button.new(); _disp_mode_btn.custom_minimum_size = Vector2(210, 30)
	_disp_mode_btn.pressed.connect(func():
		var idx := GameSettingsService.DISPLAY_MODES.find(gs.display_mode)
		gs.set_value("display_mode", GameSettingsService.DISPLAY_MODES[(idx + 1) % GameSettingsService.DISPLAY_MODES.size()], true, false)
		sfx_requested.emit("ui_confirm", -6.0)
	)
	r_dm.add_child(_disp_mode_btn)

	var r_res := _make_row(vb, "WINDOWED RESOLUTION PRESET")
	_disp_res_btn = Button.new(); _disp_res_btn.custom_minimum_size = Vector2(210, 30)
	_disp_res_btn.pressed.connect(func():
		var cur_idx: int = 0
		for i in range(GameSettingsService.RESOLUTION_PRESETS.size()):
			if String(GameSettingsService.RESOLUTION_PRESETS[i]["id"]) == gs.resolution_id:
				cur_idx = i; break
		var nxt: Dictionary = GameSettingsService.RESOLUTION_PRESETS[(cur_idx + 1) % GameSettingsService.RESOLUTION_PRESETS.size()]
		gs.set_value("resolution_id", String(nxt["id"]), true, false)
		sfx_requested.emit("ui_confirm", -6.0)
	)
	r_res.add_child(_disp_res_btn)

	var r_vs := _make_row(vb, "VERTICAL SYNC (VSYNC)")
	_disp_vsync_btn = Button.new(); _disp_vsync_btn.custom_minimum_size = Vector2(140, 30)
	_disp_vsync_btn.pressed.connect(func():
		gs.set_value("vsync_enabled", not gs.vsync_enabled, true, true)
		sfx_requested.emit("ui_confirm", -6.0)
	)
	r_vs.add_child(_disp_vsync_btn)

	var r_gq := _make_row(vb, "FORWARD+ GRAPHICS PRESET (SDFGI · SSR · FOG)")
	_disp_qual_btn = Button.new(); _disp_qual_btn.custom_minimum_size = Vector2(180, 30)
	_disp_qual_btn.pressed.connect(func():
		var idx := GameSettingsService.QUALITY_PRESETS.find(gs.graphics_quality)
		gs.set_value("graphics_quality", GameSettingsService.QUALITY_PRESETS[(idx + 1) % GameSettingsService.QUALITY_PRESETS.size()], true, false)
		sfx_requested.emit("ui_confirm", -6.0)
		status_message.emit("Applied Forward+ '%s' preset." % gs.graphics_quality.to_upper(), false)
	)
	r_gq.add_child(_disp_qual_btn)

	var apply_btn := Button.new()
	apply_btn.text = "APPLY DISPLAY MODE & RESOLUTION NOW"
	apply_btn.custom_minimum_size = Vector2(0, 34)
	DetourUITheme.style_clean_button(apply_btn, DetourUITheme.C_FINE_GREEN, 12)
	apply_btn.pressed.connect(func():
		gs.apply_display_settings()
		gs.save_to_disk()
		sfx_requested.emit("ui_confirm", -4.0)
		status_message.emit("Display mode & resolution updated (%s · %s)." % [gs.display_mode.to_upper(), gs.resolution_id], false)
	)
	vb.add_child(apply_btn)
	return sc


func _build_controls_page(parent: Control) -> Control:
	var pair := _make_scroll_page(parent)
	var sc: ScrollContainer = pair[0]
	var vb: VBoxContainer = pair[1]
	var gs := GameSettingsService.get_service()

	var cam_hdr := Label.new(); cam_hdr.text = "MOUSE & CAMERA BEHAVIOR"
	DetourUITheme.style_label(cam_hdr, DetourUITheme.FONT_TECH, 12, DetourUITheme.C_CAUTION_AMBER)
	vb.add_child(cam_hdr)

	_cam_sens_lbl = _make_stepper(vb, "MOUSE LOOK SENSITIVITY",
		func(): gs.set_value("mouse_sensitivity_mult", gs.mouse_sensitivity_mult - 0.10, true, false),
		func(): gs.set_value("mouse_sensitivity_mult", gs.mouse_sensitivity_mult + 0.10, true, false)
	)
	var r_inv := _make_row(vb, "INVERT MOUSE Y-AXIS")
	_cam_invert_btn = Button.new(); _cam_invert_btn.custom_minimum_size = Vector2(120, 28)
	_cam_invert_btn.pressed.connect(func():
		gs.set_value("invert_y", not gs.invert_y, true, false)
		sfx_requested.emit("ui_confirm", -6.0)
	)
	r_inv.add_child(_cam_invert_btn)

	_cam_fov_lbl = _make_stepper(vb, "FIELD OF VIEW OFFSET (-10° to +15°)",
		func(): gs.set_value("fov_offset_deg", gs.fov_offset_deg - 2.0, true, false),
		func(): gs.set_value("fov_offset_deg", gs.fov_offset_deg + 2.0, true, false)
	)
	_cam_bob_lbl = _make_stepper(vb, "CAMERA MOTION / HEAD BOB SCALE",
		func(): gs.set_value("camera_bob_scale", gs.camera_bob_scale - 0.2, true, false),
		func(): gs.set_value("camera_bob_scale", gs.camera_bob_scale + 0.2, true, false)
	)
	var r_persp := _make_row(vb, "STARTING CAMERA PERSPECTIVE")
	_cam_persp_btn = Button.new(); _cam_persp_btn.custom_minimum_size = Vector2(170, 28)
	_cam_persp_btn.pressed.connect(func():
		var idx := GameSettingsService.PERSPECTIVE_MODES.find(gs.default_perspective)
		gs.set_value("default_perspective", GameSettingsService.PERSPECTIVE_MODES[(idx + 1) % GameSettingsService.PERSPECTIVE_MODES.size()], true, false)
		sfx_requested.emit("ui_confirm", -6.0)
	)
	r_persp.add_child(_cam_persp_btn)

	vb.add_child(DetourUITheme.make_hairline(520.0, Color(0.55, 0.60, 0.65, 0.25)))

	var kb_hdr := Label.new()
	kb_hdr.text = "KEYBINDINGS (SELECT ACTION THEN PRESS NEW KEY · F8 RESERVED)" if OS.is_debug_build() else "KEYBINDINGS (SELECT ACTION THEN PRESS NEW KEY)"
	DetourUITheme.style_label(kb_hdr, DetourUITheme.FONT_TECH, 12, DetourUITheme.C_CAUTION_AMBER)
	vb.add_child(kb_hdr)

	var svc := InputRebindService.get_service()
	_remap_btns.clear()
	for scope_pair in [["gameplay", "FIELD & SURVIVAL ACTIONS"], ["ui", "DIEGETIC SHEETS & TOOLS"]]:
		var scope_id := String(scope_pair[0])
		var sh := Label.new(); sh.text = String(scope_pair[1])
		DetourUITheme.style_label(sh, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_DIM)
		vb.add_child(sh)
		for act in svc.get_ordered_actions(scope_id):
			var act_name := String(act)
			var row := _make_row(vb, svc.get_action_label(act_name))
			var kb := Button.new()
			kb.custom_minimum_size = Vector2(150, 26)
			kb.pressed.connect(func():
				_listening_action = act_name
				refresh_controls_list()
				sfx_requested.emit("ui_click", -5.0)
				status_message.emit("Press a new key for '%s' (ESC cancels)..." % svc.get_action_label(act_name), false)
			)
			row.add_child(kb)
			_remap_btns[act_name] = kb

	var rst_kb := Button.new()
	rst_kb.text = "RESET ALL KEYBINDINGS TO DEFAULTS"
	rst_kb.custom_minimum_size = Vector2(0, 30)
	DetourUITheme.style_clean_button(rst_kb, DetourUITheme.C_CAUTION_AMBER, 11)
	rst_kb.pressed.connect(func():
		confirm_requested.emit(
			"RESET ALL KEYBINDINGS?",
			"Restore every gameplay and sheet shortcut to default 1998 field controls?",
			"RESET DEFAULTS",
			func():
				InputRebindService.get_service().reset_to_defaults(true)
				_listening_action = ""
				refresh_controls_list()
				status_message.emit("All keybindings reset to defaults.", false)
		)
	)
	vb.add_child(rst_kb)
	return sc


func _build_accessibility_page(parent: Control) -> Control:
	var pair := _make_scroll_page(parent)
	var sc: ScrollContainer = pair[0]
	var vb: VBoxContainer = pair[1]
	var ui_st := UISettingsState.get_state()
	var gs := GameSettingsService.get_service()

	var h1 := Label.new(); h1.text = "INTERFACE & CAPTION ACCESSIBILITY"
	DetourUITheme.style_label(h1, DetourUITheme.FONT_TECH, 12, DetourUITheme.C_CAUTION_AMBER)
	vb.add_child(h1)

	_acc_scale_lbl = _make_stepper(vb, "TEXT SIZE SCALE (0.85x – 1.30x)",
		func(): ui_st.set_text_scale(ui_st.text_scale - 0.05); ui_st.save_to_disk(),
		func(): ui_st.set_text_scale(ui_st.text_scale + 0.05); ui_st.save_to_disk()
	)
	var r_hc := _make_row(vb, "HIGH-CONTRAST BORDERS & TEXT")
	_acc_hc_btn = Button.new(); _acc_hc_btn.custom_minimum_size = Vector2(120, 28)
	_acc_hc_btn.pressed.connect(func(): ui_st.set_high_contrast(not ui_st.high_contrast); ui_st.save_to_disk(); sfx_requested.emit("ui_confirm", -6.0))
	r_hc.add_child(_acc_hc_btn)

	var r_sub := _make_row(vb, "SUBTITLES & RADIO CAPTIONS")
	_acc_sub_btn = Button.new(); _acc_sub_btn.custom_minimum_size = Vector2(120, 28)
	_acc_sub_btn.pressed.connect(func(): ui_st.set_subtitles_enabled(not ui_st.subtitles_enabled); ui_st.save_to_disk(); sfx_requested.emit("ui_confirm", -6.0))
	r_sub.add_child(_acc_sub_btn)

	var r_cue := _make_row(vb, "ENVIRONMENTAL SOUND CUE CAPTIONS ([SFX])")
	_acc_cue_btn = Button.new(); _acc_cue_btn.custom_minimum_size = Vector2(120, 28)
	_acc_cue_btn.pressed.connect(func(): ui_st.set_audio_cue_captions(not ui_st.audio_cue_captions); ui_st.save_to_disk(); sfx_requested.emit("ui_confirm", -6.0))
	r_cue.add_child(_acc_cue_btn)

	_acc_opac_lbl = _make_stepper(vb, "CAPTION BACKDROP OPACITY",
		func(): ui_st.set_subtitle_bg_opacity(ui_st.subtitle_bg_opacity - 0.08); ui_st.save_to_disk(),
		func(): ui_st.set_subtitle_bg_opacity(ui_st.subtitle_bg_opacity + 0.08); ui_st.save_to_disk()
	)

	vb.add_child(DetourUITheme.make_hairline(520.0, Color(0.55, 0.60, 0.65, 0.25)))
	var h2 := Label.new(); h2.text = "SURVIVAL & HORROR COMFORT TUNING"
	DetourUITheme.style_label(h2, DetourUITheme.FONT_TECH, 12, DetourUITheme.C_CAUTION_AMBER)
	vb.add_child(h2)

	_surv_cold_lbl = _make_stepper(vb, "HYPOTHERMIA & COLD DRAIN RATE",
		func(): gs.set_value("cold_drain_mult", gs.cold_drain_mult - 0.10, true, false),
		func(): gs.set_value("cold_drain_mult", gs.cold_drain_mult + 0.10, true, false)
	)
	_surv_hunger_lbl = _make_stepper(vb, "HUNGER & THIRST DRAIN RATE",
		func(): gs.set_value("hunger_thirst_mult", gs.hunger_thirst_mult - 0.10, true, false),
		func(): gs.set_value("hunger_thirst_mult", gs.hunger_thirst_mult + 0.10, true, false)
	)
	_surv_batt_lbl = _make_stepper(vb, "HALOGEN TORCH BATTERY DRAIN",
		func(): gs.set_value("battery_drain_mult", gs.battery_drain_mult - 0.10, true, false),
		func(): gs.set_value("battery_drain_mult", gs.battery_drain_mult + 0.10, true, false)
	)
	_surv_flicker_lbl = _make_stepper(vb, "LOW-BATTERY FLICKER INTENSITY (PHOTOSENSITIVE)",
		func(): gs.set_value("torch_flicker_scale", gs.torch_flicker_scale - 0.20, true, false),
		func(): gs.set_value("torch_flicker_scale", gs.torch_flicker_scale + 0.20, true, false)
	)
	_surv_dread_lbl = _make_stepper(vb, "THREAT HEARTBEAT & DREAD AUDIO",
		func(): gs.set_value("dread_audio_scale", gs.dread_audio_scale - 0.20, true, false),
		func(): gs.set_value("dread_audio_scale", gs.dread_audio_scale + 0.20, true, false)
	)

	var rst_acc := Button.new()
	rst_acc.text = "RESET ACCESSIBILITY & SURVIVAL TUNING TO STANDARD"
	rst_acc.custom_minimum_size = Vector2(0, 30)
	DetourUITheme.style_clean_button(rst_acc, DetourUITheme.C_SILVER, 11)
	rst_acc.pressed.connect(func():
		ui_st.from_dict({"text_scale": 1.0, "high_contrast": false, "subtitles_enabled": true, "audio_cue_captions": true, "subtitle_bg_opacity": 0.84})
		ui_st.save_to_disk()
		gs.set_value("cold_drain_mult", 1.0, false, false)
		gs.set_value("hunger_thirst_mult", 1.0, false, false)
		gs.set_value("battery_drain_mult", 1.0, false, false)
		gs.set_value("torch_flicker_scale", 1.0, false, false)
		gs.set_value("dread_audio_scale", 1.0, true, false)
		sfx_requested.emit("ui_confirm", -4.0)
		status_message.emit("Accessibility & survival tuning reset to standard.", false)
	)
	vb.add_child(rst_acc)
	return sc


func _attempt_rebind(action_name: String, keycode: int) -> void:
	var svc := InputRebindService.get_service()
	var res := svc.rebind_action(action_name, keycode, false)
	if bool(res.get("ok", false)):
		_listening_action = ""
		refresh_controls_list()
		sfx_requested.emit("ui_confirm", -4.0)
		status_message.emit("Bound '%s' to [%s]." % [svc.get_action_label(action_name), svc.get_action_key_label(action_name)], false)
		return
	var conflict_act := String(res.get("conflict", ""))
	if conflict_act != "":
		var act_lbl := svc.get_action_label(action_name)
		var conf_lbl := svc.get_action_label(conflict_act)
		var k_str := OS.get_keycode_string(keycode as Key).to_upper()
		_listening_action = ""
		refresh_controls_list()
		sfx_requested.emit("ui_error", -4.0)
		confirm_requested.emit(
			"KEY BINDING CONFLICT",
			"[%s] is already bound to '%s'. Swap keys between '%s' and '%s'?" % [k_str, conf_lbl, act_lbl, conf_lbl],
			"SWAP KEYS",
			func():
				var swap_res := svc.rebind_action(action_name, keycode, true)
				if bool(swap_res.get("ok", false)):
					refresh_controls_list()
					status_message.emit("Swapped '%s' <-> '%s'." % [act_lbl, conf_lbl], false)
		)
	else:
		_listening_action = ""
		refresh_controls_list()
		sfx_requested.emit("ui_error", -4.0)
		status_message.emit(String(res.get("reason", "Cannot bind that key.")), true)


func refresh_all() -> void:
	var gs := GameSettingsService.get_service()
	var ui_st := UISettingsState.get_state()

	for vprop in _audio_rows.keys():
		var r: Dictionary = _audio_rows[vprop]
		var lin: float = float(gs.get(String(vprop)))
		var sl := r["slider"] as HSlider
		sl.set_value_no_signal(roundf(lin * 100.0))
		(r["val"] as Label).text = "%d%%" % roundi(lin * 100.0)
		var muted := bool(gs.get(String(r["mute_prop"])))
		var mb := r["mute"] as Button
		mb.text = "MUTED" if muted else "ACTIVE"
		DetourUITheme.style_clean_button(mb, DetourUITheme.C_DANGER_RED if muted else DetourUITheme.C_FINE_GREEN, 11)

	if _disp_mode_btn != null:
		_disp_mode_btn.text = gs.display_mode.to_upper()
		DetourUITheme.style_clean_button(_disp_mode_btn, DetourUITheme.C_BONE, 11)
	if _disp_res_btn != null:
		_disp_res_btn.text = gs.resolution_id
		DetourUITheme.style_clean_button(_disp_res_btn, DetourUITheme.C_BONE, 11)
	if _disp_vsync_btn != null:
		_disp_vsync_btn.text = "ON" if gs.vsync_enabled else "OFF"
		DetourUITheme.style_clean_button(_disp_vsync_btn, DetourUITheme.C_FINE_GREEN if gs.vsync_enabled else DetourUITheme.C_SILVER, 11)
	if _disp_qual_btn != null:
		_disp_qual_btn.text = gs.graphics_quality.to_upper()
		DetourUITheme.style_clean_button(_disp_qual_btn, DetourUITheme.C_CAUTION_AMBER if gs.graphics_quality == "ultra" else DetourUITheme.C_BONE, 11)

	if _cam_sens_lbl != null: _cam_sens_lbl.text = "%.2fx" % gs.mouse_sensitivity_mult
	if _cam_invert_btn != null:
		_cam_invert_btn.text = "ON" if gs.invert_y else "OFF"
		DetourUITheme.style_clean_button(_cam_invert_btn, DetourUITheme.C_FINE_GREEN if gs.invert_y else DetourUITheme.C_SILVER, 11)
	if _cam_fov_lbl != null: _cam_fov_lbl.text = "%+.0f°" % gs.fov_offset_deg
	if _cam_bob_lbl != null: _cam_bob_lbl.text = "%d%%" % roundi(gs.camera_bob_scale * 100.0)
	if _cam_persp_btn != null:
		var plbl := "THIRD PERSON" if gs.default_perspective == "third_person" else ("FIRST PERSON" if gs.default_perspective == "first_person" else "REMEMBER")
		_cam_persp_btn.text = plbl
		DetourUITheme.style_clean_button(_cam_persp_btn, DetourUITheme.C_BONE, 11)

	if _acc_scale_lbl != null: _acc_scale_lbl.text = "%.2fx" % ui_st.text_scale
	if _acc_hc_btn != null:
		_acc_hc_btn.text = "ON" if ui_st.high_contrast else "OFF"
		DetourUITheme.style_clean_button(_acc_hc_btn, DetourUITheme.C_FINE_GREEN if ui_st.high_contrast else DetourUITheme.C_SILVER, 11)
	if _acc_sub_btn != null:
		_acc_sub_btn.text = "ON" if ui_st.subtitles_enabled else "OFF"
		DetourUITheme.style_clean_button(_acc_sub_btn, DetourUITheme.C_FINE_GREEN if ui_st.subtitles_enabled else DetourUITheme.C_SILVER, 11)
	if _acc_cue_btn != null:
		_acc_cue_btn.text = "ON" if ui_st.audio_cue_captions else "OFF"
		DetourUITheme.style_clean_button(_acc_cue_btn, DetourUITheme.C_FINE_GREEN if ui_st.audio_cue_captions else DetourUITheme.C_SILVER, 11)
	if _acc_opac_lbl != null: _acc_opac_lbl.text = "%d%%" % roundi(ui_st.subtitle_bg_opacity * 100.0)

	if _surv_cold_lbl != null: _surv_cold_lbl.text = "%.2fx" % gs.cold_drain_mult
	if _surv_hunger_lbl != null: _surv_hunger_lbl.text = "%.2fx" % gs.hunger_thirst_mult
	if _surv_batt_lbl != null: _surv_batt_lbl.text = "%.2fx" % gs.battery_drain_mult
	if _surv_flicker_lbl != null: _surv_flicker_lbl.text = "%d%%" % roundi(gs.torch_flicker_scale * 100.0)
	if _surv_dread_lbl != null: _surv_dread_lbl.text = "%d%%" % roundi(gs.dread_audio_scale * 100.0)

	refresh_controls_list()
	DetourUITheme.refresh_subtree_accessibility(self)
	for i in range(_subtab_btns.size()):
		DetourUITheme.style_tab_button(_subtab_btns[i], i == active_subtab)


func refresh_controls_list() -> void:
	var svc := InputRebindService.get_service()
	for act in _remap_btns.keys():
		var b: Button = _remap_btns[act] as Button
		if _listening_action == act:
			b.text = "PRESS KEY... (ESC)"
			DetourUITheme.style_clean_button(b, DetourUITheme.C_CAUTION_AMBER, 11)
		else:
			b.text = "[%s]" % svc.get_action_key_label(String(act))
			DetourUITheme.style_clean_button(b, DetourUITheme.C_BONE, 11)


func _hook_buttons_recursive(root_n: Node) -> void:
	var stack: Array[Node] = [root_n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Button:
			var b := cur as Button
			if not b.has_meta(&"_dt_sfx_hooked"):
				b.set_meta(&"_dt_sfx_hooked", true)
				b.mouse_entered.connect(func(): sfx_requested.emit("ui_hover", -12.0))
				b.focus_entered.connect(func(): sfx_requested.emit("ui_hover", -11.0))
				b.pressed.connect(func(): sfx_requested.emit("ui_click", -7.0))
		for ch in cur.get_children():
			stack.append(ch)
