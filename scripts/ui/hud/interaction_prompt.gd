class_name UIInteractionPrompt
extends RefCounted

# Center reticle dot and contextual key-badge interaction prompt pill.

var reticle_box: Control
var reticle_dot: ColorRect
var interact_wrap: CenterContainer
var interact_pill: PanelContainer
var interact_key_badge: Control
var interact_lbl: Label


func build(viewport_root: Control, hud_safe_frame: Control) -> void:
	reticle_box = Control.new()
	reticle_box.set_anchors_preset(Control.PRESET_CENTER)
	reticle_box.visible = false
	reticle_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport_root.add_child(reticle_box)

	reticle_dot = ColorRect.new()
	reticle_dot.size = Vector2(4, 4)
	reticle_dot.position = Vector2(-2, -2)
	reticle_dot.color = Color(0.96, 0.96, 0.96, 0.85)
	reticle_box.add_child(reticle_dot)

	interact_wrap = CenterContainer.new()
	interact_wrap.anchor_left = 0.15
	interact_wrap.anchor_right = 0.85
	interact_wrap.anchor_top = 0.57
	interact_wrap.anchor_bottom = 0.65
	interact_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_safe_frame.add_child(interact_wrap)

	interact_pill = PanelContainer.new()
	interact_pill.visible = false
	interact_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	apply_style()
	interact_wrap.add_child(interact_pill)

	var ihb := HBoxContainer.new()
	ihb.alignment = BoxContainer.ALIGNMENT_CENTER
	ihb.add_theme_constant_override("separation", 8)
	interact_pill.add_child(ihb)

	interact_key_badge = DetourUITheme.make_action_badge("interact", 22.0)
	ihb.add_child(interact_key_badge)

	interact_lbl = Label.new()
	DetourUITheme.style_label(interact_lbl, DetourUITheme.FONT_MONO, 13, DetourUITheme.C_BONE)
	ihb.add_child(interact_lbl)


func apply_style() -> void:
	if interact_pill != null:
		interact_pill.add_theme_stylebox_override(
			"panel",
			DetourUITheme.make_clean_panel_style(Color(0.025, 0.03, 0.035, 0.82), Color(0.75, 0.78, 0.82, 0.45), 14, 6)
		)


func show_prompt(visible_dot: bool, hint_text: String, hide_in_sheet: bool) -> void:
	if reticle_box == null or interact_pill == null:
		return
	reticle_box.visible = visible_dot and not hide_in_sheet
	interact_pill.visible = (hint_text != "") and not hide_in_sheet
	if hint_text != "":
		var has_key_prefix: bool = false
		var clean_hint: String = hint_text
		if hint_text.begins_with("["):
			var close_idx: int = hint_text.find("] ")
			if close_idx > 0 and close_idx <= 8:
				has_key_prefix = true
				clean_hint = hint_text.substr(close_idx + 2)
		interact_lbl.text = clean_hint
		if interact_key_badge != null:
			interact_key_badge.visible = has_key_prefix
