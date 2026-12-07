extends SceneTree

const OUT_DIR := "res://assets/models/trees_hd/baked"


func _rebuild_fir(path: String, seed_val: int, b_scale: float) -> void:
	var src: ArrayMesh = load(path)
	if src == null or src.get_surface_count() < 2:
		return
	var frond_diff: Texture2D = load(OUT_DIR + "/fir_frond_diff.png")
	var frond_nor: Texture2D = load(OUT_DIR + "/fir_frond_nor.png")
	var frond_arm: Texture2D = load(OUT_DIR + "/fir_frond_arm.png")

	var frond_mat := StandardMaterial3D.new()
	frond_mat.albedo_color = Color(0.56, 0.62, 0.52)
	frond_mat.albedo_texture = frond_diff
	frond_mat.normal_enabled = true
	frond_mat.normal_texture = frond_nor
	frond_mat.ao_enabled = true
	frond_mat.ao_texture = frond_arm
	frond_mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	frond_mat.roughness_texture = frond_arm
	frond_mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	frond_mat.roughness = 0.92
	frond_mat.metallic_specular = 0.14
	frond_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	frond_mat.alpha_scissor_threshold = 0.42
	frond_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	frond_mat.backlight_enabled = true
	frond_mat.backlight = Color(0.18, 0.26, 0.15)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var min_y := 999.0
	var max_y := -999.0
	var spine_bins := {}
	var out_mesh := ArrayMesh.new()

	# Keep all trunk/bark surfaces (last surface is the generated frond layer)
	var bark_surf_count := src.get_surface_count() - 1
	for s in range(bark_surf_count):
		var arr := src.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for v in verts:
			min_y = minf(min_y, v.y)
			max_y = maxf(max_y, v.y)
			var bk := int(round(v.y * 2.0))
			if not spine_bins.has(bk):
				spine_bins[bk] = [v, 1]
			else:
				spine_bins[bk][0] += v
				spine_bins[bk][1] += 1
		var um := src.surface_get_material(s)
		out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out_mesh.surface_set_material(s, um)

	var top_bk := int(round((max_y - 0.5) * 2.0))
	var top_xz := Vector2.ZERO
	if spine_bins.has(top_bk):
		var tav: Vector3 = spine_bins[top_bk][0] / float(spine_bins[top_bk][1])
		top_xz = Vector2(tav.x, tav.z)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tree_h := max_y - maxf(0.0, min_y)
	var start_y := maxf(2.2, tree_h * 0.16)
	var end_y := max_y - 0.10
	var tiers := 26

	for ti in range(tiers):
		var t := float(ti) / float(tiers - 1)
		var y := lerpf(start_y, end_y, t)
		var bk := int(round(y * 2.0))
		var center_xz := top_xz
		if spine_bins.has(bk):
			var avg: Vector3 = spine_bins[bk][0] / float(spine_bins[bk][1])
			center_xz = Vector2(avg.x, avg.z)

		# Smooth hourglass taper all the way to a needle-sharp spire at t = 1.0 (no pom-pom bulge!)
		var rad := lerpf(3.4, 0.24, pow(t, 0.82)) * b_scale
		var arms := int(round(lerpf(8.0, 3.0, pow(t, 1.15))))
		var base_ang := rng.randf_range(0.0, TAU) + float(ti) * 0.68

		for ai in range(arms):
			var ang := base_ang + (float(ai) / float(arms)) * TAU + rng.randf_range(-0.22, 0.22)
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			var right := Vector3(-dir.z, 0.0, dir.x)
			var arm_len := rad * rng.randf_range(0.84, 1.14)
			var frond_w := clampf(arm_len * 0.64, 0.16, 2.25)
			var droop := lerpf(-0.56, 0.10, pow(t, 1.4)) + rng.randf_range(-0.08, 0.06)

			var root_p := Vector3(center_xz.x, y + rng.randf_range(-0.14, 0.14), center_xz.y) + dir * 0.10
			var n_subs := 2 if t < 0.82 else 1
			for sub in range(n_subs):
				var s_t := 0.0 if sub == 0 else 0.38
				var seg_len := arm_len * (0.72 if sub == 0 else 0.70)
				var p0 := root_p + dir * (arm_len * s_t) + Vector3(0.0, droop * s_t * 0.6, 0.0)
				var p_mid := p0 + dir * (seg_len * 0.52) + Vector3(0.0, droop * 0.35, 0.0)
				var p_tip := p0 + dir * seg_len + Vector3(0.0, droop * 0.95, 0.0)

				var hw := frond_w * (0.55 if sub == 0 else 0.45)
				var v_lift := hw * 0.28
				var roll := rng.randf_range(-0.36, 0.36)
				var r_vec := (right * cos(roll) + Vector3.UP * sin(roll)).normalized()

				var bl := p0 - r_vec * hw * 0.55 + Vector3(0, v_lift * 0.5, 0)
				var bc := p0
				var br := p0 + r_vec * hw * 0.55 + Vector3(0, v_lift * 0.5, 0)
				var ml := p_mid - r_vec * hw + Vector3(0, v_lift, 0)
				var mc := p_mid
				var mr := p_mid + r_vec * hw + Vector3(0, v_lift, 0)
				var tl := p_tip - r_vec * hw * 0.48 + Vector3(0, v_lift * 0.35, 0)
				var tc := p_tip
				var tr := p_tip + r_vec * hw * 0.48 + Vector3(0, v_lift * 0.35, 0)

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

	# Slender, centered leader spire at exact top_xz tapering cleanly to a point
	for c_ang in [0.0, PI * 0.5]:
		var cd_bot := Vector3(cos(c_ang), 0.0, sin(c_ang)) * 0.34
		var cd_top := Vector3(cos(c_ang), 0.0, sin(c_ang)) * 0.06
		var bot := Vector3(top_xz.x, end_y - 0.85, top_xz.y)
		var top := Vector3(top_xz.x, end_y + 0.55, top_xz.y)
		st.set_normal(Vector3(cd_bot.z, 0.3, -cd_bot.x).normalized())
		st.set_uv(Vector2(0, 1)); st.add_vertex(bot - cd_bot)
		st.set_uv(Vector2(1, 1)); st.add_vertex(bot + cd_bot)
		st.set_uv(Vector2(1, 0)); st.add_vertex(top + cd_top)
		st.set_uv(Vector2(0, 1)); st.add_vertex(bot - cd_bot)
		st.set_uv(Vector2(1, 0)); st.add_vertex(top + cd_top)
		st.set_uv(Vector2(0, 0)); st.add_vertex(top - cd_top)

	st.generate_tangents()
	out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	out_mesh.surface_set_material(out_mesh.get_surface_count() - 1, frond_mat)
	ResourceSaver.save(out_mesh, path, ResourceSaver.FLAG_COMPRESS)
	print("[FIX-FIR] Rebuilt %s with razor-tapered spire centered at %s" % [path, str(top_xz)])


func _rebuild_broadleaf_mat(path: String, is_birch: bool) -> void:
	var src: ArrayMesh = load(path)
	if src == null or src.get_surface_count() < 2:
		return
	var lidx := src.get_surface_count() - 1
	var arr := src.surface_get_arrays(lidx)
	# Shrink oversized cluster quads slightly (~0.76x toward each triangle cluster center) by shrinking existing quad vertices?
	# Even simpler & cleaner: sample existing foliage centroids and rebuild crisp 0.78m matte crossed cards!
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var centers: Array[Vector3] = []
	var i := 0
	# Each cluster had 24 vertices (2 cards * 12 verts each)
	while i + 23 < verts.size():
		var c := Vector3.ZERO
		for j in range(12):
			c += verts[i + j]
		centers.append(c / 12.0)
		i += 24

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4401 if not is_birch else 5502
	for center in centers:
		var card_sz := rng.randf_range(0.68, 0.94)
		for ci in range(2):
			var b := Basis.from_euler(Vector3(rng.randf_range(-0.55, 0.55), rng.randf_range(0.0, TAU), rng.randf_range(-0.65, 0.65)))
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
			st.set_normal(n1); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(tl)
			st.set_normal(n1); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(tm)
			st.set_normal(n1); st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(bm)
			st.set_normal(n1); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(tl)
			st.set_normal(n1); st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(bm)
			st.set_normal(n1); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(bl)
			st.set_normal(n2); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(tm)
			st.set_normal(n2); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(tr)
			st.set_normal(n2); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(br)
			st.set_normal(n2); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(tm)
			st.set_normal(n2); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(br)
			st.set_normal(n2); st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(bm)
	st.generate_tangents()

	var lmat := StandardMaterial3D.new()
	var prefix := "birch" if is_birch else "broadleaf"
	lmat.albedo_texture = load("%s/%s_sprig_diff.png" % [OUT_DIR, prefix])
	lmat.normal_enabled = true
	lmat.normal_texture = load("%s/%s_sprig_nor.png" % [OUT_DIR, prefix])
	lmat.ao_enabled = true
	lmat.ao_texture = load("%s/%s_sprig_arm.png" % [OUT_DIR, prefix])
	lmat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	lmat.roughness = 0.96
	lmat.metallic = 0.0
	lmat.metallic_specular = 0.08
	lmat.albedo_color = Color(0.84, 0.78, 0.58) if is_birch else Color(0.62, 0.68, 0.56)
	lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	lmat.alpha_scissor_threshold = 0.36
	lmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	lmat.backlight_enabled = true
	lmat.backlight = Color(0.28, 0.24, 0.12) if is_birch else Color(0.18, 0.24, 0.14)

	var out := ArrayMesh.new()
	for s in range(lidx):
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(s))
		out.surface_set_material(s, src.surface_get_material(s))
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	out.surface_set_material(out.get_surface_count() - 1, lmat)
	ResourceSaver.save(out, path, ResourceSaver.FLAG_COMPRESS)
	print("[FIX-LEAF] Rebuilt matte delicate canopy %s (clusters=%d)" % [path, centers.size()])


func _init() -> void:
	_rebuild_fir(OUT_DIR + "/pnw_fir_01.res", 101, 1.0)
	_rebuild_fir(OUT_DIR + "/pnw_fir_02.res", 202, 0.92)
	_rebuild_fir(OUT_DIR + "/pnw_fir_03.res", 303, 0.95)
	_rebuild_broadleaf_mat(OUT_DIR + "/pnw_broadleaf_01.res", false)
	_rebuild_broadleaf_mat(OUT_DIR + "/pnw_broadleaf_02.res", false)
	_rebuild_broadleaf_mat(OUT_DIR + "/pnw_broadleaf_03.res", false)
	_rebuild_broadleaf_mat(OUT_DIR + "/pnw_birch_01.res", true)
	_rebuild_broadleaf_mat(OUT_DIR + "/pnw_birch_02.res", true)
	quit(0)
