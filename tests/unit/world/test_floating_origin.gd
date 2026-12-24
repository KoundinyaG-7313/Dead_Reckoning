extends SceneTree

const Assert = preload("res://tests/test_assert.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var a := Assert.new("test_floating_origin")
	var fo := FloatingOrigin.new()
	fo.shift_threshold_m = 256.0
	root.add_child(fo)

	var node_a := Node3D.new()
	var node_b := Node3D.new()
	var node_c := Node3D.new()
	root.add_child(node_a)
	root.add_child(node_b)
	root.add_child(node_c)

	node_a.global_position = Vector3(10.0, 5.0, -12.0)
	node_b.global_position = Vector3(320.0, 17.5, -290.0)
	node_c.global_position = Vector3(-44.0, -3.0, 129.0)

	var rel_ab_before: Vector3 = node_b.global_position - node_a.global_position
	var rel_ac_before: Vector3 = node_c.global_position - node_a.global_position
	var world_b_before: Vector3 = fo.local_to_world(node_b.global_position)

	var signal_log: Array[Vector3] = []
	fo.origin_shifted.connect(func(delta: Vector3, _oc: Vector2i) -> void:
		signal_log.append(delta)
	)

	# Sub-threshold move does not shift
	var no_shift: Vector3 = fo.check_and_shift(Vector3(250.0, 0.0, -250.0), [node_a, node_b, node_c])
	a.eq(no_shift, Vector3.ZERO, "no shift under threshold")
	a.eq(fo.total_shifts, 0, "total_shifts remains 0")

	# Super-threshold move snaps strictly to 128 m multiples
	var shift1: Vector3 = fo.check_and_shift(node_b.global_position, [node_a, node_b, node_c])
	a.is_true(shift1 != Vector3.ZERO, "shift triggered past threshold")
	a.near(fposmod(absf(shift1.x), 128.0), 0.0, 0.0001, "shift X quantized to 128 m")
	a.near(fposmod(absf(shift1.z), 128.0), 0.0, 0.0001, "shift Z quantized to 128 m")
	a.near(shift1.y, 0.0, 0.0001, "shift Y strictly zero")
	a.eq(signal_log.size(), 1, "origin_shifted emitted once")

	# Relative object positions preserved exactly
	var rel_ab_after: Vector3 = node_b.global_position - node_a.global_position
	var rel_ac_after: Vector3 = node_c.global_position - node_a.global_position
	a.is_true(rel_ab_after.distance_to(rel_ab_before) < 0.0001, "relative A-B preserved")
	a.is_true(rel_ac_after.distance_to(rel_ac_before) < 0.0001, "relative A-C preserved")

	# World position of tracked node unchanged after shift
	var world_b_after: Vector3 = fo.local_to_world(node_b.global_position)
	a.is_true(world_b_after.distance_to(world_b_before) < 0.0001, "world position invariant under shift")

	# Multiple chained shifts (simulating long hike across chunk boundaries)
	for step in range(5):
		node_b.global_position += Vector3(-310.0, 0.0, 410.0)
		fo.check_and_shift(node_b.global_position, [node_a, node_b, node_c])
	a.is_true((node_c.global_position - node_a.global_position).distance_to(rel_ac_before) < 0.001, "relative A-C preserved across 6 shifts")

	node_a.free()
	node_b.free()
	node_c.free()
	fo.free()
	a.finish(self)
