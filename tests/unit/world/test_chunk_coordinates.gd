extends SceneTree

const Assert = preload("res://tests/test_assert.gd")


func _initialize() -> void:
	var a := Assert.new("test_chunk_coordinates")
	var fo := FloatingOrigin.new()
	root.add_child(fo)

	a.eq(fo.world_to_chunk(Vector3(0.0, 10.0, 0.0)), Vector2i(0, 0), "origin maps to chunk (0,0)")
	a.eq(fo.world_to_chunk(Vector3(127.99, 0.0, 127.99)), Vector2i(0, 0), "upper edge inside (0,0)")
	a.eq(fo.world_to_chunk(Vector3(128.0, 0.0, 0.0)), Vector2i(1, 0), "exact +128 boundary maps to (1,0)")
	a.eq(fo.world_to_chunk(Vector3(-0.01, 0.0, -0.01)), Vector2i(-1, -1), "negative side maps to (-1,-1)")
	a.eq(fo.world_to_chunk(Vector3(-128.0, 0.0, -128.0)), Vector2i(-1, -1), "exact -128 maps to (-1,-1)")
	a.eq(fo.world_to_chunk(Vector3(-128.01, 0.0, -256.01)), Vector2i(-2, -3), "negative multi-chunk indexing")

	# Bucket coordinate check (512 m buckets)
	var bp := WorldBlueprint.new(4041994)
	a.eq(bp.get_bucket_key(0.0, 0.0), Vector2i(0, 0), "bucket (0,0)")
	a.eq(bp.get_bucket_key(-0.1, 512.0), Vector2i(-1, 1), "negative/positive bucket seam")
	a.eq(bp.get_bucket_key(31999.0, -32000.0), Vector2i(62, -63), "basin extremes bucket key")

	# Round-trip world <-> local with non-zero origin_chunk
	fo.set_origin_to_world_pos(Vector3(-1400.0, 42.0, 2600.0))
	var sample_world := Vector3(135.5, 88.25, -490.75)
	var local_p: Vector3 = fo.world_to_local(sample_world)
	var back_world: Vector3 = fo.local_to_world(local_p)
	a.near(back_world.x, sample_world.x, 0.0001, "round-trip X")
	a.near(back_world.y, sample_world.y, 0.0001, "round-trip Y unchanged")
	a.near(back_world.z, sample_world.z, 0.0001, "round-trip Z")

	# Chunk local origin matches world_to_local of chunk corner
	var corner_local: Vector3 = fo.chunk_to_local_origin(5, -3)
	var corner_expected: Vector3 = fo.world_to_local(Vector3(5.0 * 128.0, 0.0, -3.0 * 128.0))
	a.near(corner_local.x, corner_expected.x, 0.0001, "chunk_to_local_origin X")
	a.near(corner_local.z, corner_expected.z, 0.0001, "chunk_to_local_origin Z")

	fo.free()
	a.finish(self)
