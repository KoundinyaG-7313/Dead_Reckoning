class_name AudioEvent
extends RefCounted

# Typed contract describing a playback request across UI, gear, voice, or 3D world audio.

var tag: String = ""
var bus: StringName = &"WorldSFX"
var volume_db: float = 0.0
var pitch_scale: float = 1.0
var spatial: bool = false
var local_pos: Vector3 = Vector3.ZERO
var caption_enabled: bool = true


static func create_ui(p_tag: String, p_volume_db: float = -2.0) -> AudioEvent:
	var ev := AudioEvent.new()
	ev.tag = p_tag
	ev.bus = &"UI"
	ev.volume_db = p_volume_db
	ev.pitch_scale = randf_range(0.98, 1.02)
	ev.spatial = false
	ev.caption_enabled = false
	return ev


static func create_gear(p_tag: String, p_volume_db: float = 0.0, p_pitch_override: float = -1.0) -> AudioEvent:
	var ev := AudioEvent.new()
	ev.tag = p_tag
	ev.bus = &"WorldSFX"
	ev.volume_db = p_volume_db
	ev.pitch_scale = p_pitch_override if p_pitch_override > 0.0 else randf_range(0.95, 1.05)
	ev.spatial = false
	ev.caption_enabled = p_volume_db >= -8.0
	return ev


static func create_spatial(p_tag: String, p_local_pos: Vector3, p_volume_db: float = 2.0, p_caption_enabled: bool = true) -> AudioEvent:
	var ev := AudioEvent.new()
	ev.tag = p_tag
	ev.bus = &"WorldSFX"
	ev.volume_db = p_volume_db
	ev.pitch_scale = randf_range(0.95, 1.05)
	ev.spatial = true
	ev.local_pos = p_local_pos
	ev.caption_enabled = p_caption_enabled
	return ev
