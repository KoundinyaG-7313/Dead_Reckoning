class_name AudioPool
extends RefCounted

# Allocates player nodes, listener, spatial SFX pool, looping ambience players,
# and resolves audio-bus DSP effects.

const SFX_POOL_SIZE: int = 8

var listener: AudioListener3D = null
var foot_players: Array[AudioStreamPlayer] = []
var gear_players: Array[AudioStreamPlayer] = []
var land_player: AudioStreamPlayer = null
var voice_player: AudioStreamPlayer = null
var breath_player: AudioStreamPlayer = null
var heart_player: AudioStreamPlayer = null
var ui_player: AudioStreamPlayer = null
var river_player: AudioStreamPlayer3D = null
var sfx_pool: Array[AudioStreamPlayer3D] = []
var sfx_pool_meta: Array[Dictionary] = []
var loop_players: Dictionary = {}

var amb_lpf: AudioEffectLowPassFilter = null
var wx_lpf: AudioEffectLowPassFilter = null
var foot_rev: AudioEffectReverb = null
var sfx_rev: AudioEffectReverb = null


func cache_bus_effects() -> void:
	var amb_idx: int = AudioServer.get_bus_index("Ambience")
	if amb_idx >= 0 and AudioServer.get_bus_effect_count(amb_idx) > 0:
		amb_lpf = AudioServer.get_bus_effect(amb_idx, 0) as AudioEffectLowPassFilter

	var wx_idx: int = AudioServer.get_bus_index("Weather")
	if wx_idx >= 0 and AudioServer.get_bus_effect_count(wx_idx) > 0:
		wx_lpf = AudioServer.get_bus_effect(wx_idx, 0) as AudioEffectLowPassFilter

	var foot_idx: int = AudioServer.get_bus_index("Footsteps")
	if foot_idx >= 0 and AudioServer.get_bus_effect_count(foot_idx) > 0:
		foot_rev = AudioServer.get_bus_effect(foot_idx, 0) as AudioEffectReverb

	var sfx_idx: int = AudioServer.get_bus_index("WorldSFX")
	if sfx_idx >= 0 and AudioServer.get_bus_effect_count(sfx_idx) > 0:
		sfx_rev = AudioServer.get_bus_effect(sfx_idx, 0) as AudioEffectReverb


func build_players(parent: Node) -> void:
	listener = AudioListener3D.new()
	listener.name = "PlayerEarsListener"
	parent.add_child(listener)

	for i in 3:
		var fp := AudioStreamPlayer.new()
		fp.name = "FootstepPlayer_%d" % i
		fp.bus = AudioBankLoader.safe_bus("Footsteps")
		parent.add_child(fp)
		foot_players.append(fp)

	for i in 4:
		var gp := AudioStreamPlayer.new()
		gp.name = "GearSfxPlayer_%d" % i
		gp.bus = AudioBankLoader.safe_bus("WorldSFX")
		parent.add_child(gp)
		gear_players.append(gp)

	land_player = AudioStreamPlayer.new()
	land_player.name = "LandingImpactPlayer"
	land_player.bus = AudioBankLoader.safe_bus("Footsteps")
	parent.add_child(land_player)

	voice_player = AudioStreamPlayer.new()
	voice_player.name = "VoiceEffortPlayer"
	voice_player.bus = AudioBankLoader.safe_bus("WorldSFX")
	parent.add_child(voice_player)

	breath_player = AudioStreamPlayer.new()
	breath_player.name = "BreathPlayer"
	breath_player.bus = AudioBankLoader.safe_bus("WorldSFX")
	parent.add_child(breath_player)

	heart_player = AudioStreamPlayer.new()
	heart_player.name = "HeartbeatPlayer"
	heart_player.bus = AudioBankLoader.safe_bus("Threats")
	parent.add_child(heart_player)

	ui_player = AudioStreamPlayer.new()
	ui_player.name = "UISfxPlayer"
	ui_player.bus = AudioBankLoader.safe_bus("UI")
	parent.add_child(ui_player)

	for i in SFX_POOL_SIZE:
		var p3 := AudioStreamPlayer3D.new()
		p3.name = "WorldSFX3D_%d" % i
		p3.bus = AudioBankLoader.safe_bus("WorldSFX")
		AudioBankLoader.configure_spatial_player(p3, 10.0, 58.0, 6200.0, -20.0, 1.15, false)
		parent.add_child(p3)
		sfx_pool.append(p3)
		sfx_pool_meta.append({"base_vol": 0.0, "occ": 0.0, "tgt_occ": 0.0})

	var loop_defs: Dictionary = {
		"rain_light": [AudioBankLoader.WEATHER_DIR + "rain_light", "Weather"],
		"rain_heavy": [AudioBankLoader.WEATHER_DIR + "rain_heavy", "Weather"],
		"blizzard_wind": [AudioBankLoader.WEATHER_DIR + "blizzard_wind", "Weather"],
		"forest_wind": [AudioBankLoader.AMBIENCE_DIR + "forest_wind", "Ambience"],
		"night_forest": [AudioBankLoader.AMBIENCE_DIR + "night_forest", "Ambience"],
	}
	for k in loop_defs:
		var stream: AudioStream = AudioBankLoader.try_load_audio(String(loop_defs[k][0]))
		if stream != null:
			var ap := AudioStreamPlayer.new()
			ap.name = "Loop_" + String(k)
			ap.bus = AudioBankLoader.safe_bus(String(loop_defs[k][1]))
			ap.stream = stream
			ap.volume_db = -60.0
			ap.finished.connect(func():
				if is_instance_valid(ap):
					ap.play()
			)
			parent.add_child(ap)
			ap.play()
			loop_players[String(k)] = ap

	var river_stream: AudioStream = AudioBankLoader.try_load_audio(AudioBankLoader.AMBIENCE_DIR + "river_rush")
	if river_stream != null:
		river_player = AudioStreamPlayer3D.new()
		river_player.name = "RiverSpatial3D"
		river_player.bus = AudioBankLoader.safe_bus("Ambience")
		river_player.stream = river_stream
		AudioBankLoader.configure_spatial_player(river_player, 14.0, 78.0, 5800.0, -20.0, 1.2, false)
		river_player.volume_db = -60.0
		river_player.finished.connect(func():
			if is_instance_valid(river_player):
				river_player.play()
		)
		parent.add_child(river_player)
		river_player.play()


func clear_listener() -> void:
	if listener != null and is_instance_valid(listener):
		listener.clear_current()
