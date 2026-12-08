class_name DetourUITheme
extends RefCounted

# Strictly authentic online OFL fonts, CC0 Kenney input prompts/frames, Lucide SVGs & Poly Haven PBR textures.
const FONT_STAMP := "res://assets/ui/fonts/SpecialElite-Regular.ttf"
const FONT_HEADER := "res://assets/ui/fonts/Oswald.ttf"
const FONT_MONO := "res://assets/ui/fonts/IBMPlexMono-Regular.ttf"
const FONT_MONO_BOLD := "res://assets/ui/fonts/IBMPlexMono-Bold.ttf"
const FONT_TECH := "res://assets/ui/fonts/ShareTechMono-Regular.ttf"
const FONT_HAND := "res://assets/ui/fonts/Caveat.ttf"

const KEY_BASE := "res://assets/ui/keys/"
const FRAME_BASE := "res://assets/ui/frames/"
const ICON_BASE := "res://assets/ui/icons/"

const TEX_CRINKLED_MAP := "res://assets/ui/textures/parchment_folded_crinkled.png"
const TEX_PARCHMENT_BASIC := "res://assets/ui/textures/parchment_basic.png"
const TEX_PAPER_SHEET := "res://assets/ui/textures/paper_sheet_cc0.jpg"
const TEX_PARCHMENT_FOLDED := "res://assets/ui/textures/parchment_folded.png"
const TEX_METAL := "res://assets/ui/textures/hardware_metal_diff.jpg"
const TEX_LEATHER := "res://assets/ui/textures/satchel_leather_diff.jpg"

# RE3-Remake Survival Horror Dark Translucent Palette (no muddy cartoony tan/orange cards)
const C_VIGNETTE := Color(0.015, 0.020, 0.024, 0.78)
const C_PANEL_DARK := Color(0.035, 0.042, 0.048, 0.86)
const C_SLOT_IDLE := Color(0.045, 0.052, 0.060, 0.82)
const C_SLOT_HOVER := Color(0.095, 0.110, 0.125, 0.90)
const C_BORDER_SUBTLE := Color(0.28, 0.31, 0.34, 0.72)
const C_BORDER_SELECTED := Color(0.95, 0.96, 0.98, 0.98)

const C_BONE := Color(0.93, 0.94, 0.95, 1.0)
const C_SILVER := Color(0.70, 0.74, 0.78, 1.0)
const C_DIM := Color(0.46, 0.50, 0.54, 1.0)

const C_FINE_GREEN := Color(0.28, 0.88, 0.44, 1.0)
const C_CAUTION_AMBER := Color(0.94, 0.68, 0.22, 1.0)
const C_DANGER_RED := Color(0.92, 0.22, 0.20, 1.0)
const C_EQUIPPED_GREEN := Color(0.42, 0.92, 0.46, 1.0)

static var _cache: Dictionary = {}


static func res(path: String) -> Resource:
	if _cache.has(path):
		return _cache[path]
	var r: Resource = load(path)
	_cache[path] = r
	return r


static func tex(path: String) -> Texture2D:
	return res(path) as Texture2D


static func font(path: String) -> Font:
	return res(path) as Font


static func key_tex(key_name: String) -> Texture2D:
	return tex(KEY_BASE + key_name + ".png")


static func icon_tex(icon_name: String) -> Texture2D:
	return tex(ICON_BASE + icon_name)


static func is_high_contrast() -> bool:
	return UISettingsState.is_high_contrast()


static func scaled_font_size(base_px: int) -> int:
	return maxi(9, roundi(float(base_px) * UISettingsState.get_text_scale()))


static func resolve_text_color(base_col: Color) -> Color:
	if not is_high_contrast():
		return base_col
	var lum: float = base_col.get_luminance()
	# Preserve dark ink meant for light paper sheets, pushing it to ultra-crisp near-black.
	if lum < 0.24 and base_col.s < 0.45:
		return Color(0.04, 0.04, 0.05, base_col.a)
	if base_col.s < 0.22:
		return Color(0.97, 0.98, 1.0, base_col.a)
	# Vivid semantic accents for status readability
	return Color(
		clampf(base_col.r * 1.08 + 0.05, 0.0, 1.0),
		clampf(base_col.g * 1.08 + 0.05, 0.0, 1.0),
		clampf(base_col.b * 1.08 + 0.05, 0.0, 1.0),
		base_col.a
	)


static func resolve_panel_bg(base_bg: Color) -> Color:
	if not is_high_contrast():
		return base_bg
	if base_bg.get_luminance() > 0.55:
		return Color(0.94, 0.92, 0.88, 1.0)
	return Color(0.012, 0.015, 0.020, maxf(base_bg.a, 0.96))


static func resolve_border(base_border: Color, emphasize: bool = false) -> Color:
	if not is_high_contrast():
		return base_border
	if emphasize:
		return Color(1.0, 1.0, 1.0, 1.0)
	if base_border.s < 0.25:
		return Color(0.84, 0.88, 0.94, 0.94)
	return Color(
		clampf(base_border.r + 0.12, 0.0, 1.0),
		clampf(base_border.g + 0.12, 0.0, 1.0),
		clampf(base_border.b + 0.12, 0.0, 1.0),
		maxf(base_border.a, 0.96)
	)


static func compute_safe_sheet_rect(vp_size: Vector2, max_content_w: float = 1600.0, pad_x: float = 24.0, pad_y: float = 12.0) -> Rect2:
	var usable_w: float = maxf(640.0, vp_size.x - pad_x * 2.0)
	var usable_h: float = maxf(480.0, vp_size.y - pad_y * 2.0)
	var content_w: float = minf(usable_w, max_content_w)
	var left_x: float = (vp_size.x - content_w) * 0.5
	return Rect2(left_x, pad_y, content_w, usable_h)


static func make_slot_style(selected: bool, active_ring: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	var hc: bool = is_high_contrast()
	sb.bg_color = resolve_panel_bg(C_SLOT_HOVER if selected else C_SLOT_IDLE)
	if selected:
		sb.border_color = resolve_border(C_BORDER_SELECTED, true)
		sb.set_border_width_all(3 if hc else 2)
	elif active_ring:
		sb.border_color = resolve_border(C_EQUIPPED_GREEN if hc else Color(0.62, 0.72, 0.78, 0.85), hc)
		sb.set_border_width_all(2 if hc else 1)
	else:
		sb.border_color = resolve_border(C_BORDER_SUBTLE, false)
		sb.set_border_width_all(2 if hc else 1)
	sb.set_corner_radius_all(2 if hc else 1)
	sb.set_content_margin_all(4)
	return sb


static func make_clean_panel_style(bg: Color = C_PANEL_DARK, border: Color = C_BORDER_SUBTLE, pad_h: int = 16, pad_v: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	var hc: bool = is_high_contrast()
	sb.bg_color = resolve_panel_bg(bg)
	sb.border_color = resolve_border(border, false)
	sb.set_border_width_all(2 if hc else 1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.82 if hc else 0.65)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 4)
	return sb


static func style_tab_button(btn: Button, is_current: bool) -> void:
	var hc: bool = is_high_contrast()
	var n_sb := StyleBoxFlat.new()
	n_sb.bg_color = Color(1.0, 1.0, 1.0, 0.14 if hc else 0.08) if is_current else Color(0.0, 0.0, 0.0, 0.25 if hc else 0.0)
	n_sb.border_color = Color(1.0, 1.0, 1.0, 0.98) if is_current else Color(0.0, 0.0, 0.0, 0.0)
	n_sb.border_width_bottom = (3 if hc else 2) if is_current else 0
	n_sb.content_margin_left = 10
	n_sb.content_margin_right = 10
	n_sb.content_margin_top = 4
	n_sb.content_margin_bottom = 4

	var h_sb := n_sb.duplicate()
	h_sb.bg_color = Color(1.0, 1.0, 1.0, 0.22 if hc else 0.14)

	btn.set_meta(&"_dt_is_tab", true)
	btn.set_meta(&"_dt_tab_cur", is_current)
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("pressed", h_sb)
	btn.add_theme_stylebox_override("focus", h_sb)
	btn.add_theme_font_override("font", font(FONT_HEADER))
	btn.add_theme_font_size_override("font_size", scaled_font_size(18 if is_current else 14))
	btn.add_theme_color_override("font_color", resolve_text_color(C_BONE if is_current else C_DIM))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func style_clean_button(btn: Button, accent: Color = C_BONE, font_size: int = 12) -> void:
	var hc: bool = is_high_contrast()
	var r_accent: Color = resolve_text_color(accent)
	var n_sb := make_clean_panel_style(Color(0.06, 0.07, 0.08, 0.88), Color(0.32, 0.35, 0.38, 0.75), 10, 5)
	var h_sb := make_clean_panel_style(Color(0.14, 0.16, 0.19, 0.96), r_accent, 10, 5)
	if hc:
		h_sb.set_border_width_all(3)
	btn.set_meta(&"_dt_btn_accent", accent)
	btn.set_meta(&"_dt_btn_fsize", font_size)
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("pressed", h_sb)
	btn.add_theme_stylebox_override("focus", h_sb)
	btn.add_theme_font_override("font", font(FONT_MONO))
	btn.add_theme_font_size_override("font_size", scaled_font_size(font_size))
	btn.add_theme_color_override("font_color", resolve_text_color(C_BONE))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", resolve_text_color(C_DIM))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func style_label(lbl: Label, fpath: String, fsize: int, col: Color = C_BONE) -> void:
	lbl.set_meta(&"_dt_fpath", fpath)
	lbl.set_meta(&"_dt_fsize", fsize)
	lbl.set_meta(&"_dt_fcol", col)
	var f := font(fpath)
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", scaled_font_size(fsize))
	lbl.add_theme_color_override("font_color", resolve_text_color(col))


static func style_rich_text(rtl: RichTextLabel, fpath: String, fsize: int, col: Color = C_BONE) -> void:
	rtl.set_meta(&"_dt_fpath", fpath)
	rtl.set_meta(&"_dt_fsize", fsize)
	rtl.set_meta(&"_dt_fcol", col)
	var f := font(fpath)
	if f != null:
		rtl.add_theme_font_override("normal_font", f)
	rtl.add_theme_font_size_override("normal_font_size", scaled_font_size(fsize))
	rtl.add_theme_color_override("default_color", resolve_text_color(col))


static func refresh_subtree_accessibility(node: Node) -> void:
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Label:
			var lbl := cur as Label
			if lbl.has_meta(&"_dt_fsize"):
				var fpath: String = String(lbl.get_meta(&"_dt_fpath", FONT_MONO))
				var fsize: int = int(lbl.get_meta(&"_dt_fsize", 12))
				var fcol: Color = lbl.get_meta(&"_dt_fcol", C_BONE) as Color
				style_label(lbl, fpath, fsize, fcol)
		elif cur is RichTextLabel:
			var rtl := cur as RichTextLabel
			if rtl.has_meta(&"_dt_fsize"):
				var fpath: String = String(rtl.get_meta(&"_dt_fpath", FONT_MONO))
				var fsize: int = int(rtl.get_meta(&"_dt_fsize", 14))
				var fcol: Color = rtl.get_meta(&"_dt_fcol", C_BONE) as Color
				style_rich_text(rtl, fpath, fsize, fcol)
		elif cur is Button:
			var btn := cur as Button
			if btn.has_meta(&"_dt_is_tab"):
				style_tab_button(btn, bool(btn.get_meta(&"_dt_tab_cur", false)))
			elif btn.has_meta(&"_dt_btn_fsize"):
				var acc: Color = btn.get_meta(&"_dt_btn_accent", C_BONE) as Color
				var bfs: int = int(btn.get_meta(&"_dt_btn_fsize", 12))
				style_clean_button(btn, acc, bfs)
		for ch in cur.get_children():
			stack.append(ch)


static func make_action_badge(action_name: String, key_px: float = 22.0) -> Control:
	var wrap := CenterContainer.new()
	wrap.set_meta(&"_dt_act_badge", action_name)
	wrap.set_meta(&"_dt_act_px", key_px)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	update_action_badge(wrap)
	return wrap


static func update_action_badge(wrap: Control) -> void:
	var action_name: String = String(wrap.get_meta(&"_dt_act_badge", ""))
	var key_px: float = float(wrap.get_meta(&"_dt_act_px", 22.0))
	for ch in wrap.get_children():
		ch.queue_free()
	var svc := InputRebindService.get_service()
	var gname: String = svc.get_action_glyph_name(action_name)
	var kt: Texture2D = key_tex(gname) if gname != "" else null
	if kt != null:
		var kr := TextureRect.new()
		kr.texture = kt
		kr.custom_minimum_size = Vector2(key_px * (1.85 if "space" in gname else 1.0), key_px)
		kr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		kr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		kr.modulate = Color.WHITE if is_high_contrast() else C_BONE
		kr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(kr)
		return
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_theme_stylebox_override("panel", make_clean_panel_style(Color(0.08, 0.10, 0.12, 0.92), C_BONE, 5, 2))
	var lbl := Label.new()
	lbl.text = svc.get_action_key_label(action_name)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	style_label(lbl, FONT_TECH, maxi(10, int(key_px * 0.52)), C_BONE)
	pc.add_child(lbl)
	wrap.add_child(pc)


static func refresh_action_badges(node: Node) -> void:
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Control and cur.has_meta(&"_dt_act_badge"):
			update_action_badge(cur as Control)
		for ch in cur.get_children():
			stack.append(ch)


static func make_action_prompt(action_name: String, action_text: String, key_px: float = 22.0, text_col: Color = C_SILVER, fsize: int = 13) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(make_action_badge(action_name, key_px))
	var lbl := Label.new()
	lbl.text = action_text
	style_label(lbl, FONT_MONO, fsize, text_col)
	hb.add_child(lbl)
	return hb


static func make_key_prompt(key_asset: String, action_text: String, key_px: float = 24.0, text_col: Color = C_SILVER, fsize: int = 13) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	var kt := key_tex(key_asset)
	if kt != null:
		var kr := TextureRect.new()
		kr.texture = kt
		kr.custom_minimum_size = Vector2(key_px * (1.85 if "space" in key_asset else 1.0), key_px)
		kr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		kr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		kr.modulate = Color.WHITE if is_high_contrast() else C_BONE
		hb.add_child(kr)
	var lbl := Label.new()
	lbl.text = action_text
	style_label(lbl, FONT_MONO, fsize, text_col)
	hb.add_child(lbl)
	return hb


static func make_hairline(width_px: float = 340.0, col: Color = Color(0.88, 0.90, 0.92, 0.55)) -> ColorRect:
	var cr := ColorRect.new()
	cr.color = resolve_border(col, false) if is_high_contrast() else col
	cr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cr.custom_minimum_size = Vector2(minf(width_px, 120.0), 2.0 if is_high_contrast() else 1.0)
	return cr
