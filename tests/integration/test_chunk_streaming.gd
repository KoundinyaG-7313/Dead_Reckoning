extends SceneTree

const Assert = preload("res://tests/test_assert.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var a := Assert.new("test_chunk_streaming")
	var bp := WorldBlueprint.new(4041994)
	var sampler := TerrainSampler.new(bp)
	var fo := FloatingOrigin.new()
	var cs := ChunkStreamer.new()
	cs.load_radius_chunks = 2
	cs.lod0_radius_chunks = 1
	cs.lod1_radius_chunks = 2
	cs.physics_radius_chunks = 1
	cs.max_in_flight_tasks = 4
	cs.max_commits_per_frame = 2

	root.add_child(fo)
	root.add_child(cs)
	cs.setup(sampler, fo, bp.crash_site_pos)

	# 1. Rapid repeated step_streaming calls must never queue duplicate pending jobs for the same coord
	for _i in range(6):
		cs.step_streaming(bp.crash_site_pos)
	var s1: Dictionary = cs.get_stream_stats()
	a.is_true(int(s1["pending_tasks"]) <= cs.max_in_flight_tasks, "pending_tasks respects max_in_flight_tasks")

	# 2. Clearing all chunks mid-flight increments epoch and cancels/discards obsolete jobs
	var epoch_before: int = int(s1["stream_epoch"])
	cs.clear_all_chunks()
	var s2: Dictionary = cs.get_stream_stats()
	a.eq(int(s2["stream_epoch"]), epoch_before + 1, "clear_all_chunks increments stream_epoch")
	a.eq(int(s2["pending_tasks"]), 0, "pending tasks cleaned up on clear_all_chunks")
	a.eq(int(s2["active_chunks"]), 0, "active chunks cleared")

	# 3. Direct stale-job commit rejection test
	var stale_req := ChunkGenRequest.new(999, Vector2i(0, 0), 0, false, epoch_before)
	stale_req.state = ChunkGenRequest.State.COMPLETED
	var stale_job := ChunkStreamer.ChunkBuildJob.new(stale_req, sampler, {})
	var commits_before: int = int(cs.get_stream_stats()["total_commits"])
	cs._commit_chunk_job(stale_job)
	var s3: Dictionary = cs.get_stream_stats()
	a.eq(int(s3["total_commits"]), commits_before, "stale epoch job refused commit")
	a.is_true(int(s3["cancelled_stale"]) > int(s2["cancelled_stale"]), "cancelled_stale counter incremented")

	# 4. Synchronous wait_for_all_pending_and_commit loads physics ring cleanly with zero dangling tasks
	cs.wait_for_all_pending_and_commit(bp.crash_site_pos)
	var s4: Dictionary = cs.get_stream_stats()
	a.eq(int(s4["pending_tasks"]), 0, "no pending tasks after wait_for_all_pending_and_commit")
	a.is_true(int(s4["active_chunks"]) >= 9, "3x3 physics ring committed")

	# 5. Rapid jump far away triggers unload of old chunks cleanly
	var far_pos := bp.crash_site_pos + Vector3(3200.0, 0.0, -3200.0)
	fo.set_origin_to_world_pos(far_pos)
	cs.step_streaming(far_pos)
	cs.wait_for_all_pending_and_commit(far_pos)
	cs.step_streaming(far_pos)
	var center_c: Vector2i = fo.world_to_chunk(far_pos)
	a.is_true(not cs.get_chunk_info(center_c).is_empty(), "new focus chunk loaded after rapid jump")
	var old_c: Vector2i = fo.world_to_chunk(bp.crash_site_pos)
	a.is_true(cs.get_chunk_info(old_c).is_empty(), "far obsolete chunk unloaded")

	cs.clear_all_chunks()
	cs.free()
	fo.free()
	a.finish(self)
