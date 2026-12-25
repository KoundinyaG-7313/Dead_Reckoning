class_name AudioOcclusion
extends RefCounted

# Performs line-of-sight physics raycasts from listener ears to 3D emitters and
# smoothly applies low-pass cutoff and attenuation for pooled SFX and generators.

var _occ_timer: float = 0.0


static func sample_occlusion_to(
	player: ThirdPersonPlayer,
	listener: AudioListener3D,
	source_local_pos: Vector3
) -> float:
	if player == null or not is_instance_valid(player) or player.get_world_3d() == null:
		return 0.0
	var space := player.get_world_3d().direct_space_state
	if space == null:
		return 0.0
	var from_p: Vector3 = AudioListenerSync.get_listener_local_pos(listener, player)
	var dir: Vector3 = source_local_pos - from_p
	var dist: float = dir.length()
	if dist < 1.2:
		return 0.0
	var to_p: Vector3 = from_p + dir.normalized() * (dist - 0.85)
	var exclude: Array[RID] = [player.get_rid()]
	for _attempt in range(3):
		var q := PhysicsRayQueryParameters3D.create(from_p, to_p)
		q.exclude = exclude
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			return 0.0
		var col: Object = hit.get("collider", null)
		if col is Node and (col as Node).has_meta("interact_type"):
			exclude.append(hit["rid"])
			continue
		return 1.0
	return 0.0


func step_spatial_occlusion(
	delta: float,
	player: ThirdPersonPlayer,
	pool: AudioPool,
	gen_hum_players: Dictionary
) -> void:
	_occ_timer -= delta
	var run_rays: bool = (_occ_timer <= 0.0)
	if run_rays:
		_occ_timer = 0.14
	var lerp_t: float = clampf(delta * 8.0, 0.04, 1.0)

	for i in range(pool.sfx_pool.size()):
		var p3: AudioStreamPlayer3D = pool.sfx_pool[i]
		if p3 == null or not is_instance_valid(p3) or not p3.playing:
			continue
		var meta: Dictionary = pool.sfx_pool_meta[i]
		if run_rays:
			meta["tgt_occ"] = sample_occlusion_to(player, pool.listener, p3.global_position)
		var cur_occ: float = lerpf(float(meta.get("occ", 0.0)), float(meta.get("tgt_occ", 0.0)), lerp_t)
		meta["occ"] = cur_occ
		pool.sfx_pool_meta[i] = meta
		p3.attenuation_filter_cutoff_hz = lerpf(6200.0, 1050.0, cur_occ)
		p3.volume_db = float(meta.get("base_vol", 0.0)) - 7.5 * cur_occ

	var dead_sids: Array = []
	for sid in gen_hum_players:
		var rec: Dictionary = gen_hum_players[sid]
		var gp = rec.get("player", null)
		if gp == null or not is_instance_valid(gp):
			dead_sids.append(sid)
			continue
		var gp3 := gp as AudioStreamPlayer3D
		if run_rays:
			rec["tgt_occ"] = sample_occlusion_to(player, pool.listener, gp3.global_position)
		var g_occ: float = lerpf(float(rec.get("occ", 0.0)), float(rec.get("tgt_occ", 0.0)), lerp_t)
		rec["occ"] = g_occ
		gen_hum_players[sid] = rec
		gp3.attenuation_filter_cutoff_hz = lerpf(4200.0, 880.0, g_occ)
		gp3.volume_db = -14.0 - 8.5 * g_occ
	for dsid in dead_sids:
		gen_hum_players.erase(dsid)
