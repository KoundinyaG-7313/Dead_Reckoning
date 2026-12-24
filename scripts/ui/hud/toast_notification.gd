class_name UIToastNotification
extends RefCounted

# Ephemeral bottom confirmation or error toast notification pill.

var wrap: CenterContainer
var pill: PanelContainer
var label: Label
var _timer: float = 0.0


func build(bottom_stack: VBoxContainer) -> void:
	wrap = CenterContainer.new()
	wrap.visible = false
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_stack.add_child(wrap)

	pill = PanelContainer.new()
	pill.visible = false
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	apply_style()
	wrap.add_child(pill)

	label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	DetourUITheme.style_label(label, DetourUITheme.FONT_MONO, 12, DetourUITheme.C_BONE)
	pill.add_child(label)


func apply_style() -> void:
	if pill != null:
		pill.add_theme_stylebox_override(
			"panel",
			DetourUITheme.make_clean_panel_style(Color(0.02, 0.025, 0.03, 0.88), Color(0.62, 0.65, 0.68, 0.45), 14, 6)
		)


func show_toast(msg: String, is_error: bool = false) -> void:
	if pill == null or label == null:
		return
	var border_col: Color = DetourUITheme.C_DANGER_RED if is_error else Color(0.62, 0.65, 0.68, 0.45)
	pill.add_theme_stylebox_override(
		"panel",
		DetourUITheme.make_clean_panel_style(Color(0.02, 0.025, 0.03, 0.90), border_col, 14, 6)
	)
	label.text = msg
	label.add_theme_color_override("font_color", DetourUITheme.resolve_text_color(DetourUITheme.C_DANGER_RED if is_error else DetourUITheme.C_BONE))
	if wrap != null:
		wrap.visible = true
	pill.visible = true
	_timer = 3.4 if is_error else 3.0


func tick(delta: float) -> void:
	if _timer <= 0.0:
		return
	_timer -= delta
	if _timer <= 0.0:
		if pill != null:
			pill.visible = false
		if wrap != null:
			wrap.visible = false
