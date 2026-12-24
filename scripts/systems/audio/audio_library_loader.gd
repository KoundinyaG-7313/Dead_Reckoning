class_name AudioLibraryLoader
extends RefCounted

# Shared filesystem audio scanning, safe bus lookup, and 3D spatial player configuration.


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
			var low := fname.to_lower()
			if low.ends_with(".ogg") or low.ends_with(".wav") or low.ends_with(".mp3"):
				var s := ResourceLoader.load(dir_path + "/" + fname) as AudioStream
				if s != null:
					out.append(s)
		fname = da.get_next()
	da.list_dir_end()
	return out
