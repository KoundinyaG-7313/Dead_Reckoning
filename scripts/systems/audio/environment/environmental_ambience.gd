class_name EnvironmentalAmbience
extends RefCounted

# Evaluates overhead shelter occlusion for bus low-pass/reverb muffling and
# tracks the nearest river channel for spatial rushing water playback.

var _indoor_factor: float = 0.0
var _indoor_target: float = 0.0
var _ray_timer: float = 0.0
var _river_occ: float = 0.0
var _river_pos_valid: bool = false


func get_indoor_factor() -> float:
	return _indoor_factor


func is_sheltered() -> bool:
	return _indoor_factor > 0.5


func step_shelter_and_critical_muffle(
	delta: float,
	force_sheltered: bool,
	player: ThirdPersonPlayer,
	inventory: SurvivalInventory,
	dread_level: float,
	pool: AudioPool
) -> void:
	if force_sheltered:
		_indoor_target = 1.0
	else:
		_ray_timer -= delta
		if _ray_timer <= 0.0:
			_ray_timer = 0.25
			var space := player.get_world_3d().direct_space_state if player.get_world_3d() != null else null
			if space != null:
				var from_p: Vector3 = player.global_position + Vector3(0.0, 1.5, 0.0)
				var rays: Array[Vector3] = [
					Vector3(0.0, 8.0, 0.0),
					Vector3(4.5, 5.5, 0.0),
					Vector3(-4.5, 5.5, 0.0),
					Vector3(0.0, 5.5, 4.5),
					Vector3(0.0, 5.5, -4.5),
				]
				var hits: float = 0.0
				for off in rays:
					var q := PhysicsRayQueryParameters3D.create(from_p, from_p + off)
					q.exclude = [player.get_rid()]
					if not space.intersect_ray(q).is_empty():
						hits += 1.0
				_indoor_target = clampf(hits / float(rays.size()), 0.0, 1.0)
				if hits >= 1.0:
					var q_up := PhysicsRayQueryParameters3D.create(from_p, from_p + Vector3(0.0, 8.0, 0.0))
					q_up.exclude = [player.get_rid()]
					if not space.intersect_ray(q_up).is_empty():
						_indoor_target = maxf(_indoor_target, 0.78)

	_indoor_factor = lerpf(_indoor_factor, _indoor_target, clampf(delta * 4.5, 0.02, 1.0))

	var crit_muffle: float = 0.0
	if inventory != null and inventory.health < 25.0:
		crit_muffle = maxf(crit_muffle, clampf((25.0 - inventory.health) / 20.0, 0.0, 1.0))
	if dread_level > 0.70:
		crit_muffle = maxf(crit_muffle, clampf((dread_level - 0.70) / 0.30, 0.0, 1.0))

	var muffle: float = maxf(_indoor_factor, crit_muffle * 0.85)
	if pool.amb_lpf != null:
		pool.amb_lpf.cutoff_hz = lerpf(20500.0, 1250.0, muffle)
	if pool.wx_lpf != null:
		pool.wx_lpf.cutoff_hz = lerpf(20500.0, 840.0, muffle)
	if pool.foot_rev != null:
		pool.foot_rev.wet = lerpf(0.0, 0.22, _indoor_factor)
	if pool.sfx_rev != null:
		pool.sfx_rev.wet = lerpf(0.0, 0.24, _indoor_factor)


func step_river_spatial(
	delta: float,
	player: ThirdPersonPlayer,
	sampler: TerrainSampler,
	origin: FloatingOrigin,
	pool: AudioPool
) -> void:
	if pool.river_player == null or not is_instance_valid(pool.river_player) or sampler == null or origin == null:
		return
	var fade_t: float = clampf(delta * 2.2, 0.02, 1.0)
	var shelter_att: float = -7.5 * _indoor_factor
	var wp: Vector3 = origin.local_to_world(player.global_position)
	var rinfo: Dictionary = sampler.get_river_info(wp.x, wp.z)
	var rdist: float = float(rinfo.get("dist", 9999.0))
	if rdist < 75.0:
		var cp: Vector2 = rinfo.get("closest", Vector2(wp.x, wp.z))
		var sp_r: Dictionary = sampler.sample_point(cp.x, cp.y)
		var water_y: float = float(sp_r.get("river_water_y", wp.y - 0.5))
		var tgt_world := Vector3(cp.x, water_y + 0.35, cp.y)
		var tgt_local: Vector3 = origin.world_to_local(tgt_world)
		if not _river_pos_valid or pool.river_player.global_position.distance_to(tgt_local) > 35.0:
			pool.river_player.global_position = tgt_local
			_river_pos_valid = true
		else:
			pool.river_player.global_position = pool.river_player.global_position.lerp(tgt_local, clampf(delta * 6.0, 0.05, 1.0))
		_river_occ = lerpf(_river_occ, AudioOcclusion.sample_occlusion_to(player, pool.listener, pool.river_player.global_position), clampf(delta * 5.0, 0.04, 1.0))
		pool.river_player.attenuation_filter_cutoff_hz = lerpf(5800.0, 950.0, maxf(_river_occ, _indoor_factor * 0.75))
		var r_vol: float = lerpf(0.0, -34.0, clampf(rdist / 75.0, 0.0, 1.0)) + shelter_att * 0.5 - _river_occ * 6.0
		pool.river_player.volume_db = lerpf(pool.river_player.volume_db, r_vol, fade_t)
		if not pool.river_player.playing:
			pool.river_player.play()
	else:
		_river_pos_valid = false
		pool.river_player.volume_db = lerpf(pool.river_player.volume_db, -60.0, fade_t)
