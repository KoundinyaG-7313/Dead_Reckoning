extends SceneTree

const SCRATCH := "/home/koundinyag/.gemini/antigravity/brain/57a3b2ee-c08f-4c17-9d3a-25b6aaeb1a10/scratch/ph_trees"
const OUT_DIR := "res://assets/models/trees_hd/baked"


func _load_gltf_meshes(gltf_path: String) -> Dictionary:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(gltf_path, st)
	if err != OK:
		printerr("[BROADLEAF-BAKE] Failed loading %s err=%d" % [gltf_path, err])
		return {}
	var root := doc.generate_scene(st)
	var out := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			out[String(n.name)] = (n as MeshInstance3D).mesh
		for ch in n.get_children():
			stack.append(ch)
	root.queue_free()
	return out


func _decimate_arrays(arr: Array, target_tris: int, xform: Transform3D = Transform3D.IDENTITY) -> Array:
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var cur_tris := idx.size() / 3

	var final_pos := PackedVector3Array()
	var final_nrm := PackedVector3Array()
	var final_uv := PackedVector2Array()
	var final_idx := PackedInt32Array()

	if cur_tris <= target_tris:
		final_pos.resize(pos.size())
		for i in range(pos.size()):
			final_pos[i] = xform * pos[i]
		final_idx = idx.duplicate()
		if nrm.size() == pos.size():
			final_nrm.resize(nrm.size())
			var nb := xform.basis.inverse().transposed()
			for i in range(nrm.size()):
				final_nrm[i] = (nb * nrm[i]).normalized()
		if uv.size() == pos.size():
			final_uv = uv.duplicate()
	else:
		# Use ImporterMesh.generate_lods to cleanly decimate photogrammetry bark meshes
		var im := ImporterMesh.new()
		var base_arr := []
		base_arr.resize(Mesh.ARRAY_MAX)
		var x_pos := PackedVector3Array()
		x_pos.resize(pos.size())
		for i in range(pos.size()):
			x_pos[i] = xform * pos[i]
		base_arr[Mesh.ARRAY_VERTEX] = x_pos
		if nrm.size() == pos.size():
			var x_nrm := PackedVector3Array()
			x_nrm.resize(nrm.size())
			var nb := xform.basis.inverse().transposed()
			for i in range(nrm.size()):
				x_nrm[i] = (nb * nrm[i]).normalized()
			base_arr[Mesh.ARRAY_NORMAL] = x_nrm
		if uv.size() == pos.size():
			base_arr[Mesh.ARRAY_TEX_UV] = uv
		base_arr[Mesh.ARRAY_INDEX] = idx
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, base_arr)
		im.generate_lods(48.0, 25.0, [])
		var am: ArrayMesh = im.get_mesh()
		var rs_d := RenderingServer.mesh_get_surface(am.get_rid(), 0)
		var lods: Array = rs_d.get("lods", [])
		var chosen_idx: PackedInt32Array = idx
		var bytes_per_idx: int = 2 if pos.size() <= 65535 else 4
		if not lods.is_empty():
			var best_score := 999999999
			var best_bytes := PackedByteArray()
			for l in lods:
				var rb: PackedByteArray = l.get("index_data", PackedByteArray())
				var tc := rb.size() / (bytes_per_idx * 3)
				if tc < 80:
					continue
				var sc: int = abs(tc - target_tris)
				if sc < best_score:
					best_score = sc
					best_bytes = rb
			if not best_bytes.is_empty():
				var cnt := best_bytes.size() / bytes_per_idx
				chosen_idx = PackedInt32Array()
				chosen_idx.resize(cnt)
				for i in range(cnt):
					chosen_idx[i] = best_bytes.decode_u16(i * 2) if bytes_per_idx == 2 else best_bytes.decode_u32(i * 4)

		var remap := {}
		var nv_i := 0
		final_idx.resize(chosen_idx.size())
		var has_n := (base_arr[Mesh.ARRAY_NORMAL] != null)
		var has_u := (base_arr[Mesh.ARRAY_TEX_UV] != null)
		var b_pos: PackedVector3Array = base_arr[Mesh.ARRAY_VERTEX]
		var b_nrm: PackedVector3Array = base_arr[Mesh.ARRAY_NORMAL] if has_n else PackedVector3Array()
		var b_uv: PackedVector2Array = base_arr[Mesh.ARRAY_TEX_UV] if has_u else PackedVector2Array()
		for k in range(chosen_idx.size()):
			var ov := chosen_idx[k]
			var nv: int
			if remap.has(ov):
				nv = remap[ov]
			else:
				nv = nv_i
				remap[ov] = nv
				nv_i += 1
				final_pos.append(b_pos[ov])
				if has_n:
					final_nrm.append(b_nrm[ov])
				if has_u:
					final_uv.append(b_uv[ov])
			final_idx[k] = nv

	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = final_pos
	if not final_nrm.is_empty():
		out[Mesh.ARRAY_NORMAL] = final_nrm
	if not final_uv.is_empty():
		out[Mesh.ARRAY_TEX_UV] = final_uv
	out[Mesh.ARRAY_INDEX] = final_idx
	return out


func _sample_points_spaced(verts: PackedVector3Array, count: int, min_dist: float, seed_val: int, xform: Transform3D) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var pts: Array[Vector3] = []
	if verts.is_empty():
		return pts
	var md2 := min_dist * min_dist
	var attempts := 0
	while pts.size() < count and attempts < count * 40:
		attempts += 1
		var p: Vector3 = xform * verts[rng.randi_range(0, verts.size() - 1)]
		var ok := true
		for q in pts:
			if p.distance_squared_to(q) < md2:
				ok = false
				break
		if ok:
			pts.append(p)
	return pts


func _add_sprig_cluster(st: SurfaceTool, center: Vector3, card_sz: float, rng: RandomNumberGenerator) -> void:
	# 3 intersecting crossed/angled V-folded sprig cards at each canopy node for lush volumetric foliage
	for ci in range(2):
		var yaw := rng.randf_range(0.0, TAU)
		var pitch := rng.randf_range(-0.55, 0.55)
		var roll := rng.randf_range(-0.65, 0.65)
		var b := Basis.from_euler(Vector3(pitch, yaw, roll))
		var rx := b.x * (card_sz * 0.5)
		var ry := b.y * (card_sz * 0.54)
		var crease := b.z * (card_sz * 0.12)

		var tl := center - rx + ry - crease
		var tm := center + ry + crease
		var tr := center + rx + ry - crease
		var bl := center - rx - ry - crease
		var bm := center - ry + crease
		var br := center + rx - ry - crease

		var n1 := ((tm - bl).cross(tl - bl)).normalized()
		var n2 := ((br - bm).cross(tr - bm)).normalized()

		# Left half
		st.set_normal(n1); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(tl)
		st.set_normal(n1); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(tm)
		st.set_normal(n1); st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(bm)

		st.set_normal(n1); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(tl)
		st.set_normal(n1); st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(bm)
		st.set_normal(n1); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(bl)

		# Right half
		st.set_normal(n2); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(tm)
		st.set_normal(n2); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(tr)
		st.set_normal(n2); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(br)

		st.set_normal(n2); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(tm)
		st.set_normal(n2); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(br)
		st.set_normal(n2); st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(bm)


func _make_foliage_mat(diff_path: String, nor_path: String, arm_path: String, tint: Color, backlight_c: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = load(diff_path)
	mat.normal_enabled = true
	mat.normal_texture = load(nor_path)
	mat.ao_enabled = true
	mat.ao_texture = load(arm_path)
	mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.roughness_texture = mat.ao_texture
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.roughness = 0.78
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.38
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.backlight_enabled = true
	mat.backlight = backlight_c
	return mat


func _make_bark_mat(diff_path: String, nor_path: String, arm_path: String, tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = load(diff_path)
	mat.normal_enabled = true
	mat.normal_texture = load(nor_path)
	mat.ao_enabled = true
	mat.ao_texture = load(arm_path)
	mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.roughness_texture = mat.ao_texture
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.roughness = 0.92
	return mat


func _bake_canopy_tree(src_mesh: ArrayMesh, surf_trunk: int, surf_branches: int, surf_leaves: int, xform: Transform3D, bark_mat: Material, leaf_mat: Material, num_clusters: int, min_dist: float, card_sz: float, seed_val: int, dst_path: String) -> void:
	var out := ArrayMesh.new()
	for s_idx in [surf_trunk, surf_branches]:
		if s_idx < 0 or s_idx >= src_mesh.get_surface_count():
			continue
		var tgt := 1800 if s_idx == surf_trunk else 1100
		var dec := _decimate_arrays(src_mesh.surface_get_arrays(s_idx), tgt, xform)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dec)
		out.surface_set_material(out.get_surface_count() - 1, bark_mat)

	var l_arr := src_mesh.surface_get_arrays(surf_leaves)
	var l_verts: PackedVector3Array = l_arr[Mesh.ARRAY_VERTEX]
	var pts := _sample_points_spaced(l_verts, num_clusters, min_dist, seed_val, xform)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 77
	for p in pts:
		_add_sprig_cluster(st, p, card_sz * rng.randf_range(0.82, 1.22), rng)
	st.generate_tangents()
	var leaf_am := st.commit()
	if leaf_am.get_surface_count() > 0:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, leaf_am.surface_get_arrays(0))
		out.surface_set_material(out.get_surface_count() - 1, leaf_mat)

	ResourceSaver.save(out, dst_path, ResourceSaver.FLAG_COMPRESS)
	print("[BROADLEAF-BAKE] Saved %s (surfs=%d, clusters=%d)" % [dst_path, out.get_surface_count(), pts.size()])


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	var leaf_green_mat := _make_foliage_mat(
		OUT_DIR + "/broadleaf_sprig_diff.png",
		OUT_DIR + "/broadleaf_sprig_nor.png",
		OUT_DIR + "/broadleaf_sprig_arm.png",
		Color(0.76, 0.80, 0.72), Color(0.28, 0.36, 0.22)
	)
	var leaf_birch_mat := _make_foliage_mat(
		OUT_DIR + "/birch_sprig_diff.png",
		OUT_DIR + "/birch_sprig_nor.png",
		OUT_DIR + "/birch_sprig_arm.png",
		Color(0.90, 0.82, 0.56), Color(0.38, 0.32, 0.16)
	)

	var small_bark_mat := _make_bark_mat(
		"res://assets/models/trees_hd/tree_small_02/textures/tree_small_02_diff_1k.jpg",
		"res://assets/models/trees_hd/tree_small_02/textures/tree_small_02_nor_gl_1k.jpg",
		"res://assets/models/trees_hd/tree_small_02/textures/tree_small_02_arm_1k.jpg",
		Color(0.68, 0.65, 0.60)
	)
	var island_bark_mat := _make_bark_mat(
		"res://assets/models/trees_hd/island_tree_01/textures/island_tree_01_diff_1k.jpg",
		"res://assets/models/trees_hd/island_tree_01/textures/island_tree_01_nor_gl_1k.jpg",
		"res://assets/models/trees_hd/island_tree_01/textures/island_tree_01_arm_1k.jpg",
		Color(0.66, 0.64, 0.58)
	)
	var birch_bark_mat := _make_bark_mat(
		OUT_DIR + "/birch_bark_diff.png",
		"res://assets/models/trees_hd/island_tree_01/textures/island_tree_01_nor_gl_1k.jpg",
		"res://assets/models/trees_hd/island_tree_01/textures/island_tree_01_arm_1k.jpg",
		Color(0.88, 0.86, 0.82)
	)
	var birch_small_bark_mat := _make_bark_mat(
		OUT_DIR + "/birch_small_bark_diff.png",
		"res://assets/models/trees_hd/tree_small_02/textures/tree_small_02_nor_gl_1k.jpg",
		"res://assets/models/trees_hd/tree_small_02/textures/tree_small_02_arm_1k.jpg",
		Color(0.88, 0.86, 0.82)
	)

	# 1. Broadleaf trees from tree_small_02 & island_tree_01 (replacing Quaternius NormalTree_1..3)
	var ts_dict := _load_gltf_meshes(SCRATCH + "/tree_small_02/tree_small_02.gltf")
	for k in ts_dict.keys():
		var m := ts_dict[k] as ArrayMesh
		var s_t := -1; var s_b := -1; var s_l := -1
		for s in range(m.get_surface_count()):
			var mn := m.surface_get_material(s).resource_name.to_lower()
			if "trunk" in mn: s_t = s
			elif "branch" in mn: s_b = s
			elif "leaves" in mn: s_l = s
		_bake_canopy_tree(m, s_t, s_b, s_l, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.38), Vector3.ZERO), small_bark_mat, leaf_green_mat, 145, 0.34, 1.15, 401, OUT_DIR + "/pnw_broadleaf_01.res")
		_bake_canopy_tree(m, s_t, s_b, s_l, Transform3D(Basis(Vector3.UP, 2.1).scaled(Vector3(1.25, 1.48, 1.25)), Vector3.ZERO), birch_small_bark_mat, leaf_birch_mat, 140, 0.35, 1.12, 502, OUT_DIR + "/pnw_birch_01.res")
		break

	var it_dict := _load_gltf_meshes(SCRATCH + "/island_tree_01/island_tree_01.gltf")
	for k in it_dict.keys():
		var m := it_dict[k] as ArrayMesh
		var s_t := -1; var s_b := -1; var s_l := -1
		for s in range(m.get_surface_count()):
			var mn := m.surface_get_material(s).resource_name.to_lower()
			if "leaves" in mn: s_l = s
			elif "branch" in mn: s_b = s
			else: s_t = s
		_bake_canopy_tree(m, s_t, s_b, s_l, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.28), Vector3.ZERO), island_bark_mat, leaf_green_mat, 160, 0.36, 1.18, 603, OUT_DIR + "/pnw_broadleaf_02.res")
		_bake_canopy_tree(m, s_t, s_b, s_l, Transform3D(Basis(Vector3.UP, 1.4).scaled(Vector3(1.18, 1.38, 1.18)), Vector3.ZERO), birch_bark_mat, leaf_birch_mat, 155, 0.36, 1.15, 704, OUT_DIR + "/pnw_birch_02.res")
		break

	for k in ts_dict.keys():
		var m := ts_dict[k] as ArrayMesh
		var s_t := -1; var s_b := -1; var s_l := -1
		for s in range(m.get_surface_count()):
			var mn := m.surface_get_material(s).resource_name.to_lower()
			if "trunk" in mn: s_t = s
			elif "branch" in mn: s_b = s
			elif "leaves" in mn: s_l = s
		_bake_canopy_tree(m, s_t, s_b, s_l, Transform3D(Basis(Vector3.UP, 3.8).scaled(Vector3(1.42, 1.32, 1.42)), Vector3.ZERO), small_bark_mat, leaf_green_mat, 150, 0.35, 1.15, 805, OUT_DIR + "/pnw_broadleaf_03.res")
		break

	# 2. Compact fir & pine saplings using fir_frond_diff.png + real Poly Haven sapling trunks!
	var frond_mat := _make_foliage_mat(
		OUT_DIR + "/fir_frond_diff.png",
		OUT_DIR + "/fir_frond_nor.png",
		OUT_DIR + "/fir_frond_arm.png",
		Color(0.62, 0.68, 0.58), Color(0.24, 0.34, 0.20)
	)
	var fir_bark_mat := _make_bark_mat(
		"res://assets/models/trees_hd/fir_tree_01/textures/fir_tree_01_bark_diff_1k.jpg",
		"res://assets/models/trees_hd/fir_tree_01/textures/fir_tree_01_bark_nor_gl_1k.jpg",
		"res://assets/models/trees_hd/fir_tree_01/textures/fir_tree_01_bark_arm_1k.jpg",
		Color(0.58, 0.55, 0.50)
	)
	var fir_sap_dict := _load_gltf_meshes(SCRATCH + "/fir_sapling/fir_sapling.gltf")
	var fs_keys := fir_sap_dict.keys()
	fs_keys.sort()
	var pine_sap_dict := _load_gltf_meshes(SCRATCH + "/pine_sapling_small/pine_sapling_small.gltf")
	var ps_keys := pine_sap_dict.keys()
	ps_keys.sort()
	var sap_jobs := []
	if fs_keys.size() >= 1:
		sap_jobs.append([fir_sap_dict[fs_keys[0]], OUT_DIR + "/pnw_sapling_01.res", 901])
	if fs_keys.size() >= 2:
		sap_jobs.append([fir_sap_dict[fs_keys[1]], OUT_DIR + "/pnw_sapling_02.res", 902])
	if ps_keys.size() >= 1:
		sap_jobs.append([pine_sap_dict[ps_keys[0]], OUT_DIR + "/pnw_sapling_03.res", 903])
	for sp in sap_jobs:
		var m := sp[0] as ArrayMesh
		var s_t := 0; var s_l := 1
		for s in range(m.get_surface_count()):
			var mn := m.surface_get_material(s).resource_name.to_lower()
			if "twig" in mn: s_l = s
			else: s_t = s
		_bake_canopy_tree(m, s_t, -1, s_l, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.45), Vector3.ZERO), fir_bark_mat, frond_mat, 46, 0.16, 0.52, int(sp[2]), String(sp[1]))

	print("[BROADLEAF-BAKE] All done!")
	quit(0)
