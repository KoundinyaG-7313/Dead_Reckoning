class_name AudioBankLoader
extends RefCounted

# Filesystem audio scanning, safe bus resolution, and shared 3D attenuation setup.

const AUDIO_ROOT: String = "res://assets/audio/"
const FOOTSTEP_DIR: String = AUDIO_ROOT + "footsteps/"
const WEATHER_DIR: String = AUDIO_ROOT + "weather/"
const AMBIENCE_DIR: String = AUDIO_ROOT + "ambience/"
const SFX_DIR: String = AUDIO_ROOT + "sfx/"
const UI_DIR: String = AUDIO_ROOT + "ui/"
const VOICE_DIR: String = AUDIO_ROOT + "voice/"
const BODY_DIR: String = AUDIO_ROOT + "body/"


static func safe_bus(bus_name: String) -> StringName:
	return StringName(bus_name) if AudioServer.get_bus_index(bus_name) >= 0 else &"Master"


static func configure_spatial_player(
	p3: AudioStreamPlayer3D,
	unit_size_m: float,
	max_dist_m: float,
	cutoff_hz: float = 6500.0,
	filter_db: float = -18.0,
	panning: float = 1.15,
	use_doppler: bool = false
) -> void:
	if p3 == null:
		return
	p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p3.unit_size = unit_size_m
	p3.max_distance = max_dist_m
	p3.attenuation_filter_cutoff_hz = cutoff_hz
	p3.attenuation_filter_db = filter_db
	p3.panning_strength = panning
	p3.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP if use_doppler else AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED


static func try_load_audio(base_path_no_ext: String) -> AudioStream:
	for ext in [".ogg", ".wav", ".mp3"]:
		var full: String = base_path_no_ext + String(ext)
		if ResourceLoader.exists(full):
			return ResourceLoader.load(full) as AudioStream
	return null


static func load_dir_streams(dir_path: String) -> Array:
	var out: Array = []
	var da := DirAccess.open(dir_path)
	if da == null:
		return out
	da.list_dir_begin()
	var fname: String = da.get_next()
	while fname != "":
		if not da.current_is_dir():
			var low: String = fname.to_lower()
			if low.ends_with(".ogg") or low.ends_with(".wav") or low.ends_with(".mp3"):
				var s: AudioStream = ResourceLoader.load(dir_path + "/" + fname) as AudioStream
				if s != null:
					out.append(s)
		fname = da.get_next()
	da.list_dir_end()
	return out


static func scan_audio_libraries() -> Dictionary:
	var footstep_banks: Dictionary = {}
	var sfx_banks: Dictionary = {}
	var voice_banks: Dictionary = {}
	var heartbeat_clip: AudioStream = null

	for surf in ["forest", "mud", "gravel", "asphalt", "rock", "snow", "ash", "water", "wood", "metal"]:
		var s_str: String = String(surf)
		var base_dir: String = FOOTSTEP_DIR + s_str
		var flat: Array = load_dir_streams(base_dir)
		var walk_c: Array = load_dir_streams(base_dir + "/walk")
		var run_c: Array = load_dir_streams(base_dir + "/run")
		var jump_c: Array = load_dir_streams(base_dir + "/jump")
		if not flat.is_empty() or not walk_c.is_empty() or not run_c.is_empty() or not jump_c.is_empty():
			footstep_banks[s_str] = {
				"flat": flat,
				"walk": walk_c,
				"run": run_c,
				"jump": jump_c,
			}

	for tag in [
		"flashlight_click", "pickup", "breaker_throw", "generator_start",
		"door_creak", "land_heavy", "compass_click", "paper_turn",
		"van_seatbelt", "van_body_move", "van_door_open", "van_door_kick",
		"van_warning", "radio_squelch"
	]:
		var t_str: String = String(tag)
		var clips: Array = load_dir_streams(SFX_DIR + t_str)
		if clips.is_empty():
			var single: AudioStream = try_load_audio(SFX_DIR + t_str)
			if single != null:
				clips.append(single)
		if not clips.is_empty():
			sfx_banks[t_str] = clips

	if sfx_banks.has("compass_click") and not sfx_banks.has("metal_tap"):
		sfx_banks["metal_tap"] = sfx_banks["compass_click"]

	for uitag in ["ui_hover", "ui_click", "ui_confirm", "ui_error", "ui_tab", "ui_open", "ui_close", "ui_drop"]:
		var u_str: String = String(uitag)
		var uclips: Array = load_dir_streams(UI_DIR + u_str)
		if uclips.is_empty():
			var usingle: AudioStream = try_load_audio(UI_DIR + u_str)
			if usingle != null:
				uclips.append(usingle)
		if not uclips.is_empty():
			sfx_banks[u_str] = uclips

	for wmap in [
		["wildlife_birds", AUDIO_ROOT + "wildlife/birds_forest.ogg"],
		["wildlife_breeze", AUDIO_ROOT + "wildlife/woodland_breeze_birds.ogg"],
		["wolf_howl", AUDIO_ROOT + "wildlife/wolf_howl_distant.ogg"],
		["stag_call", AUDIO_ROOT + "wildlife/stag_grunt.ogg"],
	]:
		var wtag: String = String(wmap[0])
		var wp: String = String(wmap[1])
		if ResourceLoader.exists(wp):
			var ws: AudioStream = ResourceLoader.load(wp) as AudioStream
			if ws != null:
				sfx_banks[wtag] = [ws]

	for vtag in ["breath_normal", "breath_exertion", "breath_cold", "jump_effort", "land_pain", "cough", "gasp"]:
		var v_str: String = String(vtag)
		var vclips: Array = load_dir_streams(VOICE_DIR + v_str)
		if vclips.is_empty():
			var vsingle: AudioStream = try_load_audio(VOICE_DIR + v_str)
			if vsingle != null:
				vclips.append(vsingle)
		if not vclips.is_empty():
			voice_banks[v_str] = vclips

	heartbeat_clip = try_load_audio(BODY_DIR + "heartbeat")
	if heartbeat_clip == null:
		var hb_clips: Array = load_dir_streams(BODY_DIR)
		if not hb_clips.is_empty():
			heartbeat_clip = hb_clips[0] as AudioStream

	return {
		"footstep_banks": footstep_banks,
		"sfx_banks": sfx_banks,
		"voice_banks": voice_banks,
		"heartbeat_clip": heartbeat_clip,
	}
