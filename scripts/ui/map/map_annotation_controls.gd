class_name UIMapAnnotationControls
extends RefCounted

# Sidebar view, zoom, drawing tool, stamp symbol, grease-pencil color, and DR controls for the USGS map.

signal clear_requested()
signal dr_mark_placed()

var zoom_btns: Array[Button] = []
var tool_btns: Array[Button] = []
var stamp_btns: Array[Button] = []
var pencil_btns: Array[Button] = []
var pos_btn: Button
var undo_btn: Button
var clr_btn: Button
var coord_lbl: Label


func build(parent_hbox: HBoxContainer, usgs_map: UsgsMapController) -> void:
	var side_sc := ScrollContainer.new()
	side_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_sc.size_flags_stretch_ratio = 0.85
	side_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent_hbox.add_child(side_sc)

	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 8)
	side_sc.add_child(side)

	var t_lbl := Label.new()
	t_lbl.text = "CASCADE QUADRANGLE · 64 KM"
	DetourUITheme.style_label(t_lbl, DetourUITheme.FONT_HEADER, 17, DetourUITheme.C_BONE)
	side.add_child(t_lbl)

	coord_lbl = Label.new()
	coord_lbl.text = "HOVER MAP FOR UTM GRID & ELEV (NO GPS)"
	DetourUITheme.style_label(coord_lbl, DetourUITheme.FONT_TECH, 10, DetourUITheme.C_SILVER)
	side.add_child(coord_lbl)
	side.add_child(DetourUITheme.make_hairline(250.0, Color(0.5, 0.55, 0.60, 0.35)))

	var z_lbl := Label.new()
	z_lbl.text = "VIEW & ZOOM (WHEEL / RIGHT-DRAG PAN)"
	DetourUITheme.style_label(z_lbl, DetourUITheme.FONT_MONO_BOLD, 11, DetourUITheme.C_SILVER)
	side.add_child(z_lbl)

	var z_row := HBoxContainer.new()
	z_row.add_theme_constant_override("separation", 5)
	side.add_child(z_row)
	zoom_btns.clear()
	for zd in [["ZOOM +", 0], ["ZOOM -", 1], ["FIT 64K", 2], ["CRASH", 3]]:
		var zb := Button.new()
		zb.text = String(zd[0])
		zb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DetourUITheme.style_clean_button(zb, DetourUITheme.C_SILVER, 10)
		var act: int = int(zd[1])
		zb.pressed.connect(func():
			match act:
				0: usgs_map.zoom_by(1.4)
				1: usgs_map.zoom_by(1.0 / 1.4)
				2: usgs_map.reset_view_full()
				3: usgs_map.center_on_crash_site()
		)
		z_row.add_child(zb)
		zoom_btns.append(zb)

	var m_lbl := Label.new()
	m_lbl.text = "TOOL MODE"
	DetourUITheme.style_label(m_lbl, DetourUITheme.FONT_MONO_BOLD, 11, DetourUITheme.C_SILVER)
	side.add_child(m_lbl)

	var m_row := HBoxContainer.new()
	m_row.add_theme_constant_override("separation", 5)
	side.add_child(m_row)
	tool_btns.clear()
	var tool_names := ["PAN", "ROUTE", "MARK", "ERASE"]
	for ti in range(4):
		var tb := Button.new()
		tb.text = tool_names[ti]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DetourUITheme.style_clean_button(tb, DetourUITheme.C_BONE if ti == 0 else DetourUITheme.C_SILVER, 10)
		var t_idx: int = ti
		tb.pressed.connect(func():
			usgs_map.set_tool_mode(t_idx)
			for j in range(tool_btns.size()):
				DetourUITheme.style_clean_button(tool_btns[j], DetourUITheme.C_FINE_GREEN if j == t_idx else DetourUITheme.C_SILVER, 10)
		)
		m_row.add_child(tb)
		tool_btns.append(tb)

	var s_lbl := Label.new()
	s_lbl.text = "MARKER SYMBOL"
	DetourUITheme.style_label(s_lbl, DetourUITheme.FONT_MONO_BOLD, 11, DetourUITheme.C_SILVER)
	side.add_child(s_lbl)

	var s_row := HBoxContainer.new()
	s_row.add_theme_constant_override("separation", 5)
	side.add_child(s_row)
	stamp_btns.clear()
	var stamp_defs := [["X HAZ", "X"], ["▲ CAMP", "SHELTER"], ["● ITEM", "SUPPLY"], ["★ OBJ", "STAR"]]
	for si in range(stamp_defs.size()):
		var sb := Button.new()
		sb.text = String(stamp_defs[si][0])
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		DetourUITheme.style_clean_button(sb, DetourUITheme.C_SILVER, 10)
		var s_code: String = String(stamp_defs[si][1])
		var s_idx: int = si
		sb.pressed.connect(func():
			usgs_map.set_stamp_type(s_code)
			usgs_map.set_tool_mode(UsgsMapController.ToolMode.PLACE_MARK)
			for j in range(tool_btns.size()):
				DetourUITheme.style_clean_button(tool_btns[j], DetourUITheme.C_FINE_GREEN if j == UsgsMapController.ToolMode.PLACE_MARK else DetourUITheme.C_SILVER, 10)
			for j in range(stamp_btns.size()):
				DetourUITheme.style_clean_button(stamp_btns[j], DetourUITheme.C_FINE_GREEN if j == s_idx else DetourUITheme.C_SILVER, 10)
		)
		s_row.add_child(sb)
		stamp_btns.append(sb)

	var p_lbl := Label.new()
	p_lbl.text = "GREASE PENCIL COLOR"
	DetourUITheme.style_label(p_lbl, DetourUITheme.FONT_MONO_BOLD, 11, DetourUITheme.C_SILVER)
	side.add_child(p_lbl)

	var phb := HBoxContainer.new()
	phb.add_theme_constant_override("separation", 6)
	side.add_child(phb)
	pencil_btns.clear()
	var pnames := ["RED", "BLUE", "YELLOW"]
	for pi in range(3):
		var b := Button.new()
		b.text = pnames[pi]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pcol: Color = UsgsMapController.PENCIL_COLORS[clampi(pi, 0, UsgsMapController.PENCIL_COLORS.size() - 1)]
		DetourUITheme.style_clean_button(b, pcol, 10)
		var ci: int = pi
		b.pressed.connect(func(): usgs_map.set_color_idx(ci))
		phb.add_child(b)
		pencil_btns.append(b)

	side.add_child(DetourUITheme.make_hairline(250.0, Color(0.5, 0.55, 0.60, 0.25)))

	pos_btn = Button.new()
	pos_btn.text = "MARK CURRENT POS (DR FIX)"
	DetourUITheme.style_clean_button(pos_btn, DetourUITheme.C_FINE_GREEN, 11)
	pos_btn.pressed.connect(func():
		usgs_map.mark_current_position()
		dr_mark_placed.emit()
	)
	side.add_child(pos_btn)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	side.add_child(act_row)

	undo_btn = Button.new()
	undo_btn.text = "UNDO LAST"
	undo_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DetourUITheme.style_clean_button(undo_btn, DetourUITheme.C_CAUTION_AMBER, 10)
	undo_btn.pressed.connect(func(): usgs_map.undo_last_mark())
	act_row.add_child(undo_btn)

	clr_btn = Button.new()
	clr_btn.text = "CLEAR ALL"
	clr_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	DetourUITheme.style_clean_button(clr_btn, Color(0.85, 0.28, 0.24), 10)
	clr_btn.pressed.connect(func(): clear_requested.emit())
	act_row.add_child(clr_btn)

	var leg := Label.new()
	leg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	leg.text = "PRE-PRINTED: Contours, Rivers, Roads, Power Lines, Relay Towers.\nUNDISCOVERED: Safe Houses, Outposts, Caches (mark manually)."
	DetourUITheme.style_label(leg, DetourUITheme.FONT_MONO, 10, Color(0.68, 0.72, 0.76, 0.85))
	side.add_child(leg)

	side.add_spacer(false)
	side.add_child(DetourUITheme.make_action_prompt("toggle_map", "Fold Paper Map", 20.0))


func get_focus_refs() -> Dictionary:
	return {
		"zoom_btns": zoom_btns,
		"tool_btns": tool_btns,
		"stamp_btns": stamp_btns,
		"pencil_btns": pencil_btns,
		"pos_btn": pos_btn,
		"undo_btn": undo_btn,
		"clr_btn": clr_btn,
	}
