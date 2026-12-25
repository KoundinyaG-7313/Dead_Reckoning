class_name UIBroadcastCaption
extends RefCounted

# Radio transmission and threat warning caption box mounted above subtitles.

var caption_box: PanelContainer
var speaker_lbl: Label
var text_lbl: Label
var _hide_timer: float = 0.0


func build(parent: Node) -> void:
	var cap_wrap := CenterContainer.new()
	cap_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_box = PanelContainer.new()
	caption_box.custom_minimum_size = Vector2(520, 0)
	caption_box.visible = false
	caption_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_box.add_theme_stylebox_override(
		"panel",
		DetourUITheme.make_clean_panel_style(Color(0.02, 0.025, 0.032, 0.90), DetourUITheme.C_CAUTION_AMBER, 16, 10)
	)
	cap_wrap.add_child(caption_box)
	parent.add_child(cap_wrap)
	if parent is VBoxContainer:
		parent.move_child(cap_wrap, 0)

	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 4)
	cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_box.add_child(cvb)

	speaker_lbl = Label.new()
	DetourUITheme.style_label(speaker_lbl, DetourUITheme.FONT_HEADER, 11, DetourUITheme.C_CAUTION_AMBER)
	cvb.add_child(speaker_lbl)

	text_lbl = Label.new()
	text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(text_lbl, DetourUITheme.FONT_MONO, 13, DetourUITheme.C_BONE)
	cvb.add_child(text_lbl)


func show_radio_broadcast(speaker: String, text: String, is_anomaly: bool, dur: float = 7.5) -> void:
	if caption_box == null or not UISettingsState.get_state().subtitles_enabled:
		return
	speaker_lbl.text = speaker
	speaker_lbl.add_theme_color_override("font_color", Color(0.88, 0.36, 0.30) if is_anomaly else DetourUITheme.C_FINE_GREEN)
	text_lbl.text = text
	caption_box.visible = true
	_hide_timer = maxf(3.0, dur)


func on_broadcast_ended() -> void:
	if caption_box != null and _hide_timer > 0.5:
		_hide_timer = 0.5


func show_threat(speaker: String, text: String) -> void:
	if caption_box == null or not UISettingsState.get_state().subtitles_enabled:
		return
	speaker_lbl.text = speaker
	speaker_lbl.add_theme_color_override("font_color", DetourUITheme.C_CAUTION_AMBER)
	text_lbl.text = text
	caption_box.visible = true
	_hide_timer = 4.2


func hide_caption() -> void:
	_hide_timer = 0.0
	if caption_box != null:
		caption_box.visible = false


func tick(delta: float) -> void:
	if _hide_timer <= 0.0:
		return
	_hide_timer -= delta
	if _hide_timer <= 0.0 and caption_box != null:
		caption_box.visible = false
