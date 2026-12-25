class_name PauseMenuOverlay
extends CanvasLayer

## Field Pause Menu & Unified Session / Save Slots / Settings / Field Guide UI.
## Runs in PROCESS_MODE_ALWAYS, freezes simulation on [ESC], hides diegetic HUD prompts,
## integrates SaveSlotManager + shared SettingsPanel + Restart / Return to Title / Quit flows,
## and keeps DevPlaytestHarness (F8 freecam) cleanly separated.

enum Tab {
	SESSION,
	SAVES,
	SETTINGS,
	FIELD_GUIDE,
}

var is_open: bool = false
var active_tab: int = Tab.SESSION

var _world: CascadeWorldBuilder
var _prev_mouse_look_locked: bool = false

var _backdrop: ColorRect
var _safe_frame: Control
var _main_panel: PanelContainer
var _title_lbl: Label
var _clock_lbl: Label
var _tab_btns: Array[Button] = []
var _tab_pages: Array[Control] = []
var _status_panel: PanelContainer
var _status_lbl: Label

# Session tab widgets
var _session_info_lbl: Label
var _resume_btn: Button
var _quick_save_btn: Button
var _quick_load_btn: Button
var _sess_jump_btns: Array[Button] = []

# Save / Load tab widgets
var _slots_vb: VBoxContainer

# Shared Settings tab
var _settings_panel: SettingsPanel

# Field Guide & Credits tab
var _guide_rtl: RichTextLabel
var _credits_btn: Button
var _showing_credits: bool = false

# Shared Confirmation Modal
var _modal_backdrop: ColorRect
var _modal_panel: PanelContainer
var _modal_title_lbl: Label
var _modal_body_lbl: Label
var _modal_ok_btn: Button
var _modal_cancel_btn: Button
var _modal_cb: Callable
var _modal_restore_focus: Control = null


func setup(p_world: CascadeWorldBuilder) -> void:
	_world = p_world
	layer = 38
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputRebindService.ensure_actions()
	_build_ui()

	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_update_responsive_layout):
		vp.size_changed.connect(_update_responsive_layout)

	var st := UISettingsState.get_state()
	if not st.settings_changed.is_connected(apply_ui_accessibility):
		st.settings_changed.connect(apply_ui_accessibility)
	if not tree_exiting.is_connected(_on_exiting):
		tree_exiting.connect(_on_exiting)

	_update_responsive_layout()
	apply_ui_accessibility()
	_refresh_all_tabs()


func _on_exiting() -> void:
	var st := UISettingsState.get_state()
	if st.settings_changed.is_connected(apply_ui_accessibility):
		st.settings_changed.disconnect(apply_ui_accessibility)


func open_pause(open_it: bool, start_tab: int = -1) -> void:
	if is_open == open_it:
		if open_it and start_tab >= 0:
			select_tab(start_tab)
		return
	_close_modal(false)
	_set_status("")
	is_open = open_it
	if _backdrop != null:
		_backdrop.visible = is_open
	get_tree().paused = is_open

	if _world != null and _world.player != null:
		if is_open:
			_prev_mouse_look_locked = _world.player.mouse_look_locked
			_world.player.mouse_look_locked = true
		else:
			_world.player.mouse_look_locked = _prev_mouse_look_locked
	if _world != null and _world.diegetic_ui != null:
		var hud_sf := _world.diegetic_ui.get("_hud_safe_frame") as Control
		if hud_sf != null:
			hud_sf.visible = not is_open and (_world.diegetic_ui.active_sheet == DiegeticUIOverlays.ActiveSheet.NONE)

	if not DisplayServer.get_name().contains("headless") and not OS.has_environment("NO_MOUSE_CAPTURE"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if is_open else Input.MOUSE_MODE_CAPTURED

	if is_open:
		_play_sfx("ui_open", -5.0)
		select_tab(start_tab if start_tab >= 0 else Tab.SESSION, false)
	else:
		_play_sfx("ui_close", -5.0)


func toggle_pause() -> void:
	open_pause(not is_open)


func open_settings_subtab(subtab_idx: int) -> void:
	if not is_open:
		open_pause(true, Tab.SETTINGS)
	else:
		select_tab(Tab.SETTINGS)
	if _settings_panel != null:
		_settings_panel.select_subtab(subtab_idx, false)


func select_tab(tab_idx: int, play_sfx: bool = true) -> void:
	active_tab = clampi(tab_idx, 0, Tab.FIELD_GUIDE)
	if play_sfx:
		_play_sfx("ui_tab", -6.0)
	_refresh_all_tabs()
	for i in range(_tab_btns.size()):
		DetourUITheme.style_tab_button(_tab_btns[i], i == active_tab)
	for i in range(_tab_pages.size()):
		_tab_pages[i].visible = (i == active_tab)
	_grab_tab_initial_focus()


func _grab_tab_initial_focus() -> void:
	if not is_open or (_modal_backdrop != null and _modal_backdrop.visible):
		return
	match active_tab:
		Tab.SESSION:
			if _resume_btn != null:
				_resume_btn.grab_focus()
		Tab.SAVES:
			if active_tab < _tab_btns.size():
				_tab_btns[Tab.SAVES].grab_focus()
		Tab.SETTINGS:
			if _settings_panel != null:
				_settings_panel.grab_initial_focus()
		Tab.FIELD_GUIDE:
			if _credits_btn != null:
				_credits_btn.grab_focus()
			elif Tab.FIELD_GUIDE < _tab_btns.size():
				_tab_btns[Tab.FIELD_GUIDE].grab_focus()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ek: InputEventKey = event as InputEventKey
	if not ek.pressed or ek.echo:
		return

	if is_open and active_tab == Tab.SETTINGS and _settings_panel != null and _settings_panel.is_listening_for_key():
		if _settings_panel.handle_key_capture_input(ek):
			get_viewport().set_input_as_handled()
		return

	if _modal_backdrop != null and _modal_backdrop.visible:
		if ek.keycode == KEY_ESCAPE:
			_close_modal(true)
			get_viewport().set_input_as_handled()
		elif ek.keycode == KEY_LEFT or ek.keycode == KEY_A:
			if _modal_ok_btn != null:
				_modal_ok_btn.grab_focus()
			get_viewport().set_input_as_handled()
		elif ek.keycode == KEY_RIGHT or ek.keycode == KEY_D:
			if _modal_cancel_btn != null:
				_modal_cancel_btn.grab_focus()
			get_viewport().set_input_as_handled()
		return

	if ek.keycode == KEY_ESCAPE:
		if _world != null and _world.cold_open != null and _world.cold_open.is_active and not is_open:
			return
		if _world != null and _world.finale_director != null and _world.finale_director.stage in [
			FinaleDirector.ClimaxStage.BLACKOUT_SILENCE,
			FinaleDirector.ClimaxStage.ESCAPE_FADE,
			FinaleDirector.ClimaxStage.GAME_OVER,
			FinaleDirector.ClimaxStage.DEBRIEF_SHOWN,
		]:
			return
		if not is_open and _world != null and _world.diegetic_ui != null and _world.diegetic_ui.active_sheet != DiegeticUIOverlays.ActiveSheet.NONE:
			return
		if not is_open and _world != null and _world.dev_harness != null and _world.dev_harness.freecam_active:
			return
		toggle_pause()
		get_viewport().set_input_as_handled()
		return

	if not is_open:
		return

	if ek.keycode == KEY_Q:
		select_tab(posmod(active_tab - 1, 4))
		get_viewport().set_input_as_handled()
		return
	if ek.keycode == KEY_E:
		select_tab(posmod(active_tab + 1, 4))
		get_viewport().set_input_as_handled()
		return


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = DetourUITheme.C_VIGNETTE
	_backdrop.visible = false
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	_safe_frame = Control.new()
	_safe_frame.name = "PauseSafeFrame"
	_backdrop.add_child(_safe_frame)

	_main_panel = PanelContainer.new()
	_main_panel.anchor_left = 0.05; _main_panel.anchor_right = 0.95
	_main_panel.anchor_top = 0.05; _main_panel.anchor_bottom = 0.95
	_main_panel.clip_contents = true
	_main_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.03, 0.036, 0.044, 0.94), DetourUITheme.C_BORDER_SUBTLE, 24, 18))
	_safe_frame.add_child(_main_panel)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	_main_panel.add_child(root_vb)

	var top_row := HBoxContainer.new()
	root_vb.add_child(top_row)
	_title_lbl = Label.new()
	_title_lbl.text = "DEAD RECKONING · FIELD PAUSE"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DetourUITheme.style_label(_title_lbl, DetourUITheme.FONT_HEADER, 22, DetourUITheme.C_BONE)
	top_row.add_child(_title_lbl)

	_clock_lbl = Label.new()
	_clock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	DetourUITheme.style_label(_clock_lbl, DetourUITheme.FONT_TECH, 12, DetourUITheme.C_SILVER)
	top_row.add_child(_clock_lbl)

	var tab_row := HBoxContainer.new()
	tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_row.add_theme_constant_override("separation", 12)
	root_vb.add_child(tab_row)
	tab_row.add_child(DetourUITheme.make_key_prompt("keyboard_q_outline", "", 20.0))

	_tab_btns.clear()
	var tab_names := ["SESSION", "SAVE / LOAD", "SETTINGS", "FIELD GUIDE"]
	for ti in range(tab_names.size()):
		var tb := Button.new()
		tb.text = tab_names[ti]
		tb.focus_mode = Control.FOCUS_ALL
		var idx: int = ti
		tb.pressed.connect(func(): select_tab(idx))
		tab_row.add_child(tb)
		_tab_btns.append(tb)
	for ti in range(1, _tab_btns.size()):
		_tab_btns[ti - 1].focus_neighbor_right = _tab_btns[ti - 1].get_path_to(_tab_btns[ti])
		_tab_btns[ti].focus_neighbor_left = _tab_btns[ti].get_path_to(_tab_btns[ti - 1])
	tab_row.add_child(DetourUITheme.make_key_prompt("keyboard_e_outline", "", 20.0))

	root_vb.add_child(DetourUITheme.make_hairline(600.0, Color(0.55, 0.60, 0.65, 0.35)))

	var stack := MarginContainer.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vb.add_child(stack)

	_tab_pages.clear()
	_tab_pages.append(_build_session_page(stack))
	_tab_pages.append(_build_saves_page(stack))
	_tab_pages.append(_build_settings_page(stack))
	_tab_pages.append(_build_guide_page(stack))

	_status_panel = PanelContainer.new()
	_status_panel.visible = false
	_status_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.05, 0.06, 0.08, 0.92), DetourUITheme.C_CAUTION_AMBER, 14, 6))
	root_vb.add_child(_status_panel)
	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_status_lbl, DetourUITheme.FONT_MONO, 12, DetourUITheme.C_BONE)
	_status_panel.add_child(_status_lbl)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 14)
	root_vb.add_child(foot)
	foot.add_child(DetourUITheme.make_key_prompt("keyboard_q_outline", "", 18.0))
	foot.add_child(DetourUITheme.make_key_prompt("keyboard_e_outline", "Switch Tabs", 18.0, DetourUITheme.C_SILVER, 12))
	var esc_lbl := Label.new()
	esc_lbl.text = "[ESC] Resume"
	DetourUITheme.style_label(esc_lbl, DetourUITheme.FONT_MONO, 12, DetourUITheme.C_BONE)
	foot.add_child(esc_lbl)

	_build_modal()
	_hook_buttons(self)


func _build_session_page(parent: Control) -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	parent.add_child(vb)

	_session_info_lbl = Label.new()
	_session_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_session_info_lbl, DetourUITheme.FONT_TECH, 13, DetourUITheme.C_SILVER)
	vb.add_child(_session_info_lbl)

	_resume_btn = Button.new()
	_resume_btn.text = "RESUME FIELD EXPLORATION [ESC]"
	_resume_btn.custom_minimum_size = Vector2(0, 38)
	_resume_btn.focus_mode = Control.FOCUS_ALL
	DetourUITheme.style_clean_button(_resume_btn, DetourUITheme.C_FINE_GREEN, 13)
	_resume_btn.pressed.connect(func(): open_pause(false))
	vb.add_child(_resume_btn)

	var sl_row := HBoxContainer.new()
	sl_row.add_theme_constant_override("separation", 10)
	vb.add_child(sl_row)

	_quick_save_btn = Button.new()
	_quick_save_btn.text = "QUICK SAVE (AUTOSAVE)"
	_quick_save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quick_save_btn.custom_minimum_size = Vector2(0, 34)
	DetourUITheme.style_clean_button(_quick_save_btn, DetourUITheme.C_BONE, 12)
	_quick_save_btn.pressed.connect(_on_quick_save_pressed)
	sl_row.add_child(_quick_save_btn)

	_quick_load_btn = Button.new()
	_quick_load_btn.text = "LOAD LATEST SAVE"
	_quick_load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quick_load_btn.custom_minimum_size = Vector2(0, 34)
	DetourUITheme.style_clean_button(_quick_load_btn, DetourUITheme.C_CAUTION_AMBER, 12)
	_quick_load_btn.pressed.connect(_on_quick_load_pressed)
	sl_row.add_child(_quick_load_btn)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 10)
	vb.add_child(sub_row)
	_sess_jump_btns.clear()
	for pair in [
		["SAVE SLOTS", Tab.SAVES, -1],
		["SETTINGS & AUDIO", Tab.SETTINGS, SettingsPanel.SubTab.AUDIO],
		["ACCESSIBILITY", Tab.SETTINGS, SettingsPanel.SubTab.ACCESSIBILITY],
		["KEYBINDINGS", Tab.SETTINGS, SettingsPanel.SubTab.CONTROLS],
	]:
		var jb := Button.new()
		jb.text = String(pair[0])
		jb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		jb.custom_minimum_size = Vector2(0, 32)
		DetourUITheme.style_clean_button(jb, DetourUITheme.C_SILVER, 11)
		var t_id := int(pair[1])
		var s_id := int(pair[2])
		jb.pressed.connect(func():
			select_tab(t_id)
			if s_id >= 0 and _settings_panel != null:
				_settings_panel.select_subtab(s_id, false)
		)
		sub_row.add_child(jb)
		_sess_jump_btns.append(jb)

	var flow_row := HBoxContainer.new()
	flow_row.add_theme_constant_override("separation", 10)
	vb.add_child(flow_row)

	var restart_btn := Button.new()
	restart_btn.text = "RESTART AT KM 0"
	restart_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	restart_btn.custom_minimum_size = Vector2(0, 32)
	DetourUITheme.style_clean_button(restart_btn, DetourUITheme.C_CAUTION_AMBER, 11)
	restart_btn.pressed.connect(_on_restart_pressed)
	flow_row.add_child(restart_btn)

	var title_btn := Button.new()
	title_btn.text = "RETURN TO TITLE SCREEN"
	title_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_btn.custom_minimum_size = Vector2(0, 32)
	DetourUITheme.style_clean_button(title_btn, DetourUITheme.C_BONE, 11)
	title_btn.pressed.connect(_on_return_to_title_pressed)
	flow_row.add_child(title_btn)

	var quit_btn := Button.new()
	quit_btn.text = "QUIT TO DESKTOP"
	quit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit_btn.custom_minimum_size = Vector2(0, 32)
	DetourUITheme.style_clean_button(quit_btn, DetourUITheme.C_DANGER_RED, 11)
	quit_btn.pressed.connect(_on_quit_pressed)
	flow_row.add_child(quit_btn)

	var tip := Label.new()
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.text = "FIELD NOTE: Critical survival indicators remain diegetic. Open your Pack [TAB] for ECG vitals, condition warnings, clothing layers, and 3D gear inspection."
	DetourUITheme.style_label(tip, DetourUITheme.FONT_MONO, 12, DetourUITheme.C_DIM)
	vb.add_child(tip)

	_resume_btn.focus_neighbor_bottom = _resume_btn.get_path_to(_quick_save_btn)
	_quick_save_btn.focus_neighbor_top = _quick_save_btn.get_path_to(_resume_btn)
	_quick_load_btn.focus_neighbor_top = _quick_load_btn.get_path_to(_resume_btn)
	_quick_save_btn.focus_neighbor_right = _quick_save_btn.get_path_to(_quick_load_btn)
	_quick_load_btn.focus_neighbor_left = _quick_load_btn.get_path_to(_quick_save_btn)
	return vb


func _build_saves_page(parent: Control) -> Control:
	var sc := ScrollContainer.new()
	sc.visible = false
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)

	_slots_vb = VBoxContainer.new()
	_slots_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slots_vb.add_theme_constant_override("separation", 10)
	sc.add_child(_slots_vb)
	return sc


func _refresh_saves_tab() -> void:
	if _slots_vb == null:
		return
	for ch in _slots_vb.get_children():
		_slots_vb.remove_child(ch)
		ch.queue_free()

	var hdr := Label.new()
	hdr.text = "VERSIONED FIELD SAVE SLOTS (SCHEMA V%d · INCLUDES GEAR, VITALS, MAP MARKS & LOGBOOK)" % ChunkDeltaStore.SAVE_SCHEMA_VERSION
	DetourUITheme.style_label(hdr, DetourUITheme.FONT_TECH, 12, DetourUITheme.C_CAUTION_AMBER)
	_slots_vb.add_child(hdr)

	for info in SaveSlotManager.list_all_slots(true):
		var slot_id := String(info["slot_id"])
		var exists := bool(info["exists"])
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.05, 0.06, 0.08, 0.88), DetourUITheme.C_BORDER_SUBTLE, 14, 10))
		_slots_vb.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var text_vb := VBoxContainer.new()
		text_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text_vb)

		var t_lbl := Label.new()
		t_lbl.text = String(info["label"]) + ("" if exists else "  ·  [EMPTY]")
		DetourUITheme.style_label(t_lbl, DetourUITheme.FONT_TECH, 13, DetourUITheme.C_BONE if exists else DetourUITheme.C_DIM)
		text_vb.add_child(t_lbl)

		var meta_lbl := Label.new()
		if exists:
			meta_lbl.text = "%s · %s · %s  |  UTM (%.0f, %.0f)  |  Relays %d/3  |  %s" % [
				String(info["date_str"]),
				String(info["time_str"]),
				String(info["weather_str"]),
				float(info["utm_x"]),
				float(info["utm_z"]),
				int(info["relays_online"]),
				SaveSlotManager.format_playtime(float(info["playtime_sec"])),
			]
		else:
			meta_lbl.text = "No field log recorded in this slot."
		DetourUITheme.style_label(meta_lbl, DetourUITheme.FONT_MONO, 11, DetourUITheme.C_SILVER if exists else DetourUITheme.C_DIM)
		text_vb.add_child(meta_lbl)

		if slot_id != "legacy":
			var save_b := Button.new()
			save_b.text = "SAVE"
			save_b.custom_minimum_size = Vector2(78, 30)
			DetourUITheme.style_clean_button(save_b, DetourUITheme.C_FINE_GREEN, 11)
			save_b.pressed.connect(func():
				if exists:
					_show_modal("OVERWRITE %s?" % String(info["label"]), "Replace the saved expedition state in this slot with your current progress?", "OVERWRITE", func():
						_do_save_slot(slot_id)
					)
				else:
					_do_save_slot(slot_id)
			)
			row.add_child(save_b)

		var load_b := Button.new()
		load_b.text = "LOAD"
		load_b.custom_minimum_size = Vector2(78, 30)
		load_b.disabled = not exists
		DetourUITheme.style_clean_button(load_b, DetourUITheme.C_CAUTION_AMBER, 11)
		load_b.pressed.connect(func():
			_show_modal("LOAD %s?" % String(info["label"]), "Unsaved exploration progress since your last save will be replaced.", "LOAD SLOT", func():
				var res := SaveSlotManager.load_slot_into_world(slot_id, _world)
				if bool(res.get("ok", false)):
					_refresh_all_tabs()
					_set_status(String(res.get("message", "Loaded save.")), false)
				else:
					_play_sfx("ui_error", -4.0)
					_set_status(String(res.get("message", "Failed to load slot.")), true)
			)
		)
		row.add_child(load_b)

		if exists and slot_id != "legacy":
			var del_b := Button.new()
			del_b.text = "DELETE"
			del_b.custom_minimum_size = Vector2(78, 30)
			DetourUITheme.style_clean_button(del_b, DetourUITheme.C_DANGER_RED, 11)
			del_b.pressed.connect(func():
				_show_modal("DELETE %s?" % String(info["label"]), "Permanently remove this saved expedition file?", "DELETE", func():
					SaveSlotManager.delete_slot(slot_id)
					_refresh_all_tabs()
					_set_status("Deleted %s." % String(info["label"]), false)
				)
			)
			row.add_child(del_b)
	_hook_buttons(_slots_vb)


func _do_save_slot(slot_id: String) -> void:
	var res := SaveSlotManager.save_to_slot(slot_id, _world)
	if bool(res.get("ok", false)):
		_refresh_all_tabs()
		_play_sfx("ui_confirm", -4.0)
		_set_status(String(res.get("message", "Saved.")), false)
	else:
		_play_sfx("ui_error", -4.0)
		_set_status(String(res.get("message", "Save failed.")), true)


func _build_settings_page(parent: Control) -> Control:
	_settings_panel = SettingsPanel.new()
	_settings_panel.visible = false
	_settings_panel.sfx_requested.connect(func(tag: String, vol_db: float): _play_sfx(tag, vol_db))
	_settings_panel.status_message.connect(func(msg: String, is_err: bool): _set_status(msg, is_err))
	_settings_panel.confirm_requested.connect(func(title: String, body: String, ok_lbl: String, cb: Callable): _show_modal(title, body, ok_lbl, cb))
	parent.add_child(_settings_panel)
	return _settings_panel


func _build_guide_page(parent: Control) -> Control:
	var vb := VBoxContainer.new()
	vb.visible = false
	vb.add_theme_constant_override("separation", 8)
	parent.add_child(vb)

	var top_bar := HBoxContainer.new()
	vb.add_child(top_bar)
	var hdr := Label.new()
	hdr.text = "FORESTRY UNIT-4 REFERENCE & ASSET CREDITS"
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DetourUITheme.style_label(hdr, DetourUITheme.FONT_TECH, 12, DetourUITheme.C_CAUTION_AMBER)
	top_bar.add_child(hdr)

	_credits_btn = Button.new()
	_credits_btn.text = "VIEW CREDITS & LICENSES"
	_credits_btn.custom_minimum_size = Vector2(210, 28)
	DetourUITheme.style_clean_button(_credits_btn, DetourUITheme.C_BONE, 11)
	_credits_btn.pressed.connect(func():
		_showing_credits = not _showing_credits
		_sync_guide_or_credits_view()
	)
	top_bar.add_child(_credits_btn)

	_guide_rtl = RichTextLabel.new()
	_guide_rtl.bbcode_enabled = true
	_guide_rtl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_guide_rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DetourUITheme.style_rich_text(_guide_rtl, DetourUITheme.FONT_MONO, 13, DetourUITheme.C_BONE)
	vb.add_child(_guide_rtl)
	_sync_guide_or_credits_view()
	return vb


func _sync_guide_or_credits_view() -> void:
	if _guide_rtl == null:
		return
	if _showing_credits:
		if _credits_btn != null:
			_credits_btn.text = "BACK TO FIELD GUIDE"
		_guide_rtl.text = AssetLedgerParser.build_credits_bbcode()
	else:
		if _credits_btn != null:
			_credits_btn.text = "VIEW CREDITS & LICENSES"
		_guide_rtl.text = (
			"[b]DIEGETIC FIELD SURVIVAL REFERENCE · FORESTRY UNIT-4[/b]\n\n"
			+ "• [b]VITALS & TRAUMA:[/b] There are no permanent HUD meters. Open Inventory [TAB] to inspect the live ECG waveform, Condition %, Hunger/Thirst/Warmth, and active injuries. Listen for laboured breathing, shivers, coughing, and pulse.\n\n"
			+ "• [b]6V HALOGEN TORCH:[/b] Battery health shows in the beam itself — clean white at full charge, shifting amber below 40%, and flickering erratically below 20%.\n\n"
			+ "• [b]PACKS & TWO-HANDED RULE:[/b] Carrying your Duffel Bag occupies one hand and blocks unfolding the USGS Map [M]. Set it down [H] when plotting routes or scavenging heavy tools. Drop your Rucksack [G] for emergency sprint endurance.\n\n"
			+ "• [b]WATER SAFETY:[/b] Creek water and melted snowpack are untreated. Boil at a lit cabin stove or Pocket Camp Stove, pump-filter, or treat with Iodine Tablets before drinking.\n\n"
			+ "• [b]CLOTHING & EXPOSURE:[/b] Check gear Warmth, Windproof, Waterproof, and Wetness inside [TAB]. Wet garments lose warmth rapidly — dry near lit woodstoves and patch wear with Field Repair Kits.\n\n"
			+ "• [b]COMPASS & RELAYS:[/b] Geomagnetic fault veins deflect compass needles unpredictably. Power Relay generators with Diesel + Spark Plugs, throw the main breaker, and tune [R] (148.20–151.85 MHz, 50 kHz grid) to confirm carrier lock toward Station HF-01."
		)


func _build_modal() -> void:
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.008, 0.010, 0.014, 0.74)
	_modal_backdrop.visible = false
	_modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.add_child(_modal_backdrop)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.add_child(cc)

	_modal_panel = PanelContainer.new()
	_modal_panel.custom_minimum_size = Vector2(460, 0)
	_modal_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.035, 0.042, 0.052, 0.97), DetourUITheme.C_CAUTION_AMBER, 24, 20))
	cc.add_child(_modal_panel)

	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 12)
	_modal_panel.add_child(cvb)

	_modal_title_lbl = Label.new()
	_modal_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(_modal_title_lbl, DetourUITheme.FONT_HEADER, 20, DetourUITheme.C_CAUTION_AMBER)
	cvb.add_child(_modal_title_lbl)

	cvb.add_child(DetourUITheme.make_hairline(360.0, Color(0.94, 0.68, 0.22, 0.55)))

	_modal_body_lbl = Label.new()
	_modal_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal_body_lbl.custom_minimum_size = Vector2(400, 0)
	DetourUITheme.style_label(_modal_body_lbl, DetourUITheme.FONT_MONO, 13, DetourUITheme.C_BONE)
	cvb.add_child(_modal_body_lbl)

	var bhb := HBoxContainer.new()
	bhb.alignment = BoxContainer.ALIGNMENT_CENTER
	bhb.add_theme_constant_override("separation", 16)
	cvb.add_child(bhb)

	_modal_ok_btn = Button.new(); _modal_ok_btn.text = "CONFIRM"
	_modal_ok_btn.custom_minimum_size = Vector2(150, 34)
	_modal_ok_btn.focus_mode = Control.FOCUS_ALL
	_modal_ok_btn.set_meta(&"_dt_sfx_hooked", true)
	DetourUITheme.style_clean_button(_modal_ok_btn, DetourUITheme.C_CAUTION_AMBER, 12)
	_modal_ok_btn.pressed.connect(func():
		var cb := _modal_cb
		_close_modal(false)
		_play_sfx("ui_confirm", -3.0)
		if cb.is_valid():
			cb.call()
	)
	bhb.add_child(_modal_ok_btn)

	_modal_cancel_btn = Button.new(); _modal_cancel_btn.text = "CANCEL"
	_modal_cancel_btn.custom_minimum_size = Vector2(150, 34)
	_modal_cancel_btn.focus_mode = Control.FOCUS_ALL
	_modal_cancel_btn.set_meta(&"_dt_sfx_hooked", true)
	DetourUITheme.style_clean_button(_modal_cancel_btn, DetourUITheme.C_SILVER, 12)
	_modal_cancel_btn.pressed.connect(func(): _close_modal(true))
	bhb.add_child(_modal_cancel_btn)

	_modal_ok_btn.focus_neighbor_right = _modal_ok_btn.get_path_to(_modal_cancel_btn)
	_modal_cancel_btn.focus_neighbor_left = _modal_cancel_btn.get_path_to(_modal_ok_btn)


func _show_modal(title_txt: String, body_txt: String, ok_label: String, on_confirm: Callable) -> void:
	_modal_restore_focus = get_viewport().gui_get_focus_owner()
	_modal_title_lbl.text = title_txt
	_modal_body_lbl.text = body_txt
	_modal_ok_btn.text = ok_label
	_modal_cb = on_confirm
	_modal_backdrop.visible = true
	_modal_cancel_btn.grab_focus()


func _close_modal(play_cancel: bool) -> void:
	_modal_cb = Callable()
	if _modal_backdrop != null:
		_modal_backdrop.visible = false
	if play_cancel:
		_play_sfx("ui_close", -6.0)
	if is_instance_valid(_modal_restore_focus) and _modal_restore_focus.is_visible_in_tree():
		_modal_restore_focus.grab_focus()
	_modal_restore_focus = null


func _on_quick_save_pressed() -> void:
	if _world == null:
		return
	var res := SaveSlotManager.save_to_slot("autosave", _world)
	if bool(res.get("ok", false)):
		_refresh_all_tabs()
		_play_sfx("ui_confirm", -4.0)
		_set_status(String(res.get("message", "Saved.")), false)
	else:
		_play_sfx("ui_error", -4.0)
		_set_status(String(res.get("message", "Save failed.")), true)


func _on_quick_load_pressed() -> void:
	var latest := SaveSlotManager.get_most_recent_slot()
	if latest.is_empty():
		_play_sfx("ui_error", -4.0)
		_set_status("No compatible saved expedition found yet.", true)
		return
	var sid := String(latest["slot_id"])
	_show_modal(
		"LOAD %s?" % String(latest["label"]),
		"Replaces current unsaved exploration progress with your last saved field state.",
		"LOAD SAVE",
		func():
			var res := SaveSlotManager.load_slot_into_world(sid, _world)
			if bool(res.get("ok", false)):
				_refresh_all_tabs()
				_set_status(String(res.get("message", "Loaded save.")), false)
			else:
				_play_sfx("ui_error", -4.0)
				_set_status(String(res.get("message", "No compatible save found.")), true)
	)


func _on_restart_pressed() -> void:
	_show_modal(
		"RESTART EXPEDITION AT KM 0?",
		"Starts a fresh expedition from the Highway 9 crash site. Unsaved progress in the current session will be lost.",
		"RESTART RUN",
		func():
			var cur_seed: int = _world.world_seed if _world != null else 4041994
			SaveSlotManager.pending_launch = {"mode": "new", "seed": cur_seed, "skip_cold_open": false}
			get_tree().paused = false
			get_tree().change_scene_to_file("res://scenes/CascadeWorld.tscn")
	)


func _on_return_to_title_pressed() -> void:
	_show_modal(
		"RETURN TO TITLE SCREEN?",
		"Exits the Cascade basin back to the Title Screen. Save first if you wish to keep current progress.",
		"RETURN TO TITLE",
		func():
			get_tree().paused = false
			if not DisplayServer.get_name().contains("headless") and not OS.has_environment("NO_MOUSE_CAPTURE"):
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			get_tree().change_scene_to_file("res://scenes/TitleMenu.tscn")
	)


func _on_quit_pressed() -> void:
	_show_modal(
		"QUIT TO DESKTOP?",
		"Any unsaved field progress since your last save will be lost.",
		"QUIT GAME",
		func():
			get_tree().paused = false
			get_tree().quit()
	)


func _refresh_all_tabs() -> void:
	if _clock_lbl != null and _world != null and _world.clock_weather != null:
		_clock_lbl.text = "%s · %s · %s" % [
			_world.clock_weather.get_date_string(),
			_world.clock_weather.get_time_string(),
			_world.clock_weather.get_weather_string(),
		]
	if _session_info_lbl != null and _world != null:
		var relays: int = _world.delta_store.get_activated_tower_count() if _world.delta_store != null else 0
		var wp: Vector3 = _world.get_player_world_position()
		_session_info_lbl.text = "UNIT: FORESTRY UNIT-4  |  UTM GRID: (%.0f, %.0f)  |  RELAYS: %d / 3  |  TIME: %s" % [
			wp.x, wp.z, relays, SaveSlotManager.format_playtime(_world.session_playtime_sec)
		]
	_refresh_saves_tab()
	if _settings_panel != null:
		_settings_panel.refresh_all()


func _set_status(msg: String, is_err: bool = false) -> void:
	if _status_panel == null or _status_lbl == null:
		return
	if msg == "":
		_status_panel.visible = false
		return
	_status_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.05, 0.03, 0.03, 0.94) if is_err else Color(0.04, 0.05, 0.06, 0.92), DetourUITheme.C_DANGER_RED if is_err else DetourUITheme.C_FINE_GREEN, 14, 6))
	_status_lbl.text = msg
	_status_lbl.add_theme_color_override("font_color", DetourUITheme.resolve_text_color(DetourUITheme.C_CAUTION_AMBER if is_err else DetourUITheme.C_BONE))
	_status_panel.visible = true


func _update_responsive_layout() -> void:
	if _safe_frame == null:
		return
	var vp := get_viewport()
	var vp_size: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1600.0, 900.0)
	if vp_size.x < 100.0 or vp_size.y < 100.0:
		vp_size = Vector2(1600.0, 900.0)
	var safe: Rect2 = DetourUITheme.compute_safe_sheet_rect(vp_size, 1220.0, 24.0, 16.0)
	_safe_frame.position = safe.position
	_safe_frame.size = safe.size


func apply_ui_accessibility() -> void:
	var hc: bool = UISettingsState.is_high_contrast()
	if _backdrop != null:
		_backdrop.color = Color(0.01, 0.012, 0.016, 0.90) if hc else DetourUITheme.C_VIGNETTE
	if _main_panel != null:
		_main_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.03, 0.036, 0.044, 0.94), DetourUITheme.C_BORDER_SUBTLE, 24, 18))
	if _modal_panel != null:
		_modal_panel.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.035, 0.042, 0.052, 0.97), DetourUITheme.C_CAUTION_AMBER, 24, 20))
	if _settings_panel != null:
		_settings_panel.refresh_all()
	DetourUITheme.refresh_subtree_accessibility(self)
	for i in range(_tab_btns.size()):
		DetourUITheme.style_tab_button(_tab_btns[i], i == active_tab)


func _hook_buttons(root_n: Node) -> void:
	var stack: Array[Node] = [root_n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Button:
			var b := cur as Button
			if not b.has_meta(&"_dt_sfx_hooked"):
				b.set_meta(&"_dt_sfx_hooked", true)
				b.mouse_entered.connect(func(): _play_sfx("ui_hover", -12.0))
				b.focus_entered.connect(func(): _play_sfx("ui_hover", -11.0))
				b.pressed.connect(func(): _play_sfx("ui_click", -7.0))
		for ch in cur.get_children():
			stack.append(ch)


func _play_sfx(tag: String, vol_db: float = -4.0) -> void:
	if _world != null and _world.world_audio != null:
		_world.world_audio.play_ui_sfx(tag, vol_db)
