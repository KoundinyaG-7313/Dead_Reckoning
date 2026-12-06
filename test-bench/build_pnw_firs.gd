extends SceneTree

func _init() -> void:
	var out_dir := "res://assets/models/trees_hd/baked"
	var frond_diff: Texture2D = load(out_dir + "/fir_frond_diff.png")
	var frond_nor: Texture2D = load(out_dir + "/fir_frond_nor.png")
	var frond_arm: Texture2D = load(out_dir + "/fir_frond_arm.png")

	var bark_mat := StandardMaterial3D.new()
	bark_mat.albedo_color = Color(0.58, 0.56, 0.52)
	bark_mat.albedo_texture = load("res://assets/models/trees_hd/fir_tree_01/textures/fir_tree_01_bark_diff_1k.jpg")
	bark_mat.normal_enabled = true
	bark_mat.normal_texture = load("res://assets/models/trees_hd/fir_tree_01/textures/fir_tree_01_bark_nor_gl_1k.jpg")
	bark_mat.ao_enabled = true
	bark_mat.ao_texture = load("res://assets/models/trees_hd/fir_tree_01/textures/fir_tree_01_bark_arm_1k.jpg")
	bark_mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	bark_mat.roughness_texture = bark_mat.ao_texture
	bark_mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	bark_mat.roughness = 0.92

	var frond_mat := StandardMaterial3D.new()
	frond_mat.albedo_color = Color(0.62, 0.68, 0.58)
	frond_mat.albedo_texture = frond_diff
	frond_mat.normal_enabled = true
	frond_mat.normal_texture = frond_nor
	frond_mat.ao_enabled = true
	frond_mat.ao_texture = frond_arm
	frond_mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	frond_mat.roughness_texture = frond_arm
	frond_mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	frond_mat.roughness = 0.85
	frond_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	frond_mat.alpha_scissor_threshold = 0.42
	frond_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	frond_mat.backlight_enabled = true
	frond_mat.backlight = Color(0.24, 0.34, 0.20)

	var specs: Array[Dictionary] = [
		{"src": out_dir + "/fir_tree_01.res", "dst": out_dir + "/pnw_fir_01.res", "dead": out_dir + "/pnw_dead_01.res", "seed": 101, "bough_scale": 1.0},
		{"src": out_dir + "/fir_tree_02.res", "dst": out_dir + "/pnw_fir_02.res", "dead": out_dir + "/pnw_dead_02.res", "seed": 202, "bough_scale": 0.92},
		{"src": out_dir + "/fir_tree_03.res", "dst": out_dir + "/pnw_fir_03.res", "dead": out_dir + "/pnw_dead_03.res", "seed": 303, "bough_scale": 0.95},
	]

	for sp in specs:
		var src_mesh: ArrayMesh = load(sp["src"])
		if src_mesh == null:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = int(sp["seed"])

		# Collect trunk spine heights & center (x, z) per height slice from bark/trunk surfaces
		var min_y := 999.0
		var max_y := -999.0
		var spine_bins := {} # int(y*2) -> Vector3 sum + count
		var dead_mesh := ArrayMesh.new()
		var live_mesh := ArrayMesh.new()

		for s in range(src_mesh.get_surface_count()):
			var old_mat: Material = src_mesh.surface_get_material(s)
			var mname: String = old_mat.resource_name if old_mat != null else ""
			if "twig" in mname:
				continue # Replace sparse 3D needle twigs with lush bough cards!
			var arr := src_mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for v in verts:
				min_y = minf(min_y, v.y)
				max_y = maxf(max_y, v.y)
				if "trunk" in mname or "bark" in mname:
					var bk := int(round(v.y * 2.0))
					if not spine_bins.has(bk):
						spine_bins[bk] = [v, 1]
					else:
						spine_bins[bk][0] += v
						spine_bins[bk][1] += 1
			# Use crisp mossy photogrammetry bark on all trunk surfaces
			var use_mat := old_mat if (old_mat != null and ("bark" in mname or "trunk_a" in mname or "trunk_b" in mname)) else bark_mat
			if use_mat is StandardMaterial3D:
				var um := (use_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				um.albedo_color = Color(0.55, 0.53, 0.50)
				use_mat = um
			live_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			live_mesh.surface_set_material(live_mesh.get_surface_count() - 1, use_mat)
			dead_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			dead_mesh.surface_set_material(dead_mesh.get_surface_count() - 1, use_mat)

		# Save bare dead snag variant
		ResourceSaver.save(dead_mesh, sp["dead"], ResourceSaver.FLAG_COMPRESS)

		# Build dense, tiered Pacific Northwest Douglas Fir bough whorls along the trunk spine
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tree_h := max_y - maxf(0.0, min_y)
		var start_y := maxf(2.1, tree_h * 0.16)
		var end_y := max_y - 0.15
		var tiers := 24
		var b_scale := float(sp["bough_scale"])

		for ti in range(tiers):
			var t := float(ti) / float(tiers - 1) # 0 = bottom skirt, 1 = apex
			var y := lerpf(start_y, end_y, t)
			var bk := int(round(y * 2.0))
			var center_xz := Vector2.ZERO
			if spine_bins.has(bk):
				var avg: Vector3 = spine_bins[bk][0] / float(spine_bins[bk][1])
				center_xz = Vector2(avg.x, avg.z)

			# Classic Pacific NW conifer silhouette: wide skirt, gentle hourglass taper, sharp spire
			var rad := lerpf(3.4, 0.45, pow(t, 0.85)) * b_scale
			var arms := int(round(lerpf(8.0, 4.0, t)))
			var base_ang := rng.randf_range(0.0, TAU) + float(ti) * 0.65

			for ai in range(arms):
				var ang := base_ang + (float(ai) / float(arms)) * TAU + rng.randf_range(-0.22, 0.22)
				var dir := Vector3(cos(ang), 0.0, sin(ang))
				var right := Vector3(-dir.z, 0.0, dir.x)
				var arm_len := rad * rng.randf_range(0.82, 1.15)
				var frond_w := clampf(arm_len * 0.68, 0.55, 2.35)
				var droop := lerpf(-0.55, -0.06, t) + rng.randf_range(-0.12, 0.08)

				var root_p := Vector3(center_xz.x, y + rng.randf_range(-0.18, 0.18), center_xz.y) + dir * 0.12
				# Add 2 overlapping V-creased bough cards along each branch (inner + outer) for rich 3D volume
				for sub in range(2):
					var s_t := 0.0 if sub == 0 else 0.38
					var seg_len := arm_len * (0.72 if sub == 0 else 0.70)
					var p0 := root_p + dir * (arm_len * s_t) + Vector3(0.0, droop * s_t * 0.6, 0.0)
					var p_mid := p0 + dir * (seg_len * 0.52) + Vector3(0.0, droop * 0.35, 0.0)
					var p_tip := p0 + dir * seg_len + Vector3(0.0, droop * 0.95, 0.0)

					var hw := frond_w * (0.55 if sub == 0 else 0.45)
					var v_lift := hw * 0.28 # V-crease fold gives 3D depth from side views!
					var roll := rng.randf_range(-0.42, 0.42)
					var r_vec := (right * cos(roll) + Vector3.UP * sin(roll)).normalized()

					# 6 vertices forming a gently arched & V-creased bough (4 tris)
					var bl := p0 - r_vec * hw * 0.55 + Vector3(0, v_lift * 0.5, 0)
					var bc := p0
					var br := p0 + r_vec * hw * 0.55 + Vector3(0, v_lift * 0.5, 0)
					var ml := p_mid - r_vec * hw + Vector3(0, v_lift, 0)
					var mc := p_mid
					var mr := p_mid + r_vec * hw + Vector3(0, v_lift, 0)
					var tl := p_tip - r_vec * hw * 0.55 + Vector3(0, v_lift * 0.4, 0)
					var tc := p_tip
					var tr := p_tip + r_vec * hw * 0.55 + Vector3(0, v_lift * 0.4, 0)

					# Emit 4 quads (8 triangles) with clean UVs (stem at v=1, tip at v=0)
					var quads := [
						[bl, bc, mc, ml, Vector2(0.0, 1.0), Vector2(0.5, 1.0), Vector2(0.5, 0.5), Vector2(0.0, 0.5)],
						[bc, br, mr, mc, Vector2(0.5, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.5), Vector2(0.5, 0.5)],
						[ml, mc, tc, tl, Vector2(0.0, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 0.0), Vector2(0.0, 0.0)],
						[mc, mr, tr, tc, Vector2(0.5, 0.5), Vector2(1.0, 0.5), Vector2(1.0, 0.0), Vector2(0.5, 0.0)],
					]
					for q in quads:
						var n0 := ((q[1] - q[0]) as Vector3).cross(q[3] - q[0]).normalized()
						if n0.y < 0.0:
							n0 = -n0
						st.set_normal(n0)
						st.set_uv(q[4]); st.add_vertex(q[0])
						st.set_uv(q[5]); st.add_vertex(q[1])
						st.set_uv(q[6]); st.add_vertex(q[2])
						st.set_uv(q[4]); st.add_vertex(q[0])
						st.set_uv(q[6]); st.add_vertex(q[2])
						st.set_uv(q[7]); st.add_vertex(q[3])

		# Also add a vertical crossed spire crown tip at the very top
		for c_ang in [0.0, PI * 0.5]:
			var cd := Vector3(cos(c_ang), 0.0, sin(c_ang)) * 0.85
			var bot := Vector3(0.0, end_y - 1.4, 0.0)
			var top := Vector3(0.0, end_y + 1.2, 0.0)
			st.set_normal(Vector3(cd.z, 0.3, -cd.x).normalized())
			st.set_uv(Vector2(0, 1)); st.add_vertex(bot - cd)
			st.set_uv(Vector2(1, 1)); st.add_vertex(bot + cd)
			st.set_uv(Vector2(1, 0)); st.add_vertex(top + cd * 0.4)
			st.set_uv(Vector2(0, 1)); st.add_vertex(bot - cd)
			st.set_uv(Vector2(1, 0)); st.add_vertex(top + cd * 0.4)
			st.set_uv(Vector2(0, 0)); st.add_vertex(top - cd * 0.4)

		st.generate_tangents()
		var foliage_arr := st.commit_to_arrays()
		live_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, foliage_arr)
		live_mesh.surface_set_material(live_mesh.get_surface_count() - 1, frond_mat)

		ResourceSaver.save(live_mesh, sp["dst"], ResourceSaver.FLAG_COMPRESS)
		print("[PNW-FIR] Saved ", sp["dst"], " surfaces=", live_mesh.get_surface_count(), " foliage_tris=", foliage_arr[Mesh.ARRAY_VERTEX].size() / 3)

	quit(0)
