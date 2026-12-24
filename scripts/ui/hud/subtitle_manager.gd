class_name UISubtitleManager
extends RefCounted

# Stacked voice and SFX cue captions respecting accessibility settings.

var wrap: CenterContainer
var panel: PanelContainer
var vbox: VBoxContainer
var _entries: Array[Dictionary] = []


func build(bottom_stack: VBoxContainer) -> void:
	wrap = CenterContainer.new()
	wrap.visible = false
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_stack.add_child(wrap)

	panel = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	apply_style()
	wrap.add_child(panel)

	vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vbox)


func apply_style() -> void:
	if panel != null:
		var st := UISettingsState.get_state()
		panel.add_theme_stylebox_override(
			"panel",
			DetourUITheme.make_clean_panel_style(Color(0.015, 0.020, 0.026, st.subtitle_bg_opacity), Color(0.50, 0.54, 0.58, 0.45), 16, 8)
		)


func show_caption(speaker: String, text: String, category: String = "voice", duration: float = 3.2) -> void:
	var st := UISettingsState.get_state()
	if not st.subtitles_enabled or text.strip_edges() == "":
		return
	if category == "sfx" and not st.audio_cue_captions:
		return
	for i in range(_entries.size()):
		if String(_entries[i]["speaker"]) == speaker and String(_entries[i]["text"]) == text:
			_entries[i]["ttl"] = duration
			_entries[i]["max_ttl"] = duration
			rebuild_rows()
			return
	_entries.append({
		"speaker": speaker,
		"text": text,
		"category": category,
		"ttl": duration,
		"max_ttl": duration,
	})
	while _entries.size() > 3:
		_entries.pop_front()
	rebuild_rows()


func tick(delta: float) -> void:
	if _entries.is_empty():
		return
	var changed: bool = false
	for i in range(_entries.size() - 1, -1, -1):
		var rem: float = float(_entries[i]["ttl"]) - delta
		if rem <= 0.0:
			_entries.remove_at(i)
			changed = true
		else:
			_entries[i]["ttl"] = rem
	if changed:
		rebuild_rows()
	elif panel != null and not _entries.is_empty():
		var top_rem: float = float(_entries[_entries.size() - 1]["ttl"])
		panel.modulate.a = clampf(top_rem / 0.45, 0.0, 1.0) if top_rem < 0.45 else 1.0


func rebuild_rows() -> void:
	if wrap == null or vbox == null:
		return
	var st := UISettingsState.get_state()
	if not st.subtitles_enabled or _entries.is_empty():
		wrap.visible = false
		return
	for ch in vbox.get_children():
		ch.queue_free()
	for ent in _entries:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cat: String = String(ent.get("category", "voice"))
		var spk: String = String(ent.get("speaker", "")).strip_edges()
		if spk != "":
			var spk_lbl := Label.new()
			spk_lbl.text = "[%s]" % spk
			var spk_col: Color = DetourUITheme.C_CAUTION_AMBER if cat == "sfx" else DetourUITheme.C_FINE_GREEN
			DetourUITheme.style_label(spk_lbl, DetourUITheme.FONT_TECH, 11, spk_col)
			row.add_child(spk_lbl)
		var txt_lbl := Label.new()
		txt_lbl.text = String(ent.get("text", ""))
		DetourUITheme.style_label(txt_lbl, DetourUITheme.FONT_MONO, 13, DetourUITheme.C_BONE)
		row.add_child(txt_lbl)
		vbox.add_child(row)
	panel.modulate.a = 1.0
	wrap.visible = true
