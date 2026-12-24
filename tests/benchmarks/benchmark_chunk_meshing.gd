extends SceneTree

# Reproducible benchmark for ChunkMesher.build_chunk_data across LOD 0/1/2 with and without collision.

const WORLD_SEED: int = 4041994
const ITERATIONS_PER_LOD: int = 12
const OUT_PATH: String = "res://Docs/devlogs/benchmark_chunk_meshing.json"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var bp := WorldBlueprint.new(WORLD_SEED)
	var smp := TerrainSampler.new(bp)
	var lod_results: Dictionary = {}

	for cfg in [
		{"label": "lod0_col", "lod": 0, "col": true},
		{"label": "lod0_nocol", "lod": 0, "col": false},
		{"label": "lod1_nocol", "lod": 1, "col": false},
		{"label": "lod2_nocol", "lod": 2, "col": false},
	]:
		var times_ms: Array[float] = []
		var tri_count := 0
		var col_faces := 0
		for i in range(ITERATIONS_PER_LOD):
			var cx := -4 + (i % 6)
			var cz := -4 + (i / 6)
			var t0 := Time.get_ticks_usec()
			var d := ChunkMesher.build_chunk_data(smp, cx, cz, int(cfg["lod"]), bool(cfg["col"]), {})
			var dt := float(Time.get_ticks_usec() - t0) / 1000.0
			times_ms.append(dt)
			if i == 0:
				var ma: Array = d.get("mesh_arrays", [])
				if ma.size() > Mesh.ARRAY_INDEX and ma[Mesh.ARRAY_INDEX] is PackedInt32Array:
					tri_count = (ma[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				var cf = d.get("col_faces", d.get("collision_faces", PackedVector3Array()))
				if cf is PackedVector3Array:
					col_faces = (cf as PackedVector3Array).size() / 3
		lod_results[String(cfg["label"])] = {
			"lod": int(cfg["lod"]),
			"grid": ChunkMesher.get_grid_for_lod(int(cfg["lod"])),
			"collision": bool(cfg["col"]),
			"triangles": tri_count,
			"collision_faces": col_faces,
			"time_ms": _stats(times_ms),
		}

	var result := {
		"benchmark": "chunk_meshing",
		"godot_version": Engine.get_version_info().get("string", "unknown"),
		"processor": OS.get_processor_name(),
		"gpu": RenderingServer.get_video_adapter_name() if RenderingServer.get_video_adapter_name() != "" else "headless_dummy",
		"ram_physical_mb": int(float(OS.get_memory_info().get("physical", 0)) / (1024.0 * 1024.0)),
		"renderer": ProjectSettings.get_setting("rendering/renderer/rendering_method", "unknown"),
		"display_driver": DisplayServer.get_name(),
		"world_seed": WORLD_SEED,
		"chunk_size_m": WorldBlueprint.CHUNK_SIZE,
		"iterations_per_lod": ITERATIONS_PER_LOD,
		"lods": lod_results,
		"static_mem_peak_mb": snappedf(float(Performance.get_monitor(Performance.MEMORY_STATIC_MAX)) / (1024.0 * 1024.0), 0.01),
	}
	print("[BENCH_MESHING] ", JSON.stringify(result))
	_save_json(result)
	quit(0)


func _stats(arr: Array[float]) -> Dictionary:
	var s: Array[float] = arr.duplicate()
	s.sort()
	var n: int = s.size()
	var total: float = 0.0
	for v in s:
		total += v
	return {
		"avg": snappedf(total / float(maxi(1, n)), 0.01),
		"median": snappedf(float(s[n / 2]), 0.01),
		"p95": snappedf(float(s[mini(n - 1, int(float(n) * 0.95))]), 0.01),
	}


func _save_json(data: Dictionary) -> void:
	var tag := OS.get_environment("BENCH_OUT_TAG")
	var path := OUT_PATH if tag == "" else OUT_PATH.replace(".json", "_" + tag + ".json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "\t") + "\n")
		f.close()
