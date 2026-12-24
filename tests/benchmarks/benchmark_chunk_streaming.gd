extends SceneTree

# Reproducible benchmark for ChunkStreamer preload, worker throughput, commits, and unload memory.

const WORLD_SEED: int = 4041994
const OUT_PATH: String = "res://Docs/devlogs/benchmark_chunk_streaming.json"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var bp := WorldBlueprint.new(WORLD_SEED)
	var smp := TerrainSampler.new(bp)
	var origin := FloatingOrigin.new()
	var streamer := ChunkStreamer.new()
	root.add_child(origin)
	root.add_child(streamer)
	var focus := Vector3(bp.crash_site_pos.x, smp.get_height(bp.crash_site_pos.x, bp.crash_site_pos.z), bp.crash_site_pos.z)
	origin.set_origin_to_world_pos(focus)
	streamer.setup(smp, origin, focus)

	var mem_before := float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)
	var t0 := Time.get_ticks_usec()
	var stats := streamer.preload_initial_chunks(focus)
	var preload_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var mem_loaded := float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)

	# Simulate rapid jump to force full unload/clear
	var u0 := Time.get_ticks_usec()
	streamer.clear_all_chunks()
	var unload_ms := float(Time.get_ticks_usec() - u0) / 1000.0
	var mem_after := float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)

	var result := {
		"benchmark": "chunk_streaming",
		"godot_version": Engine.get_version_info().get("string", "unknown"),
		"processor": OS.get_processor_name(),
		"gpu": RenderingServer.get_video_adapter_name() if RenderingServer.get_video_adapter_name() != "" else "headless_dummy",
		"ram_physical_mb": int(float(OS.get_memory_info().get("physical", 0)) / (1024.0 * 1024.0)),
		"renderer": ProjectSettings.get_setting("rendering/renderer/rendering_method", "unknown"),
		"display_driver": DisplayServer.get_name(),
		"world_seed": WORLD_SEED,
		"chunk_size_m": WorldBlueprint.CHUNK_SIZE,
		"load_radius_chunks": streamer.load_radius_chunks,
		"lod0_radius_chunks": streamer.lod0_radius_chunks,
		"lod1_radius_chunks": streamer.lod1_radius_chunks,
		"physics_radius_chunks": streamer.physics_radius_chunks,
		"chunks_loaded": int(stats.get("chunks_loaded", 0)),
		"preload_wall_ms": snappedf(preload_ms, 0.01),
		"preload_stats": stats,
		"unload_all_ms": snappedf(unload_ms, 0.01),
		"static_mem_before_mb": snappedf(mem_before, 0.01),
		"static_mem_loaded_mb": snappedf(mem_loaded, 0.01),
		"static_mem_after_unload_mb": snappedf(mem_after, 0.01),
		"static_mem_peak_mb": snappedf(float(Performance.get_monitor(Performance.MEMORY_STATIC_MAX)) / (1024.0 * 1024.0), 0.01),
	}
	print("[BENCH_STREAMING] ", JSON.stringify(result))
	_save_json(result)
	quit(0)


func _save_json(data: Dictionary) -> void:
	var tag := OS.get_environment("BENCH_OUT_TAG")
	var path := OUT_PATH if tag == "" else OUT_PATH.replace(".json", "_" + tag + ".json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "\t") + "\n")
		f.close()
