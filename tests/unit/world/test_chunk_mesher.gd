extends SceneTree

const Assert = preload("res://tests/test_assert.gd")


func _initialize() -> void:
	var a := Assert.new("test_chunk_mesher")
	var bp := WorldBlueprint.new(4041994)
	var sampler := TerrainSampler.new(bp)

	var d0: Dictionary = ChunkMesher.build_chunk_data(sampler, 0, 0, 0, true)
	var res0 := ChunkGenResult.from_dict(1, Vector2i(0, 0), 0, d0)
	a.is_true(res0.valid, "LOD0 ChunkGenResult valid: %s" % res0.error_message)

	var ma: Array = d0["mesh_arrays"]
	var verts: PackedVector3Array = ma[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = ma[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = ma[Mesh.ARRAY_INDEX]
	var col_faces: PackedVector3Array = d0["col_faces"]

	var stride: int = ChunkMesher.get_grid_for_lod(0) + 1
	var expected_verts: int = stride * stride + stride * 4
	a.eq(verts.size(), expected_verts, "LOD0 vertex count includes 4 edge skirts")
	a.eq(norms.size(), expected_verts, "LOD0 normal count matches vertices")
	a.eq(indices.size() % 3, 0, "index buffer divisible by 3")
	a.eq(col_faces.size(), 64 * 64 * 6, "collision faces exclude skirts")

	for i in range(0, indices.size(), 3):
		var i0: int = indices[i]
		var i1: int = indices[i + 1]
		var i2: int = indices[i + 2]
		a.is_true(i0 >= 0 and i0 < verts.size() and i1 >= 0 and i1 < verts.size() and i2 >= 0 and i2 < verts.size(), "index in range")
		if i < 60:
			var e1: Vector3 = verts[i1] - verts[i0]
			var e2: Vector3 = verts[i2] - verts[i0]
			var fn: Vector3 = e2.cross(e1)
			a.is_true(fn.y > 0.0, "surface triangle winding yields +Y outward normal")

	for v in range(0, verts.size(), 37):
		a.is_finite_v3(verts[v], "vertex finite")
		a.is_finite_v3(norms[v], "normal finite")
		a.near(norms[v].length(), 1.0, 0.01, "normal unit length")

	# Boundary continuity between adjacent chunks (0, 0) east edge and (1, 0) west edge
	var d_east: Dictionary = ChunkMesher.build_chunk_data(sampler, 1, 0, 0, false)
	var v0: PackedVector3Array = d0["mesh_arrays"][Mesh.ARRAY_VERTEX]
	var ve: PackedVector3Array = d_east["mesh_arrays"][Mesh.ARRAY_VERTEX]
	var max_seam_err: float = 0.0
	for gz in range(stride):
		var h_left: float = v0[gz * stride + 64].y
		var h_right: float = ve[gz * stride + 0].y
		max_seam_err = maxf(max_seam_err, absf(h_left - h_right))
	a.near(max_seam_err, 0.0, 0.001, "adjacent chunk edge heights match exactly")

	# LOD1 and LOD2 validity
	var d1: Dictionary = ChunkMesher.build_chunk_data(sampler, 0, 0, 1, false)
	var d2: Dictionary = ChunkMesher.build_chunk_data(sampler, 0, 0, 2, false)
	a.is_true(ChunkGenResult.from_dict(2, Vector2i(0, 0), 1, d1).valid, "LOD1 valid")
	a.is_true(ChunkGenResult.from_dict(3, Vector2i(0, 0), 2, d2).valid, "LOD2 valid")
	a.eq((d1["col_faces"] as PackedVector3Array).size(), 0, "no collision faces when build_collision=false")

	a.finish(self)
