class_name UIFilesPanel
extends RefCounted

# Container panel hosting the logbook index and archival document view.

var panel: PanelContainer
var logbook := UILogbookView.new()


func build(sheets_safe_frame: Control) -> void:
	panel = PanelContainer.new()
	panel.anchor_left = 0.04
	panel.anchor_right = 0.96
	panel.anchor_top = 0.12
	panel.anchor_bottom = 0.95
	panel.visible = false
	apply_style()
	sheets_safe_frame.add_child(panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 20)
	panel.add_child(hb)

	logbook.build(hb)


func apply_style() -> void:
	if panel != null:
		panel.add_theme_stylebox_override(
			"panel",
			DetourUITheme.make_clean_panel_style(Color(0.03, 0.035, 0.042, 0.90), DetourUITheme.C_BORDER_SUBTLE, 20, 16)
		)
	logbook.apply_paper_style()
