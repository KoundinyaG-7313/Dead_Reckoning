class_name UISettingsState
extends RefCounted

## Runtime accessibility & display-scale settings state for Dead Reckoning (Phase 5A).
## Exposes text scaling, high-contrast tokens, subtitles/audio-cue captions,
## plus serialization hooks ready for Phase 6 full persistent menus.

signal settings_changed()
signal caption_emitted(speaker: String, text: String, category: String, duration: float)

const DEFAULT_CONFIG_PATH := "user://detour_ui_settings.cfg"
const TEXT_SCALE_MIN: float = 0.85
const TEXT_SCALE_MAX: float = 1.30

static var _instance: UISettingsState = null

var text_scale: float = 1.0
var high_contrast: bool = false
var subtitles_enabled: bool = true
var audio_cue_captions: bool = true
var subtitle_bg_opacity: float = 0.84


static func get_state() -> UISettingsState:
	if _instance == null:
		_instance = UISettingsState.new()
		_instance.load_from_disk()
	return _instance


static func get_text_scale() -> float:
	return get_state().text_scale


static func is_high_contrast() -> bool:
	return get_state().high_contrast


func set_text_scale(val: float) -> void:
	var clamped: float = clampf(val, TEXT_SCALE_MIN, TEXT_SCALE_MAX)
	if absf(clamped - text_scale) < 0.005:
		return
	text_scale = snappedf(clamped, 0.05)
	settings_changed.emit()


func set_high_contrast(enabled: bool) -> void:
	if high_contrast == enabled:
		return
	high_contrast = enabled
	settings_changed.emit()


func set_subtitles_enabled(enabled: bool) -> void:
	if subtitles_enabled == enabled:
		return
	subtitles_enabled = enabled
	settings_changed.emit()


func set_audio_cue_captions(enabled: bool) -> void:
	if audio_cue_captions == enabled:
		return
	audio_cue_captions = enabled
	settings_changed.emit()


func set_subtitle_bg_opacity(val: float) -> void:
	var clamped: float = clampf(val, 0.40, 1.0)
	if absf(clamped - subtitle_bg_opacity) < 0.01:
		return
	subtitle_bg_opacity = clamped
	settings_changed.emit()


func emit_caption(speaker: String, text: String, category: String = "voice", duration: float = 3.2) -> void:
	if not subtitles_enabled or text.strip_edges() == "":
		return
	if category == "sfx" and not audio_cue_captions:
		return
	caption_emitted.emit(speaker, text, category, clampf(duration, 1.4, 8.0))


func to_dict() -> Dictionary:
	return {
		"text_scale": text_scale,
		"high_contrast": high_contrast,
		"subtitles_enabled": subtitles_enabled,
		"audio_cue_captions": audio_cue_captions,
		"subtitle_bg_opacity": subtitle_bg_opacity,
	}


func from_dict(d: Dictionary) -> void:
	text_scale = snappedf(clampf(float(d.get("text_scale", 1.0)), TEXT_SCALE_MIN, TEXT_SCALE_MAX), 0.05)
	high_contrast = bool(d.get("high_contrast", false))
	subtitles_enabled = bool(d.get("subtitles_enabled", true))
	audio_cue_captions = bool(d.get("audio_cue_captions", true))
	subtitle_bg_opacity = clampf(float(d.get("subtitle_bg_opacity", 0.84)), 0.40, 1.0)
	settings_changed.emit()


func save_to_disk(path: String = DEFAULT_CONFIG_PATH) -> Error:
	var cfg := ConfigFile.new()
	for k in to_dict():
		cfg.set_value("accessibility", k, to_dict()[k])
	return cfg.save(path)


func load_from_disk(path: String = DEFAULT_CONFIG_PATH) -> Error:
	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	if err != OK:
		return err
	var d := {}
	for k in ["text_scale", "high_contrast", "subtitles_enabled", "audio_cue_captions", "subtitle_bg_opacity"]:
		if cfg.has_section_key("accessibility", k):
			d[k] = cfg.get_value("accessibility", k)
	if not d.is_empty():
		from_dict(d)
	return OK
