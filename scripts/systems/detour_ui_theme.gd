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


static func make_slot_style(selected: bool, active_ring: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_SLOT_HOVER if selected else C_SLOT_IDLE
	if selected:
		sb.border_color = C_BORDER_SELECTED
		sb.set_border_width_all(2)
	elif active_ring:
		sb.border_color = Color(0.62, 0.72, 0.78, 0.85)
		sb.set_border_width_all(1)
	else:
		sb.border_color = C_BORDER_SUBTLE
		sb.set_border_width_all(1)
	sb.set_corner_radius_all(1)
	sb.set_content_margin_all(4)
	return sb


static func make_clean_panel_style(bg: Color = C_PANEL_DARK, border: Color = C_BORDER_SUBTLE, pad_h: int = 16, pad_v: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 4)
	return sb


static func style_tab_button(btn: Button, is_current: bool) -> void:
	var n_sb := StyleBoxFlat.new()
	n_sb.bg_color = Color(1.0, 1.0, 1.0, 0.08) if is_current else Color(0.0, 0.0, 0.0, 0.0)
	n_sb.border_color = Color(0.92, 0.94, 0.96, 0.75) if is_current else Color(0.0, 0.0, 0.0, 0.0)
	n_sb.border_width_bottom = 2 if is_current else 0
	n_sb.content_margin_left = 10
	n_sb.content_margin_right = 10
	n_sb.content_margin_top = 4
	n_sb.content_margin_bottom = 4

	var h_sb := n_sb.duplicate()
	h_sb.bg_color = Color(1.0, 1.0, 1.0, 0.14)

	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("pressed", h_sb)
	btn.add_theme_stylebox_override("focus", n_sb)
	btn.add_theme_font_override("font", font(FONT_HEADER))
	btn.add_theme_font_size_override("font_size", 18 if is_current else 14)
	btn.add_theme_color_override("font_color", C_BONE if is_current else C_DIM)
	btn.add_theme_color_override("font_hover_color", C_BONE)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func style_clean_button(btn: Button, accent: Color = C_BONE, font_size: int = 12) -> void:
	var n_sb := make_clean_panel_style(Color(0.06, 0.07, 0.08, 0.88), Color(0.32, 0.35, 0.38, 0.75), 10, 5)
	var h_sb := make_clean_panel_style(Color(0.12, 0.14, 0.16, 0.95), accent, 10, 5)
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("pressed", h_sb)
	btn.add_theme_stylebox_override("focus", n_sb)
	btn.add_theme_font_override("font", font(FONT_MONO))
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", C_BONE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func style_label(lbl: Label, fpath: String, fsize: int, col: Color = C_BONE) -> void:
	var f := font(fpath)
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", fsize)
	lbl.add_theme_color_override("font_color", col)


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
		kr.modulate = C_BONE
		hb.add_child(kr)
	var lbl := Label.new()
	lbl.text = action_text
	style_label(lbl, FONT_MONO, fsize, text_col)
	hb.add_child(lbl)
	return hb


static func make_hairline(width_px: float = 340.0, col: Color = Color(0.88, 0.90, 0.92, 0.55)) -> ColorRect:
	var cr := ColorRect.new()
	cr.color = col
	cr.custom_minimum_size = Vector2(width_px, 1.0)
	return cr
