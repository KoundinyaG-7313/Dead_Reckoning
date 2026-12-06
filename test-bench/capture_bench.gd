extends SceneTree

const OUT_DIR := "res://test-bench/renders"
var _sv: SubViewport
var _bench: Node3D


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	call_deferred("_run")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _snap(name: String, pos: Vector3, look: Vector3, fov: float = 55.0) -> void:
	var cam: Camera3D = _bench.get("_cam") as Camera3D
	cam.fov = fov
	cam.position = pos
	cam.look_at(look, Vector3.UP)
	var eul: Vector3 = cam.rotation
	_bench.set("_yaw", eul.y)
	_bench.set("_pitch", eul.x)
	await _wait_frames(4)
	await RenderingServer.frame_post_draw
	var img := _sv.get_texture().get_image()
	if img != null:
		var path := ProjectSettings.globalize_path(OUT_DIR.path_join(name))
		img.save_png(path)
		print("[BENCH] Saved ", path)


func _run() -> void:
	_sv = SubViewport.new()
	_sv.size = Vector2i(1920, 1080)
	_sv.own_world_3d = true
	_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sv.use_taa = true
	_sv.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	root.add_child(_sv)

	var ps: PackedScene = load("res://test-bench/AssetTestBench.tscn")
	_bench = ps.instantiate() as Node3D
	_sv.add_child(_bench)
	await _wait_frames(8)

	await _snap("01_bench_overview.png", Vector3(0.0, 7.0, 15.0), Vector3(0.0, 3.2, -8.5), 62.0)
	await _snap("02_trees_old_vs_new.png", Vector3(1.5, 5.2, 6.5), Vector3(4.0, 5.0, -14.0), 60.0)
	await _snap("03_new_fir_trees_closeup.png", Vector3(14.5, 4.8, -1.5), Vector3(15.5, 5.8, -14.0), 56.0)
	await _snap("04_new_alan_wake_props.png", Vector3(12.5, 2.8, 7.2), Vector3(13.0, 1.0, -1.5), 52.0)

	quit(0)
