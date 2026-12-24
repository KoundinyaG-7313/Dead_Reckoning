extends SceneTree

# Reproducible benchmark for TerrainSampler.sample_point and spatial bucket queries.
# Outputs structured JSON metrics including average, median, p95, and peak static memory.

const WORLD_SEED: int = 4041994
const ITERATIONS: int = 4000
const OUT_PATH: String = "res://Docs/devlogs/benchmark_terrain_sampling.json"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var t_bp0 := Time.get_ticks_usec()
	var bp := WorldBlueprint.new(WORLD_SEED)
	var bp_ms := float(Time.get_ticks_usec() - t_bp0) / 1000.0
	var smp := TerrainSampler.new(bp)

	var rng := RandomNumberGenerator.new()
	rng.seed = 19981024

	var sample_us: Array[float] = []
	sample_us.resize(ITERATIONS)
	var query_us: Array[float] = []
	query_us.resize(ITERATIONS)
	var acc := 0.0

	# Warmup
	for _w in range(200):
		var wx := rng.randf_range(-20000.0, 20000.0)
		var wz := rng.randf_range(-20000.0, 20000.0)
		acc += float(smp.sample_point(wx, wz).get("height", 0.0))

	for i in range(ITERATIONS):
		var wx := rng.randf_range(-24000.0, 24000.0)
		var wz := rng.randf_range(-24000.0, 24000.0)
		var t0 := Time.get_ticks_usec()
		var sp := smp.sample_point(wx, wz)
		sample_us[i] = float(Time.get_ticks_usec() - t0)
		acc += float(sp.get("height", 0.0))

		var q0 := Time.get_ticks_usec()
		var ri := smp.get_road_info(wx, wz)
		var vi := smp.get_river_info(wx, wz)
		query_us[i] = float(Time.get_ticks_usec() - q0)
		acc += float(ri.get("road_dist", 0.0)) + float(vi.get("dist", 0.0))

	var result := {
		"benchmark": "terrain_sampling",
		"godot_version": Engine.get_version_info().get("string", "unknown"),
		"processor": OS.get_processor_name(),
		"gpu": RenderingServer.get_video_adapter_name() if RenderingServer.get_video_adapter_name() != "" else "headless_dummy",
		"ram_physical_mb": int(float(OS.get_memory_info().get("physical", 0)) / (1024.0 * 1024.0)),
		"renderer": ProjectSettings.get_setting("rendering/renderer/rendering_method", "unknown"),
		"display_driver": DisplayServer.get_name(),
		"world_seed": WORLD_SEED,
		"chunk_size_m": WorldBlueprint.CHUNK_SIZE,
		"iterations": ITERATIONS,
		"blueprint_gen_ms": snappedf(bp_ms, 0.01),
		"sample_point_ms": _stats_ms(sample_us),
		"spatial_query_ms": _stats_ms(query_us),
		"static_mem_peak_mb": snappedf(float(Performance.get_monitor(Performance.MEMORY_STATIC_MAX)) / (1024.0 * 1024.0), 0.01),
		"checksum": snappedf(acc, 0.01),
	}
	print("[BENCH_TERRAIN] ", JSON.stringify(result))
	_save_json(result)
	quit(0)


func _stats_ms(us_arr: Array[float]) -> Dictionary:
	var sorted: Array[float] = us_arr.duplicate()
	sorted.sort()
	var n: int = sorted.size()
	var sum: float = 0.0
	for v in sorted:
		sum += v
	var avg_ms: float = (sum / float(maxi(1, n))) / 1000.0
	var med_ms: float = float(sorted[n / 2]) / 1000.0
	var p95_ms: float = float(sorted[mini(n - 1, int(float(n) * 0.95))]) / 1000.0
	return {
		"avg": snappedf(avg_ms, 0.0001),
		"median": snappedf(med_ms, 0.0001),
		"p95": snappedf(p95_ms, 0.0001),
	}


func _save_json(data: Dictionary) -> void:
	var tag := OS.get_environment("BENCH_OUT_TAG")
	var path := OUT_PATH if tag == "" else OUT_PATH.replace(".json", "_" + tag + ".json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "\t") + "\n")
		f.close()
