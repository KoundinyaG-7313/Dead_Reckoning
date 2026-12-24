class_name UIInlineErrorDialog
extends RefCounted

# Non-ephemeral inline requirement or error banner inside the active sheet frame.

var panel: PanelContainer
var label: Label


func build(sheets_safe_frame: Control) -> void:
	var err_wrap := CenterContainer.new()
	err_wrap.anchor_left = 0.16
	err_wrap.anchor_right = 0.84
	err_wrap.anchor_top = 0.892
	err_wrap.anchor_bottom = 0.970
	err_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheets_safe_frame.add_child(err_wrap)

	panel = PanelContainer.new()
	panel.visible = false
	panel.custom_minimum_size = Vector2(460, 0)
	apply_style()
	err_wrap.add_child(panel)

	var err_hb := HBoxContainer.new()
	err_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	err_hb.add_theme_constant_override("separation", 12)
	panel.add_child(err_hb)

	label = Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(420, 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(label, DetourUITheme.FONT_MONO_BOLD, 12, DetourUITheme.C_CAUTION_AMBER)
	err_hb.add_child(label)

	var err_x := Button.new()
	err_x.text = "OK"
	DetourUITheme.style_clean_button(err_x, DetourUITheme.C_DANGER_RED, 10)
	err_x.pressed.connect(hide_error)
	err_hb.add_child(err_x)


func apply_style() -> void:
	if panel != null:
		panel.add_theme_stylebox_override(
			"panel",
			DetourUITheme.make_clean_panel_style(Color(0.06, 0.02, 0.02, 0.94), DetourUITheme.C_DANGER_RED, 16, 7)
		)


func show_error(msg: String) -> void:
	if panel == null or label == null or msg == "":
		return
	label.text = "BLOCKED · " + msg
	panel.visible = true


func hide_error() -> void:
	if panel != null:
		panel.visible = false
