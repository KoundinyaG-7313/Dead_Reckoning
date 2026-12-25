class_name DiegeticUIManager
extends CanvasLayer

# Coordinates all diegetic HUD widgets, overlay sheets, dialogs, thumbnails, and focus navigation.
# Owns sheet visibility, dependency wiring, and signal routing without holding panel implementation logic.

enum ActiveSheet {
	NONE,
	BAG_INSPECT,
	USGS_MAP,
	LOGBOOK,
	RADIO_FACE,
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
var _radio_music_ref: RadioMusicSystem = null
var _strain_ref: MentalStrainSystem = null
var _threats_ref: ThreatsSystem = null

# Kept as compatibility alias for PauseMenuOverlay HUD visibility gating.
var _hud_safe_frame: Control
var _overlay_backdrop: ColorRect
var _sheets_safe_frame: Control
var _header_bar: HBoxContainer
var _tab_map_btn: Button
var _tab_inv_btn: Button
var _tab_files_btn: Button
var _tab_dots: Array[ColorRect] = []
var _clock_meta_lbl: Label

var _hud := UIGameplayHud.new()
var _hotbar := UIInventoryHotbar.new()
var _inv_view := UIInventoryView.new()
var _map_panel := UIMapPanel.new()
var _files_panel := UIFilesPanel.new()
var _radio_panel := UIRadioPanel.new()
var _inline_error := UIInlineErrorDialog.new()
var _confirm_dialog := UIConfirmationDialog.new()
var _thumb_studio: UIThumbnailStudio
var _hurt_rect: ColorRect
var _hurt_mat: ShaderMaterial
var _hurt_flash: float = 0.0
var _last_hp: float = 100.0
var _status_pill: PanelContainer
var _status_lbl: Label
var _status_pulse_t: float = 0.0
var _status_last_crit: int = -1
var _energy_bar_bg: ColorRect
var _energy_bar_fill: ColorRect
var _energy_alpha: float = 0.0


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
		_last_hp = _inventory.health
		_inventory.action_feedback.connect(_on_inventory_action_feedback)
		_inventory.clothing_changed.connect(func():
			if active_sheet == ActiveSheet.BAG_INSPECT:
				_inv_view.refresh()
		)
		_inventory.vitals_changed.connect(_on_vitals_changed)
		_inventory.equipped_changed.connect(_on_equipped_changed)
		_inventory.hotbar_changed.connect(_on_hotbar_changed)

	InputRebindService.ensure_actions()
	_init_3d_thumbnail_studio()
	_build_all_overlays()
	_wire_sheet_focus_graphs()
	if _map_panel.usgs_map != null:
		_map_panel.usgs_map.setup(_blueprint, _sampler, _delta_store, _player, _origin, _inventory)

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


func rebind_world_refs(p_bp: WorldBlueprint, p_smp: TerrainSampler, p_store: ChunkDeltaStore) -> void:
	_blueprint = p_bp
	_sampler = p_smp
	_delta_store = p_store
	if _map_panel.usgs_map != null:
		_map_panel.usgs_map.rebind_world_refs(_blueprint, _sampler, _delta_store)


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


func show_interaction_prompt(visible_dot: bool, hint_text: String = "") -> void:
	_hud.prompt.show_prompt(visible_dot, hint_text, active_sheet != ActiveSheet.NONE)


func open_sheet(sheet: int) -> void:
	if _inventory == null:
		return
	_confirm_dialog.close(false)
	_inline_error.hide_error()
	if sheet == ActiveSheet.USGS_MAP and not _inventory.has_usgs_map:
		_on_inventory_action_feedback(false, "No USGS map carried.")
		return
	if sheet == ActiveSheet.USGS_MAP and _inventory.is_one_handed_restricted():
		_on_inventory_action_feedback(false, "Hands full (carrying Duffel Bag). Press [%s] to set it down first." % InputRebindService.get_service().get_action_key_label("toggle_duffel"))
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
	_hud.set_visible(not any_open)
	_inv_view.root.visible = (active_sheet == ActiveSheet.BAG_INSPECT)
	_map_panel.panel.visible = (active_sheet == ActiveSheet.USGS_MAP)
	_files_panel.panel.visible = (active_sheet == ActiveSheet.LOGBOOK)
	_radio_panel.panel.visible = (active_sheet == ActiveSheet.RADIO_FACE)
	_sync_header_tabs()

	if _player != null:
		_player.mouse_look_locked = any_open
		if not DisplayServer.get_name().contains("headless") and not OS.has_environment("NO_MOUSE_CAPTURE"):
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if any_open else Input.MOUSE_MODE_CAPTURED

	match active_sheet:
		ActiveSheet.BAG_INSPECT:
			_inv_view.refresh()
			_inv_view.grid.focus_selected(_inv_view.selected_item_id)
		ActiveSheet.USGS_MAP:
			if _inventory.has_usgs_map:
				_play_ui_audio("paper_turn", -4.0)
			if _map_panel.usgs_map != null:
				_map_panel.usgs_map.on_map_opened()
			_map_panel.refresh_lighting(_clock, _player, _inventory)
			if not _map_panel.controls.tool_btns.is_empty():
				_map_panel.controls.tool_btns[0].call_deferred("grab_focus")
		ActiveSheet.LOGBOOK:
			_files_panel.logbook.refresh(_delta_store, _tab_files_btn, true, _play_ui_audio)
		ActiveSheet.RADIO_FACE:
			_radio_panel.refresh(_inventory, _delta_store, _radio_music_ref)
			if not _radio_panel.tune_btns.is_empty():
				_radio_panel.tune_btns[0].call_deferred("grab_focus")


func toggle_compass() -> void:
	compass_open = _hud.compass.toggle(_inventory, _show_toast, _play_ui_audio)


func open_latest_logbook_entry() -> void:
	if _delta_store != null and not _delta_store.logbook_entries.is_empty():
		_files_panel.logbook.selected_log_idx = _delta_store.logbook_entries.size() - 1
	if active_sheet == ActiveSheet.LOGBOOK:
		_files_panel.logbook.refresh(_delta_store, _tab_files_btn, true, _play_ui_audio)
	else:
		open_sheet(ActiveSheet.LOGBOOK)


func request_studio_thumbnail(iid: String) -> void:
	if _thumb_studio != null:
		_thumb_studio.request_thumbnail(iid)


func show_confirm_dialog(title: String, body_text: String, confirm_label: String, on_confirm: Callable) -> void:
	_confirm_dialog.show_dialog(get_viewport(), title, body_text, confirm_label, on_confirm)


func show_caption(speaker: String, text: String, category: String = "voice", duration: float = 3.2) -> void:
	_hud.subtitles.show_caption(speaker, text, category, duration)


func hide_broadcast_caption() -> void:
	_hud.broadcast.hide_caption()


func apply_ui_accessibility() -> void:
	UIAccessibility.apply_backdrop_style(_overlay_backdrop)
	_hud.apply_styles()
	_hotbar.apply_style()
	_inv_view.apply_styles()
	_map_panel.apply_style()
	_files_panel.apply_style()
	_radio_panel.apply_style()
	_inline_error.apply_style()
	_confirm_dialog.apply_style()
	UIAccessibility.refresh_tree(self)
	_sync_header_tabs()
	if active_sheet == ActiveSheet.BAG_INSPECT:
		_inv_view.refresh()


func _show_toast(msg: String, is_error: bool = false) -> void:
	_hud.toast.show_toast(msg, is_error)


func _input(event: InputEvent) -> void:
	if active_sheet == ActiveSheet.NONE:
		return
	if event.is_echo() or not event.is_pressed():
		return

	var vp := get_viewport()
	if _confirm_dialog.handle_input(event, vp):
		return

	if event.is_action_pressed("ui_sheet_close"):
		open_sheet(ActiveSheet.NONE)
		vp.set_input_as_handled()
		return
	if event.is_action_pressed("ui_sheet_prev"):
		_cycle_header_tab(-1)
		vp.set_input_as_handled()
		return
	if event.is_action_pressed("ui_sheet_next"):
		if active_sheet == ActiveSheet.BAG_INSPECT and Input.is_key_pressed(KEY_SHIFT):
			_inv_view.trigger_item_action(_inv_view.selected_item_id)
		else:
			_cycle_header_tab(1)
		vp.set_input_as_handled()
		return

	if active_sheet == ActiveSheet.BAG_INSPECT and event.is_action_pressed("ui_drop_item"):
		_inv_view.request_drop_item(_inv_view.selected_item_id)
		vp.set_input_as_handled()
		return

	if event.is_action_pressed("ui_activate_item"):
		var fo: Control = vp.gui_get_focus_owner()
		if fo is Button:
			var is_builtin_accept: bool = (event is InputEventKey and ((event as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]))
			if not is_builtin_accept:
				(fo as Button).pressed.emit()
				vp.set_input_as_handled()
			return
		elif active_sheet == ActiveSheet.BAG_INSPECT:
			_inv_view.trigger_item_action(_inv_view.selected_item_id)
			vp.set_input_as_handled()
			return

	if event is InputEventKey:
		var nav_side: int = -1
		match (event as InputEventKey).keycode:
			KEY_A: nav_side = SIDE_LEFT
			KEY_D: nav_side = SIDE_RIGHT
			KEY_W: nav_side = SIDE_TOP
			KEY_S: nav_side = SIDE_BOTTOM
		if nav_side >= 0:
			var fo: Control = vp.gui_get_focus_owner()
			if fo == null:
				if active_sheet == ActiveSheet.BAG_INSPECT:
					_inv_view.grid.focus_selected(_inv_view.selected_item_id)
			else:
				var next_ctrl := fo.find_valid_focus_neighbor(nav_side as Side)
				if next_ctrl != null:
					next_ctrl.grab_focus()
			vp.set_input_as_handled()


func _process(delta: float) -> void:
	if _thumb_studio != null:
		_thumb_studio.step_queue()
	_hud.tick(delta)
	_hotbar.update_visibility(active_sheet == ActiveSheet.NONE, _player != null and not _player.controls_locked, _inventory, _get_item_icon)
	if _clock_meta_lbl != null and _clock != null and active_sheet != ActiveSheet.NONE:
		_clock_meta_lbl.text = "%s  ·  %s  ·  %s" % [_clock.get_date_string(), _clock.get_time_string(), _clock.get_weather_string()]
	_hud.compass.update(_player, _origin, _sampler, _strain_ref, _inventory)
	if _hurt_mat != null:
		_hurt_flash = maxf(0.0, _hurt_flash - delta * 2.2)
		var low_hp_pulse: float = 0.0
		if _inventory != null and _inventory.health < 38.0 and _inventory.health > 0.0:
			var low_t: float = clampf((38.0 - _inventory.health) / 38.0, 0.0, 1.0)
			low_hp_pulse = low_t * (0.28 + 0.14 * sin(Time.get_ticks_msec() * 0.0055))
		_hurt_mat.set_shader_parameter("intensity", clampf(maxf(_hurt_flash, low_hp_pulse), 0.0, 0.92))
	_update_status_pill(delta)
	_update_energy_bar(delta)
	if active_sheet == ActiveSheet.RADIO_FACE:
		_radio_panel.refresh(_inventory, _delta_store, _radio_music_ref)
	if active_sheet == ActiveSheet.BAG_INSPECT:
		_inv_view.medical.tick_ecg(delta)
	if active_sheet == ActiveSheet.USGS_MAP:
		_map_panel.refresh_lighting(_clock, _player, _inventory)


func _cycle_header_tab(dir: int) -> void:
	var order: Array[int] = [ActiveSheet.USGS_MAP, ActiveSheet.BAG_INSPECT, ActiveSheet.LOGBOOK]
	var idx: int = order.find(active_sheet)
	if idx == -1:
		idx = 1
	var next_idx: int = posmod(idx + dir, order.size())
	var target: int = order[next_idx]
	if target == ActiveSheet.USGS_MAP and _inventory != null and _inventory.is_one_handed_restricted():
		_show_toast("Map requires both hands. [H] Drop Duffel first.")
		next_idx = posmod(next_idx + dir, order.size())
		target = order[next_idx]
	open_sheet(target)


func _sync_header_tabs() -> void:
	if _tab_map_btn == null:
		return
	var tabs := [ActiveSheet.USGS_MAP, ActiveSheet.BAG_INSPECT, ActiveSheet.LOGBOOK]
	DetourUITheme.style_tab_button(_tab_map_btn, active_sheet == ActiveSheet.USGS_MAP)
	DetourUITheme.style_tab_button(_tab_inv_btn, active_sheet == ActiveSheet.BAG_INSPECT)
	DetourUITheme.style_tab_button(_tab_files_btn, active_sheet == ActiveSheet.LOGBOOK)
	for i in range(mini(3, _tab_dots.size())):
		var is_cur: bool = (active_sheet == tabs[i])
		_tab_dots[i].color = DetourUITheme.C_BONE if is_cur else Color(0.42, 0.45, 0.48, 0.65)
		_tab_dots[i].custom_minimum_size = Vector2(6, 6) if is_cur else Vector2(4, 4)


func _build_all_overlays() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_hud.build(root)
	_hud_safe_frame = _hud.safe_frame
	_hotbar.build(_hud.bottom_stack)

	_status_pill = PanelContainer.new()
	_status_pill.name = "InjuryStatusPill"
	_status_pill.anchor_left = 0.022
	_status_pill.anchor_right = 0.022
	_status_pill.anchor_top = 0.895
	_status_pill.anchor_bottom = 0.942
	_status_pill.grow_horizontal = Control.GROW_DIRECTION_END
	_status_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_pill.visible = false
	_status_pill.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(Color(0.05, 0.02, 0.02, 0.84), Color(0.86, 0.28, 0.22, 0.78), 10, 5))
	_hud.safe_frame.add_child(_status_pill)
	_status_lbl = Label.new()
	_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(_status_lbl, DetourUITheme.FONT_TECH, 11, Color(0.98, 0.86, 0.80))
	_status_pill.add_child(_status_lbl)

	_energy_bar_bg = ColorRect.new()
	_energy_bar_bg.name = "EnergyHairlineBar"
	_energy_bar_bg.anchor_left = 0.36
	_energy_bar_bg.anchor_right = 0.64
	_energy_bar_bg.anchor_top = 0.989
	_energy_bar_bg.anchor_bottom = 0.989
	_energy_bar_bg.offset_top = -2
	_energy_bar_bg.offset_bottom = 1
	_energy_bar_bg.color = Color(0.08, 0.09, 0.10, 0.55)
	_energy_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_energy_bar_bg.visible = false
	_hud.safe_frame.add_child(_energy_bar_bg)
	_energy_bar_fill = ColorRect.new()
	_energy_bar_fill.anchor_left = 0.0; _energy_bar_fill.anchor_top = 0.0
	_energy_bar_fill.anchor_right = 1.0; _energy_bar_fill.anchor_bottom = 1.0
	_energy_bar_fill.color = Color(0.84, 0.86, 0.82, 0.85)
	_energy_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_energy_bar_bg.add_child(_energy_bar_fill)

	_overlay_backdrop = ColorRect.new()
	_overlay_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_backdrop.color = DetourUITheme.C_VIGNETTE
	_overlay_backdrop.visible = false
	root.add_child(_overlay_backdrop)

	_sheets_safe_frame = Control.new()
	_sheets_safe_frame.name = "SheetsSafeFrame"
	_overlay_backdrop.add_child(_sheets_safe_frame)

	_build_sheet_header()

	_inv_view.build(_sheets_safe_frame, _inventory, _player, _clock, _delta_store, {
		"confirm": show_confirm_dialog,
		"feedback": _on_inventory_action_feedback,
		"sfx": _play_ui_audio,
		"icon": _get_item_icon,
		"req_thumb": request_studio_thumbnail,
		"compass_open": func() -> bool: return compass_open,
	})
	_inv_view.open_radio_requested.connect(func(): active_sheet = ActiveSheet.NONE; open_sheet(ActiveSheet.RADIO_FACE))
	_inv_view.close_sheet_requested.connect(func(): open_sheet(ActiveSheet.NONE))
	_inv_view.toggle_compass_requested.connect(toggle_compass)

	_map_panel.build(_sheets_safe_frame, _show_toast, show_confirm_dialog, _on_inventory_action_feedback, _play_ui_audio, _delta_store, _inventory)
	_files_panel.build(_sheets_safe_frame)
	_files_panel.logbook.radio_jump_requested.connect(func(): active_sheet = ActiveSheet.NONE; open_sheet(ActiveSheet.RADIO_FACE))
	_radio_panel.build(
		_sheets_safe_frame,
		_inventory,
		_player,
		_show_toast,
		func(): _radio_panel.refresh(_inventory, _delta_store, _radio_music_ref),
		func() -> RadioMusicSystem: return _radio_music_ref
	)
	_inline_error.build(_sheets_safe_frame)
	_confirm_dialog.build(_overlay_backdrop, _play_ui_audio)


func _build_sheet_header() -> void:
	var top_vbox := VBoxContainer.new()
	top_vbox.anchor_left = 0.22
	top_vbox.anchor_right = 0.78
	top_vbox.anchor_top = 0.015
	top_vbox.anchor_bottom = 0.105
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
	_tab_map_btn = Button.new()
	_tab_map_btn.text = "MAP"
	_tab_map_btn.pressed.connect(func(): active_sheet = ActiveSheet.NONE; open_sheet(ActiveSheet.USGS_MAP))
	q_wrap.add_child(_tab_map_btn)
	_header_bar.add_child(q_wrap)

	_tab_inv_btn = Button.new()
	_tab_inv_btn.text = "INVENTORY"
	_tab_inv_btn.pressed.connect(func(): active_sheet = ActiveSheet.NONE; open_sheet(ActiveSheet.BAG_INSPECT))
	_header_bar.add_child(_tab_inv_btn)

	var e_wrap := HBoxContainer.new()
	e_wrap.add_theme_constant_override("separation", 6)
	_tab_files_btn = Button.new()
	_tab_files_btn.text = "FILES"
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
	_clock_meta_lbl.anchor_left = 0.72
	_clock_meta_lbl.anchor_right = 0.985
	_clock_meta_lbl.anchor_top = 0.025
	_clock_meta_lbl.anchor_bottom = 0.090
	_clock_meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_clock_meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(_clock_meta_lbl, DetourUITheme.FONT_TECH, 12, DetourUITheme.C_DIM)
	_sheets_safe_frame.add_child(_clock_meta_lbl)

	var hurt_layer := CanvasLayer.new()
	hurt_layer.name = "DamageVignetteLayer"
	hurt_layer.layer = 20
	add_child(hurt_layer)
	_hurt_rect = ColorRect.new()
	_hurt_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hurt_rect.color = Color(0.65, 0.06, 0.05, 0.0)
	var hsh := Shader.new()
	hsh.code = """
shader_type canvas_item;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv * vec2(1.22, 1.05));
	float edge = smoothstep(0.26, 0.80, dist);
	float a = clamp(edge * intensity * 0.78, 0.0, 0.74);
	COLOR = vec4(0.58, 0.045, 0.035, a);
}
"""
	_hurt_mat = ShaderMaterial.new()
	_hurt_mat.shader = hsh
	_hurt_rect.material = _hurt_mat
	hurt_layer.add_child(_hurt_rect)


func _init_3d_thumbnail_studio() -> void:
	_thumb_studio = UIThumbnailStudio.new()
	_thumb_studio.name = "ItemThumbnailStudio"
	add_child(_thumb_studio)
	_thumb_studio.thumbnail_ready.connect(func(iid: String, tex: Texture2D):
		if active_sheet == ActiveSheet.BAG_INSPECT:
			_inv_view.on_thumbnail_ready(iid, tex)
	)
	_thumb_studio.initialize(_inventory)


func _get_item_icon(iid: String) -> Texture2D:
	if _thumb_studio != null:
		return _thumb_studio.get_item_icon(iid)
	return DetourUITheme.icon_tex(String(UIThumbnailQueue.FALLBACK_SVG.get(iid, "backpack.svg")))


func _update_status_pill(delta: float) -> void:
	if _status_pill == null or _status_lbl == null:
		return
	if _inventory == null or active_sheet != ActiveSheet.NONE or (_player != null and _player.controls_locked):
		_status_pill.visible = false
		return
	var tags: Array[String] = []
	var critical: bool = false
	if _inventory.bleeding_severity > 0.5:
		tags.append("BLEEDING")
		critical = true
	if _inventory.sprain_hours > 0.05 and _inventory.painkiller_hours <= 0.05:
		tags.append("SPRAINED")
	if _inventory.hypothermia_stage >= 2:
		tags.append("HYPOTHERMIA")
		critical = true
	elif _inventory.hypothermia_stage == 1:
		tags.append("CHILLED")
	if _inventory.waterborne_illness_hours > 0.05:
		tags.append("ILL")
	if tags.is_empty():
		_status_pill.visible = false
		return
	_status_pill.visible = true
	_status_lbl.text = " · ".join(tags)
	var crit_key: int = 1 if critical else 0
	if crit_key != _status_last_crit:
		_status_last_crit = crit_key
		var border: Color = Color(0.90, 0.26, 0.20, 0.82) if critical else Color(0.94, 0.68, 0.24, 0.74)
		var bg: Color = Color(0.08, 0.02, 0.02, 0.84) if critical else Color(0.04, 0.035, 0.02, 0.80)
		_status_pill.add_theme_stylebox_override("panel", DetourUITheme.make_clean_panel_style(bg, border, 10, 5))
		_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.78) if critical else Color(0.98, 0.88, 0.64))
	if critical:
		_status_pulse_t += delta * 4.2
		_status_pill.modulate.a = 0.80 + 0.20 * sin(_status_pulse_t)
	else:
		_status_pill.modulate.a = 0.94


func _update_energy_bar(delta: float) -> void:
	if _energy_bar_bg == null or _energy_bar_fill == null:
		return
	if _inventory == null or active_sheet != ActiveSheet.NONE or (_player != null and _player.controls_locked):
		_energy_bar_bg.visible = false
		return
	var eng_ratio: float = clampf(_inventory.energy / 100.0, 0.0, 1.0)
	if _player != null:
		_player.max_stamina_cap = clampf(_inventory.energy, 30.0, 100.0)
	var stam_ratio: float = clampf(_player.stamina / 100.0, 0.0, 1.0) if _player != null else eng_ratio
	var show_ratio: float = minf(stam_ratio, eng_ratio)
	var show_want: bool = (_player != null and (_player.is_sprinting_now or _player.stamina < _player.max_stamina_cap - 1.5)) or _inventory.energy < 92.0
	_energy_alpha = move_toward(_energy_alpha, 1.0 if show_want else 0.0, delta * (5.0 if show_want else 1.4))
	_energy_bar_bg.visible = _energy_alpha > 0.01
	if _energy_bar_bg.visible:
		_energy_bar_bg.modulate.a = _energy_alpha
		_energy_bar_fill.anchor_right = show_ratio
		if show_ratio < 0.16:
			_energy_bar_fill.color = Color(0.94, 0.28, 0.22, 0.90)
		elif show_ratio < 0.36:
			_energy_bar_fill.color = Color(0.94, 0.68, 0.24, 0.88)
		else:
			_energy_bar_fill.color = Color(0.84, 0.86, 0.82, 0.82)


func _on_vitals_changed() -> void:
	if _inventory != null:
		var drop: float = _last_hp - _inventory.health
		if drop >= 2.0:
			_hurt_flash = clampf(maxf(_hurt_flash, 0.50 + drop * 0.018), 0.0, 0.94)
			if _player != null:
				_player.add_camera_shake(clampf(0.32 + drop * 0.022, 0.25, 0.90))
			var par := get_parent()
			if par != null:
				var aud := par.get_node_or_null("WorldAudioController") as WorldAudioController
				if aud != null:
					aud.play_voice_tag("land_pain", -3.0, randf_range(0.92, 1.05))
		_last_hp = _inventory.health
	if active_sheet == ActiveSheet.BAG_INSPECT:
		_inv_view.refresh()


func _on_equipped_changed(_item_id: String, _slot_idx: int) -> void:
	_hotbar.refresh(_inventory, _get_item_icon)
	if _hotbar.strip != null and active_sheet == ActiveSheet.NONE:
		_hotbar.strip.visible = true
		_hotbar.strip.modulate.a = 1.0
		_hotbar.flash_timer = 2.8
	if active_sheet == ActiveSheet.BAG_INSPECT:
		_inv_view.refresh()


func _on_hotbar_changed() -> void:
	_hotbar.refresh(_inventory, _get_item_icon)
	if active_sheet == ActiveSheet.BAG_INSPECT:
		_inv_view.refresh()


func _on_inventory_action_feedback(ok: bool, msg: String) -> void:
	if ok:
		_inline_error.hide_error()
		if msg != "":
			_show_toast(msg, false)
	else:
		_play_ui_audio("ui_error", -4.0)
		if active_sheet != ActiveSheet.NONE:
			_inline_error.show_error(msg)
		else:
			_show_toast(msg, true)


func _on_radio_broadcast_started(_freq: float, speaker: String, text: String, is_anomaly: bool) -> void:
	var dur: float = _radio_music_ref.current_broadcast_dur if _radio_music_ref != null else 7.5
	_hud.broadcast.show_radio_broadcast(speaker, text, is_anomaly, dur)


func _on_radio_broadcast_ended() -> void:
	_hud.broadcast.on_broadcast_ended()


func _on_threat_caption(speaker: String, text: String) -> void:
	_hud.broadcast.show_threat(speaker, text)


func _play_ui_audio(tag: String, vol_db: float = -4.0) -> void:
	var parent_n: Node = get_parent()
	if parent_n != null and parent_n.get("world_audio") != null:
		var wa: WorldAudioController = parent_n.get("world_audio") as WorldAudioController
		if wa != null:
			wa.play_ui_sfx(tag, vol_db)


func _update_responsive_layout() -> void:
	UIAccessibility.update_safe_frames(get_viewport(), _sheets_safe_frame, _hud.safe_frame)


func _on_input_bindings_changed() -> void:
	DetourUITheme.refresh_action_badges(self)
	_files_panel.logbook.refresh_radio_label()
	_hotbar.refresh(_inventory, _get_item_icon)
	if _inventory != null:
		_inv_view.refresh()


func _wire_sheet_focus_graphs() -> void:
	UIFocusManager.wire_sheet_graphs(
		self,
		_tab_map_btn,
		_tab_inv_btn,
		_tab_files_btn,
		_inv_view.get_focus_refs(),
		_map_panel.controls.get_focus_refs(),
		_radio_panel.get_focus_refs(),
		_play_ui_audio
	)
