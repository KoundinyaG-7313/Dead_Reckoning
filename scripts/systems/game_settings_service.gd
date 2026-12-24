class_name GameSettingsService
extends RefCounted

## Persistent Engine, Audio, Graphics, Camera & Survival Accessibility Settings.
## Persists to user://detour_game_settings.cfg and applies live across Title, Pause,
## AudioServer, DisplayServer, Forward+ WorldEnvironment, Player Camera, and SurvivalInventory.

signal settings_changed()

const DEFAULT_CONFIG_PATH := "user://detour_game_settings.cfg"

const RESOLUTION_PRESETS: Array = [
	{"id": "1280x720", "label": "1280 x 720 (HD)", "size": Vector2i(1280, 720)},
	{"id": "1600x900", "label": "1600 x 900 (Default)", "size": Vector2i(1600, 900)},
	{"id": "1920x1080", "label": "1920 x 1080 (FHD)", "size": Vector2i(1920, 1080)},
	{"id": "2560x1440", "label": "2560 x 1440 (QHD)", "size": Vector2i(2560, 1440)},
	{"id": "3440x1440", "label": "3440 x 1440 (UW 21:9)", "size": Vector2i(3440, 1440)},
]

const DISPLAY_MODES: Array = ["windowed", "borderless", "fullscreen"]
const QUALITY_PRESETS: Array = ["low", "medium", "high", "ultra"]
const PERSPECTIVE_MODES: Array = ["remember", "first_person", "third_person"]

static var _instance: GameSettingsService = null

# Audio (0.0 .. 1.0 linear)
var vol_master: float = 0.90
var vol_dialogue: float = 0.95
var vol_ambience: float = 0.85
var vol_music: float = 0.80
var vol_effects: float = 0.90
var mute_master: bool = false
var mute_dialogue: bool = false
var mute_ambience: bool = false
var mute_music: bool = false
var mute_effects: bool = false

# Display & Graphics
var display_mode: String = "windowed"
var resolution_id: String = "1600x900"
var vsync_enabled: bool = true
var graphics_quality: String = "high"

# Camera & Controls
var mouse_sensitivity_mult: float = 1.0
var invert_y: bool = false
var fov_offset_deg: float = 0.0
var camera_bob_scale: float = 1.0
var default_perspective: String = "third_person"

# Survival & Horror Accessibility Tuning
var cold_drain_mult: float = 1.0
var hunger_thirst_mult: float = 1.0
var battery_drain_mult: float = 1.0
var torch_flicker_scale: float = 1.0
var dread_audio_scale: float = 1.0


static func get_service() -> GameSettingsService:
	if _instance == null:
		_instance = GameSettingsService.new()
		_instance.load_from_disk()
		_instance.apply_audio_settings()
	return _instance


func set_value(prop: String, val: Variant, save_now: bool = true, apply_display: bool = false) -> void:
	var changed: bool = false
	match prop:
		"vol_master":
			var nv := clampf(float(val), 0.0, 1.0)
			changed = absf(nv - vol_master) > 0.004
			vol_master = nv
		"vol_dialogue":
			var nv := clampf(float(val), 0.0, 1.0)
			changed = absf(nv - vol_dialogue) > 0.004
			vol_dialogue = nv
		"vol_ambience":
			var nv := clampf(float(val), 0.0, 1.0)
			changed = absf(nv - vol_ambience) > 0.004
			vol_ambience = nv
		"vol_music":
			var nv := clampf(float(val), 0.0, 1.0)
			changed = absf(nv - vol_music) > 0.004
			vol_music = nv
		"vol_effects":
			var nv := clampf(float(val), 0.0, 1.0)
			changed = absf(nv - vol_effects) > 0.004
			vol_effects = nv
		"mute_master":
			var b := bool(val); changed = b != mute_master; mute_master = b
		"mute_dialogue":
			var b := bool(val); changed = b != mute_dialogue; mute_dialogue = b
		"mute_ambience":
			var b := bool(val); changed = b != mute_ambience; mute_ambience = b
		"mute_music":
			var b := bool(val); changed = b != mute_music; mute_music = b
		"mute_effects":
			var b := bool(val); changed = b != mute_effects; mute_effects = b
		"display_mode":
			var s := String(val).to_lower()
			if s in DISPLAY_MODES and s != display_mode:
				display_mode = s; changed = true
		"resolution_id":
			var s := String(val)
			if s != resolution_id:
				for p in RESOLUTION_PRESETS:
					if String(p["id"]) == s:
						resolution_id = s; changed = true; break
		"vsync_enabled":
			var b := bool(val); changed = b != vsync_enabled; vsync_enabled = b
		"graphics_quality":
			var s := String(val).to_lower()
			if s in QUALITY_PRESETS and s != graphics_quality:
				graphics_quality = s; changed = true
		"mouse_sensitivity_mult":
			var nv := snappedf(clampf(float(val), 0.25, 2.50), 0.05)
			changed = absf(nv - mouse_sensitivity_mult) > 0.004
			mouse_sensitivity_mult = nv
		"invert_y":
			var b := bool(val); changed = b != invert_y; invert_y = b
		"fov_offset_deg":
			var nv := snappedf(clampf(float(val), -10.0, 15.0), 1.0)
			changed = absf(nv - fov_offset_deg) > 0.05
			fov_offset_deg = nv
		"camera_bob_scale":
			var nv := snappedf(clampf(float(val), 0.0, 1.0), 0.1)
			changed = absf(nv - camera_bob_scale) > 0.01
			camera_bob_scale = nv
		"default_perspective":
			var s := String(val).to_lower()
			if s in PERSPECTIVE_MODES and s != default_perspective:
				default_perspective = s; changed = true
		"cold_drain_mult":
			var nv := snappedf(clampf(float(val), 0.60, 1.25), 0.05)
			changed = absf(nv - cold_drain_mult) > 0.004
			cold_drain_mult = nv
		"hunger_thirst_mult":
			var nv := snappedf(clampf(float(val), 0.60, 1.25), 0.05)
			changed = absf(nv - hunger_thirst_mult) > 0.004
			hunger_thirst_mult = nv
		"battery_drain_mult":
			var nv := snappedf(clampf(float(val), 0.60, 1.25), 0.05)
			changed = absf(nv - battery_drain_mult) > 0.004
			battery_drain_mult = nv
		"torch_flicker_scale":
			var nv := snappedf(clampf(float(val), 0.20, 1.00), 0.10)
			changed = absf(nv - torch_flicker_scale) > 0.01
			torch_flicker_scale = nv
		"dread_audio_scale":
			var nv := snappedf(clampf(float(val), 0.40, 1.00), 0.10)
			changed = absf(nv - dread_audio_scale) > 0.01
			dread_audio_scale = nv

	if not changed:
		return
	apply_audio_settings()
	if apply_display:
		apply_display_settings()
	if save_now:
		save_to_disk()
	settings_changed.emit()


func apply_audio_settings() -> void:
	_set_bus_level("Master", vol_master, mute_master)
	_set_bus_level("Dialogue", vol_dialogue, mute_dialogue)
	_set_bus_level("Radio", vol_dialogue, mute_dialogue)
	_set_bus_level("Ambience", vol_ambience, mute_ambience)
	_set_bus_level("Weather", vol_ambience, mute_ambience)
	_set_bus_level("Music", vol_music, mute_music)
	_set_bus_level("WorldSFX", vol_effects, mute_effects)
	_set_bus_level("Footsteps", vol_effects, mute_effects)
	_set_bus_level("UI", vol_effects, mute_effects)
	_set_bus_level("Threats", vol_effects, mute_effects)


func _set_bus_level(bus_name: String, lin: float, muted: bool) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var clamped: float = clampf(lin, 0.0, 1.0)
	var db: float = linear_to_db(maxf(0.0001, clamped)) if clamped > 0.004 else -80.0
	AudioServer.set_bus_volume_db(idx, db)
	AudioServer.set_bus_mute(idx, muted or clamped <= 0.004)


func apply_display_settings() -> void:
	if DisplayServer.get_name().contains("headless") or OS.has_environment("NO_DISPLAY_RESIZE"):
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED)
	match display_mode:
		"fullscreen":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		"borderless":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			var sz := get_resolution_vector()
			DisplayServer.window_set_size(sz)


func get_resolution_vector() -> Vector2i:
	for p in RESOLUTION_PRESETS:
		if String(p["id"]) == resolution_id:
			return p["size"] as Vector2i
	return Vector2i(1600, 900)


func apply_graphics_to_world(world: Node) -> void:
	if world == null or not is_instance_valid(world) or not world.is_inside_tree():
		return
	if not world.is_node_ready():
		call_deferred("apply_graphics_to_world", world)
		return
	var vp := world.get_viewport()
	if vp != null:
		match graphics_quality:
			"low":
				vp.msaa_3d = Viewport.MSAA_DISABLED
				vp.use_taa = false
			"medium":
				vp.msaa_3d = Viewport.MSAA_2X
				vp.use_taa = false
			"high":
				vp.msaa_3d = Viewport.MSAA_4X
				vp.use_taa = true
			"ultra":
				vp.msaa_3d = Viewport.MSAA_4X
				vp.use_taa = true

	var we := world.get_node_or_null("CascadeAtmosphere") as WorldEnvironment
	var env: Environment = we.environment if we != null else null
	if env != null:
		match graphics_quality:
			"low":
				env.ssao_enabled = false
				env.ssil_enabled = false
				env.ssr_enabled = false
				env.sdfgi_enabled = false
				env.volumetric_fog_enabled = false
				env.glow_enabled = true
			"medium":
				env.ssao_enabled = true
				env.ssil_enabled = false
				env.ssr_enabled = false
				env.sdfgi_enabled = false
				env.volumetric_fog_enabled = true
				env.glow_enabled = true
			"high":
				env.ssao_enabled = true
				env.ssil_enabled = true
				env.ssr_enabled = true
				env.sdfgi_enabled = false
				env.volumetric_fog_enabled = true
				env.glow_enabled = true
			"ultra":
				env.ssao_enabled = true
				env.ssil_enabled = true
				env.ssr_enabled = true
				env.sdfgi_enabled = true
				env.sdfgi_use_occlusion = false
				env.sdfgi_min_cell_size = 0.85
				env.sdfgi_cascades = 4
				env.volumetric_fog_enabled = true
				env.glow_enabled = true


func reset_to_defaults(save_now: bool = true) -> void:
	from_dict({})
	apply_audio_settings()
	if save_now:
		save_to_disk()


func to_dict() -> Dictionary:
	return {
		"vol_master": vol_master,
		"vol_dialogue": vol_dialogue,
		"vol_ambience": vol_ambience,
		"vol_music": vol_music,
		"vol_effects": vol_effects,
		"mute_master": mute_master,
		"mute_dialogue": mute_dialogue,
		"mute_ambience": mute_ambience,
		"mute_music": mute_music,
		"mute_effects": mute_effects,
		"display_mode": display_mode,
		"resolution_id": resolution_id,
		"vsync_enabled": vsync_enabled,
		"graphics_quality": graphics_quality,
		"mouse_sensitivity_mult": mouse_sensitivity_mult,
		"invert_y": invert_y,
		"fov_offset_deg": fov_offset_deg,
		"camera_bob_scale": camera_bob_scale,
		"default_perspective": default_perspective,
		"cold_drain_mult": cold_drain_mult,
		"hunger_thirst_mult": hunger_thirst_mult,
		"battery_drain_mult": battery_drain_mult,
		"torch_flicker_scale": torch_flicker_scale,
		"dread_audio_scale": dread_audio_scale,
	}


func from_dict(d: Dictionary) -> void:
	vol_master = clampf(float(d.get("vol_master", 0.90)), 0.0, 1.0)
	vol_dialogue = clampf(float(d.get("vol_dialogue", 0.95)), 0.0, 1.0)
	vol_ambience = clampf(float(d.get("vol_ambience", 0.85)), 0.0, 1.0)
	vol_music = clampf(float(d.get("vol_music", 0.80)), 0.0, 1.0)
	vol_effects = clampf(float(d.get("vol_effects", 0.90)), 0.0, 1.0)
	mute_master = bool(d.get("mute_master", false))
	mute_dialogue = bool(d.get("mute_dialogue", false))
	mute_ambience = bool(d.get("mute_ambience", false))
	mute_music = bool(d.get("mute_music", false))
	mute_effects = bool(d.get("mute_effects", false))

	var dm := String(d.get("display_mode", "windowed")).to_lower()
	display_mode = dm if dm in DISPLAY_MODES else "windowed"
	var rid := String(d.get("resolution_id", "1600x900"))
	var found_r: bool = false
	for p in RESOLUTION_PRESETS:
		if String(p["id"]) == rid:
			found_r = true; break
	resolution_id = rid if found_r else "1600x900"
	vsync_enabled = bool(d.get("vsync_enabled", true))
	var gq := String(d.get("graphics_quality", "high")).to_lower()
	graphics_quality = gq if gq in QUALITY_PRESETS else "high"

	mouse_sensitivity_mult = snappedf(clampf(float(d.get("mouse_sensitivity_mult", 1.0)), 0.25, 2.50), 0.05)
	invert_y = bool(d.get("invert_y", false))
	fov_offset_deg = snappedf(clampf(float(d.get("fov_offset_deg", 0.0)), -10.0, 15.0), 1.0)
	camera_bob_scale = snappedf(clampf(float(d.get("camera_bob_scale", 1.0)), 0.0, 1.0), 0.1)
	var dp := String(d.get("default_perspective", "third_person")).to_lower()
	default_perspective = dp if dp in PERSPECTIVE_MODES else "third_person"

	cold_drain_mult = snappedf(clampf(float(d.get("cold_drain_mult", 1.0)), 0.60, 1.25), 0.05)
	hunger_thirst_mult = snappedf(clampf(float(d.get("hunger_thirst_mult", 1.0)), 0.60, 1.25), 0.05)
	battery_drain_mult = snappedf(clampf(float(d.get("battery_drain_mult", 1.0)), 0.60, 1.25), 0.05)
	torch_flicker_scale = snappedf(clampf(float(d.get("torch_flicker_scale", 1.0)), 0.20, 1.00), 0.10)
	dread_audio_scale = snappedf(clampf(float(d.get("dread_audio_scale", 1.0)), 0.40, 1.00), 0.10)
	apply_audio_settings()
	settings_changed.emit()


func save_to_disk(path: String = DEFAULT_CONFIG_PATH) -> Error:
	var cfg := ConfigFile.new()
	var data := to_dict()
	for k in data.keys():
		var sec := "general"
		if String(k).begins_with("vol_") or String(k).begins_with("mute_"):
			sec = "audio"
		elif String(k) in ["display_mode", "resolution_id", "vsync_enabled", "graphics_quality"]:
			sec = "display"
		elif String(k) in ["mouse_sensitivity_mult", "invert_y", "fov_offset_deg", "camera_bob_scale", "default_perspective"]:
			sec = "camera"
		else:
			sec = "survival"
		cfg.set_value(sec, String(k), data[k])
	return cfg.save(path)


func load_from_disk(path: String = DEFAULT_CONFIG_PATH) -> Error:
	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	if err != OK:
		return err
	var d := {}
	for sec in cfg.get_sections():
		for k in cfg.get_section_keys(sec):
			d[k] = cfg.get_value(sec, k)
	if not d.is_empty():
		from_dict(d)
	return OK
