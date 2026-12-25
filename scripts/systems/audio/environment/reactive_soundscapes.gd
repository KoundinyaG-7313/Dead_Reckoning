class_name ReactiveSoundscapes
extends RefCounted

# Biome- and tension-reactive spatial soundscape emitters:
# - Creaking wet timber in dense conifers / deadwood
# - Distant metallic guy-wire pings near relays, gates, and HF-01
# - Subterranean pressure drone inside blight basins and near HF-01
# - Soft sheltered cabin drips / roof cooling ticks
# - Unnatural wildlife silence duck whenever a Woodland Being stalks within 36m

const TIMBER_PATH: String = "res://assets/audio/ambience/timber_groan.wav"
const DRONE_PATH: String = "res://assets/audio/ambience/sub_pressure_drone.wav"
const PING_PATH: String = "res://assets/audio/ambience/metal_ping_distant.wav"
const DRIP_PATH: String = "res://assets/audio/ambience/cabin_drip.wav"

var _timber_stream: AudioStream
var _drone_stream: AudioStream
var _ping_stream: AudioStream
var _drip_stream: AudioStream

var _timber_player: AudioStreamPlayer3D
var _ping_player: AudioStreamPlayer3D
var _drip_player: AudioStreamPlayer3D
var _drone_player: AudioStreamPlayer

var _timber_cd: float = 9.0
var _ping_cd: float = 11.0
var _drip_cd: float = 4.5
var _silence_duck_db: float = 0.0
var _blueprint: WorldBlueprint
var _hf01_pos: Vector3 = Vector3.ZERO
var _has_hf01: bool = false


func setup(host: Node, p_blueprint: WorldBlueprint = null) -> void:
	_blueprint = p_blueprint
	if _blueprint != null:
		for st in _blueprint.structures:
			if int(st.get("kind", -1)) == WorldBlueprint.StructureKind.FINALE_CACHE:
				_hf01_pos = st["pos"]
				_has_hf01 = true
				break

	_timber_stream = ResourceLoader.load(TIMBER_PATH) as AudioStream
	_drone_stream = ResourceLoader.load(DRONE_PATH) as AudioStream
	_ping_stream = ResourceLoader.load(PING_PATH) as AudioStream
	_drip_stream = ResourceLoader.load(DRIP_PATH) as AudioStream

	var amb_bus := AudioBankLoader.safe_bus("Ambience")
	var sfx_bus := AudioBankLoader.safe_bus("WorldSFX")
	var thr_bus := AudioBankLoader.safe_bus("Threats")

	_timber_player = AudioStreamPlayer3D.new()
	_timber_player.name = "ReactiveTimberGroan3D"
	_timber_player.bus = amb_bus
	AudioBankLoader.configure_spatial_player(_timber_player, 12.0, 58.0, 3200.0, -20.0, 1.2, false)
	host.add_child(_timber_player)

	_ping_player = AudioStreamPlayer3D.new()
	_ping_player.name = "ReactiveMetalPing3D"
	_ping_player.bus = sfx_bus
	AudioBankLoader.configure_spatial_player(_ping_player, 15.0, 72.0, 4200.0, -18.0, 1.25, false)
	host.add_child(_ping_player)

	_drip_player = AudioStreamPlayer3D.new()
	_drip_player.name = "ReactiveCabinDrip3D"
	_drip_player.bus = sfx_bus
	AudioBankLoader.configure_spatial_player(_drip_player, 3.0, 14.0, 5200.0, -16.0, 1.1, false)
	host.add_child(_drip_player)

	_drone_player = AudioStreamPlayer.new()
	_drone_player.name = "SubPressureDrone"
	_drone_player.bus = thr_bus
	_drone_player.volume_db = -60.0
	if _drone_stream is AudioStreamWAV:
		(_drone_stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	if _drone_stream != null:
		_drone_player.stream = _drone_stream
	host.add_child(_drone_player)


func set_blueprint(p_blueprint: WorldBlueprint) -> void:
	_blueprint = p_blueprint
	_has_hf01 = false
	if _blueprint != null:
		for st in _blueprint.structures:
			if int(st.get("kind", -1)) == WorldBlueprint.StructureKind.FINALE_CACHE:
				_hf01_pos = st["pos"]
				_has_hf01 = true
				break


func get_silence_duck_db() -> float:
	return _silence_duck_db


func step(
	delta: float,
	player: ThirdPersonPlayer,
	sampler: TerrainSampler,
	origin: FloatingOrigin,
	clock: WorldClockWeather,
	delta_store: ChunkDeltaStore,
	indoor_factor: float,
	threats: ThreatsSystem
) -> void:
	if player == null or sampler == null or origin == null:
		return
	var wp := origin.local_to_world(player.global_position)
	var sp := sampler.sample_point(wp.x, wp.z)
	var blight := float(sp.get("blight", 0.0))
	var tier := delta_store.relay_escalation_tier if delta_store != null else 0
	var wind := clock.get_wind_speed() if clock != null else 4.0

	# 1. Dead-calm wildlife duck when a Woodland Being stalks within 36m
	var threat_near := 0.0
	if threats != null:
		for b in threats.active_beings:
			var mode := String(b.get("mode", "observe"))
			if mode in ["stalk", "pursue", "flank", "peek", "investigate"]:
				var bw: Vector3 = b["world_pos"]
				var d := Vector2(bw.x - wp.x, bw.z - wp.z).length()
				if d < 36.0:
					threat_near = maxf(threat_near, clampf(1.0 - (d / 36.0), 0.0, 1.0))
	var target_duck := -11.0 * threat_near
	_silence_duck_db = lerpf(_silence_duck_db, target_duck, clampf(delta * 2.4, 0.02, 1.0))

	# 2. Subterranean pressure drone in blight zones & near Station HF-01
	var hf_prox := 0.0
	if _has_hf01:
		var dhf := Vector2(wp.x - _hf01_pos.x, wp.z - _hf01_pos.z).length()
		hf_prox = clampf(1.0 - (dhf / 130.0), 0.0, 1.0)
	var drone_amt := maxf(clampf((blight - 0.25) / 0.65, 0.0, 0.72), hf_prox * (0.45 + 0.55 * float(tier) / 3.0))
	drone_amt = maxf(drone_amt, threat_near * 0.52)
	if _drone_player != null and _drone_stream != null:
		if drone_amt > 0.04 and not _drone_player.playing:
			_drone_player.play()
		var tgt_db := lerpf(-42.0, -9.0, drone_amt) if drone_amt > 0.04 else -60.0
		_drone_player.volume_db = lerpf(_drone_player.volume_db, tgt_db, clampf(delta * 1.6, 0.015, 1.0))
		_drone_player.pitch_scale = lerpf(0.76, 1.08, drone_amt)

	# 3. Wind-driven wet timber groans in outdoor forest/deadwood
	_timber_cd -= delta
	if _timber_cd <= 0.0 and _timber_stream != null and _timber_player != null and not _timber_player.playing:
		_timber_cd = randf_range(12.0, 26.0) * lerpf(1.2, 0.65, clampf(wind / 14.0, 0.0, 1.0))
		if wind > 3.2 or blight > 0.35:
			var ang := randf_range(0.0, TAU)
			var dist := randf_range(14.0, 32.0)
			_timber_player.global_position = player.global_position + Vector3(cos(ang) * dist, randf_range(1.8, 5.5), sin(ang) * dist)
			_timber_player.stream = _timber_stream
			_timber_player.pitch_scale = randf_range(0.76, 1.12)
			_timber_player.volume_db = lerpf(-16.0, -7.0, clampf(wind / 14.0, 0.25, 1.0)) - indoor_factor * 8.0
			_timber_player.play()

	# 4. Distant tower guy-wire / steel gate pings near relays, gates, and HF-01
	_ping_cd -= delta
	if _ping_cd <= 0.0 and _ping_stream != null and _ping_player != null and not _ping_player.playing and _blueprint != null:
		_ping_cd = randf_range(11.0, 24.0) * lerpf(1.15, 0.60, float(tier) / 3.0)
		var best_st_p := Vector3.ZERO
		var best_d := 88.0
		for st in _blueprint.structures:
			var k := int(st.get("kind", -1))
			if k in [WorldBlueprint.StructureKind.RELAY_TOWER, WorldBlueprint.StructureKind.QUARANTINE_GATE, WorldBlueprint.StructureKind.FINALE_CACHE]:
				var sp_pos: Vector3 = st["pos"]
				var dd := Vector2(wp.x - sp_pos.x, wp.z - sp_pos.z).length()
				if dd < best_d:
					best_d = dd
					best_st_p = sp_pos
		if best_d < 88.0:
			_ping_player.global_position = origin.world_to_local(best_st_p) + Vector3(randf_range(-2.5, 2.5), randf_range(4.0, 12.0), randf_range(-2.5, 2.5))
			_ping_player.stream = _ping_stream
			_ping_player.pitch_scale = randf_range(0.78, 1.18)
			_ping_player.volume_db = lerpf(-5.0, -20.0, best_d / 88.0) - indoor_factor * 5.0
			_ping_player.play()

	# 5. Subtle sheltered cabin rain drips & roof cooling ticks
	_drip_cd -= delta
	if _drip_cd <= 0.0 and indoor_factor > 0.52 and _drip_stream != null and _drip_player != null and not _drip_player.playing:
		_drip_cd = randf_range(3.8, 9.5)
		_drip_player.global_position = player.global_position + Vector3(randf_range(-2.4, 2.4), randf_range(1.4, 2.6), randf_range(-2.4, 2.4))
		_drip_player.stream = _drip_stream
		_drip_player.pitch_scale = randf_range(0.88, 1.24)
		_drip_player.volume_db = randf_range(-16.0, -10.5)
		_drip_player.play()
