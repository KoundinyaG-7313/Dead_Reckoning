class_name UILogbookView
extends RefCounted

# Document index list and archival paper sheet renderer for discovered logbook entries.

signal radio_jump_requested()

var file_list_box: VBoxContainer
var file_entry_btns: Array[Button] = []
var radio_jump_btn: Button
var paper_sheet_panel: PanelContainer
var detail_meta_lbl: Label
var detail_title_lbl: Label
var detail_body: RichTextLabel
var selected_log_idx: int = 0


func build(parent_hbox: HBoxContainer) -> void:
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 0.72
	left_col.add_theme_constant_override("separation", 6)
	parent_hbox.add_child(left_col)

	var hdr := Label.new()
	hdr.text = "RECOVERED LOGS & RADIO MEMOS"
	DetourUITheme.style_label(hdr, DetourUITheme.FONT_HEADER, 16, DetourUITheme.C_BONE)
	left_col.add_child(hdr)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(sc)

	file_list_box = VBoxContainer.new()
	file_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	file_list_box.add_theme_constant_override("separation", 4)
	sc.add_child(file_list_box)

	radio_jump_btn = Button.new()
	refresh_radio_label()
	DetourUITheme.style_clean_button(radio_jump_btn, DetourUITheme.C_FINE_GREEN, 12)
	radio_jump_btn.pressed.connect(func(): radio_jump_requested.emit())
	left_col.add_child(radio_jump_btn)

	paper_sheet_panel = PanelContainer.new()
	paper_sheet_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paper_sheet_panel.size_flags_stretch_ratio = 1.25
	paper_sheet_panel.clip_contents = true
	apply_paper_style()
	parent_hbox.add_child(paper_sheet_panel)

	var paper_bg := TextureRect.new()
	paper_bg.texture = DetourUITheme.tex(DetourUITheme.TEX_PAPER_SHEET)
	paper_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper_bg.stretch_mode = TextureRect.STRETCH_SCALE
	paper_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper_bg.modulate = Color(0.96, 0.94, 0.90, 0.55)
	paper_sheet_panel.add_child(paper_bg)

	var paper_mc := MarginContainer.new()
	paper_mc.add_theme_constant_override("margin_left", 28)
	paper_mc.add_theme_constant_override("margin_right", 28)
	paper_mc.add_theme_constant_override("margin_top", 24)
	paper_mc.add_theme_constant_override("margin_bottom", 24)
	paper_sheet_panel.add_child(paper_mc)

	var doc_vb := VBoxContainer.new()
	doc_vb.add_theme_constant_override("separation", 8)
	paper_mc.add_child(doc_vb)

	detail_meta_lbl = Label.new()
	DetourUITheme.style_label(detail_meta_lbl, DetourUITheme.FONT_TECH, 12, Color(0.36, 0.30, 0.24))
	doc_vb.add_child(detail_meta_lbl)

	detail_title_lbl = Label.new()
	detail_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(detail_title_lbl, DetourUITheme.FONT_STAMP, 20, Color(0.14, 0.12, 0.10))
	doc_vb.add_child(detail_title_lbl)

	doc_vb.add_child(DetourUITheme.make_hairline(360.0, Color(0.25, 0.22, 0.18, 0.45)))

	detail_body = RichTextLabel.new()
	detail_body.bbcode_enabled = true
	detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	DetourUITheme.style_rich_text(detail_body, DetourUITheme.FONT_MONO, 14, Color(0.18, 0.16, 0.14))
	doc_vb.add_child(detail_body)


func apply_paper_style() -> void:
	if paper_sheet_panel != null:
		paper_sheet_panel.add_theme_stylebox_override(
			"panel",
			DetourUITheme.make_clean_panel_style(Color(0.86, 0.83, 0.78, 0.98), Color(0.32, 0.29, 0.25, 0.88), 0, 0)
		)


func refresh_radio_label() -> void:
	if radio_jump_btn != null:
		radio_jump_btn.text = "[%s] OPEN HANDHELD RADIO TUNER" % InputRebindService.get_service().get_action_key_label("toggle_radio")


func refresh(delta_store: ChunkDeltaStore, tab_files_btn: Button, is_logbook_active: bool, sfx_cb: Callable) -> void:
	if file_list_box == null or delta_store == null:
		return
	for c in file_list_box.get_children():
		c.queue_free()
	file_entry_btns.clear()
	var entries: Array = delta_store.logbook_entries
	if entries.is_empty():
		return
	selected_log_idx = clampi(selected_log_idx, 0, entries.size() - 1)
	for i in range(entries.size()):
		var ent: Dictionary = entries[i]
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_ALL
		btn.text = "%02d · %s" % [i + 1, String(ent.get("title", "LOG"))]
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.clip_text = true
		DetourUITheme.style_clean_button(btn, DetourUITheme.C_BONE if i == selected_log_idx else DetourUITheme.C_BORDER_SUBTLE, 12)
		var idx: int = i
		btn.pressed.connect(func():
			selected_log_idx = idx
			refresh(delta_store, tab_files_btn, is_logbook_active, sfx_cb)
		)
		file_list_box.add_child(btn)
		file_entry_btns.append(btn)

	for i in range(file_entry_btns.size()):
		var b := file_entry_btns[i]
		b.focus_mode = Control.FOCUS_ALL
		if i > 0:
			b.focus_neighbor_top = b.get_path_to(file_entry_btns[i - 1])
		elif tab_files_btn != null:
			b.focus_neighbor_top = b.get_path_to(tab_files_btn)
		if i + 1 < file_entry_btns.size():
			b.focus_neighbor_bottom = b.get_path_to(file_entry_btns[i + 1])
		elif radio_jump_btn != null:
			b.focus_neighbor_bottom = b.get_path_to(radio_jump_btn)
	if radio_jump_btn != null and not file_entry_btns.is_empty():
		radio_jump_btn.focus_neighbor_top = radio_jump_btn.get_path_to(file_entry_btns[file_entry_btns.size() - 1])
	UIFocusManager.hook_subtree(file_list_box, sfx_cb)
	if is_logbook_active and selected_log_idx < file_entry_btns.size():
		file_entry_btns[selected_log_idx].call_deferred("grab_focus")

	var sel: Dictionary = entries[selected_log_idx]
	detail_meta_lbl.text = "%s  ·  %s  ·  WEATHER: %s" % [sel.get("date", ""), sel.get("time", ""), sel.get("weather", "")]
	detail_title_lbl.text = String(sel.get("title", ""))
	detail_body.text = "\n" + String(sel.get("body", ""))
