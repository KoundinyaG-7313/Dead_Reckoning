class_name UIConfirmationDialog
extends RefCounted

# Modal confirmation dialog for scarce item consumption, drops, and destructive actions.

var backdrop: ColorRect
var panel: PanelContainer
var title_lbl: Label
var body_lbl: Label
var ok_btn: Button
var cancel_btn: Button
var _callback: Callable
var _restore_focus: Control = null
var _sfx_cb: Callable


func build(overlay_backdrop: Control, sfx_cb: Callable) -> void:
	_sfx_cb = sfx_cb
	backdrop = ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.008, 0.010, 0.014, 0.72)
	backdrop.visible = false
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay_backdrop.add_child(backdrop)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.add_child(cc)

	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 0)
	apply_style()
	cc.add_child(panel)

	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 12)
	panel.add_child(cvb)

	title_lbl = Label.new()
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(title_lbl, DetourUITheme.FONT_HEADER, 20, DetourUITheme.C_CAUTION_AMBER)
	cvb.add_child(title_lbl)

	cvb.add_child(DetourUITheme.make_hairline(380.0, Color(0.94, 0.68, 0.22, 0.55)))

	body_lbl = Label.new()
	body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.custom_minimum_size = Vector2(410, 0)
	DetourUITheme.style_label(body_lbl, DetourUITheme.FONT_MONO, 13, DetourUITheme.C_BONE)
	cvb.add_child(body_lbl)

	var btn_hb := HBoxContainer.new()
	btn_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_hb.add_theme_constant_override("separation", 16)
	cvb.add_child(btn_hb)

	ok_btn = Button.new()
	ok_btn.text = "CONFIRM"
	ok_btn.custom_minimum_size = Vector2(150, 34)
	ok_btn.focus_mode = Control.FOCUS_ALL
	ok_btn.set_meta(&"_dt_sfx_hooked", true)
	DetourUITheme.style_clean_button(ok_btn, DetourUITheme.C_CAUTION_AMBER, 12)
	ok_btn.pressed.connect(func():
		var cb := _callback
		close(false)
		if _sfx_cb.is_valid():
			_sfx_cb.call("ui_confirm", -3.0)
		if cb.is_valid():
			cb.call()
	)
	btn_hb.add_child(ok_btn)

	cancel_btn = Button.new()
	cancel_btn.text = "CANCEL"
	cancel_btn.custom_minimum_size = Vector2(150, 34)
	cancel_btn.focus_mode = Control.FOCUS_ALL
	cancel_btn.set_meta(&"_dt_sfx_hooked", true)
	DetourUITheme.style_clean_button(cancel_btn, DetourUITheme.C_SILVER, 12)
	cancel_btn.pressed.connect(func():
		close(true)
	)
	btn_hb.add_child(cancel_btn)

	ok_btn.focus_neighbor_right = ok_btn.get_path_to(cancel_btn)
	cancel_btn.focus_neighbor_left = cancel_btn.get_path_to(ok_btn)
	ok_btn.focus_entered.connect(func():
		if _sfx_cb.is_valid():
			_sfx_cb.call("ui_hover", -10.0)
	)
	cancel_btn.focus_entered.connect(func():
		if _sfx_cb.is_valid():
			_sfx_cb.call("ui_hover", -10.0)
	)


func apply_style() -> void:
	if panel != null:
		panel.add_theme_stylebox_override(
			"panel",
			DetourUITheme.make_clean_panel_style(Color(0.035, 0.042, 0.052, 0.96), DetourUITheme.C_CAUTION_AMBER, 24, 20)
		)


func is_open() -> bool:
	return backdrop != null and backdrop.visible


func show_dialog(viewport: Viewport, title: String, body_text: String, confirm_label: String, on_confirm: Callable) -> void:
	if backdrop == null:
		if on_confirm.is_valid():
			on_confirm.call()
		return
	_restore_focus = viewport.gui_get_focus_owner() if viewport != null else null
	title_lbl.text = title
	body_lbl.text = body_text
	ok_btn.text = confirm_label
	_callback = on_confirm
	backdrop.visible = true
	if _sfx_cb.is_valid():
		_sfx_cb.call("ui_open", -4.0)
	cancel_btn.call_deferred("grab_focus")


func close(play_cancel_sfx: bool) -> void:
	if backdrop == null:
		return
	var was_open: bool = backdrop.visible
	backdrop.visible = false
	_callback = Callable()
	if was_open and play_cancel_sfx and _sfx_cb.is_valid():
		_sfx_cb.call("ui_close", -5.0)
	if was_open and _restore_focus != null and is_instance_valid(_restore_focus):
		_restore_focus.call_deferred("grab_focus")
	_restore_focus = null


func handle_input(event: InputEvent, viewport: Viewport) -> bool:
	if not is_open():
		return false
	if event.is_action_pressed("ui_sheet_close"):
		close(true)
		viewport.set_input_as_handled()
		return true
	if event is InputEventKey:
		var mek := event as InputEventKey
		if mek.keycode in [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]:
			var fo_m: Control = viewport.gui_get_focus_owner()
			if fo_m == ok_btn and cancel_btn != null:
				cancel_btn.grab_focus()
			elif ok_btn != null:
				ok_btn.grab_focus()
			viewport.set_input_as_handled()
			return true
	if event.is_action_pressed("ui_activate_item"):
		var fo_m2: Control = viewport.gui_get_focus_owner()
		if fo_m2 is Button:
			var is_builtin_acc: bool = (event is InputEventKey and ((event as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]))
			if not is_builtin_acc:
				(fo_m2 as Button).pressed.emit()
				viewport.set_input_as_handled()
	return true
