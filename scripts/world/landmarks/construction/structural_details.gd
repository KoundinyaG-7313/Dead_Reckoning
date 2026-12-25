class_name StructuralDetails
extends RefCounted

# Shared architectural shells and structural kit assemblies reused across independent landmark builders.


static func build_simple_shack_shell(parent: Node3D, w: float, d: float, h: float, assets: CascadeAssetBank, open_doorway: bool) -> void:
	LandmarkCollision.add_box_col(parent, Vector3(0.0, -0.08, 0.35), Vector3(w + 0.6, 0.36, d + 1.5), assets.mat_concrete)
	# Real timber floorboards inside the cabin/shack instead of bare mud/concrete slab
	var wood_floor := LandmarkGeometry.make_box(Vector3(w - 0.14, 0.03, d - 0.14), assets.mat_plank)
	wood_floor.position = Vector3(0.0, 0.10, 0.0)
	parent.add_child(wood_floor)
	var wh: float = h + 0.22
	LandmarkCollision.add_box_col(parent, Vector3(0.0, wh * 0.5, -d * 0.5), Vector3(w, wh, 0.16), assets.mat_plank)

	var win_y0: float = 1.04
	var win_y1: float = 1.92
	var win_z0: float = -0.53
	var win_z1: float = 0.63
	for sx in [-w * 0.5, w * 0.5]:
		LandmarkCollision.add_box_col(parent, Vector3(sx, win_y0 * 0.5, 0.0), Vector3(0.16, win_y0, d), assets.mat_plank)
		var top_h: float = maxf(0.25, wh - win_y1)
		LandmarkCollision.add_box_col(parent, Vector3(sx, win_y1 + top_h * 0.5, 0.0), Vector3(0.16, top_h, d), assets.mat_plank)
		var rear_d: float = maxf(0.15, (win_z0 - (-d * 0.5)))
		LandmarkCollision.add_box_col(parent, Vector3(sx, (win_y0 + win_y1) * 0.5, -d * 0.5 + rear_d * 0.5), Vector3(0.16, win_y1 - win_y0, rear_d), assets.mat_plank)
		var front_d: float = maxf(0.15, (d * 0.5 - win_z1))
		LandmarkCollision.add_box_col(parent, Vector3(sx, (win_y0 + win_y1) * 0.5, win_z1 + front_d * 0.5), Vector3(0.16, win_y1 - win_y0, front_d), assets.mat_plank)

	for cx in [-w * 0.5, w * 0.5]:
		for cz in [-d * 0.5, d * 0.5]:
			var post := LandmarkGeometry.make_box(Vector3(0.24, wh + 0.15, 0.24), assets.mat_creosote)
			post.position = Vector3(cx, wh * 0.5, cz)
			parent.add_child(post)

	if open_doorway:
		var door_w: float = minf(1.24, w * 0.30)
		var side_w: float = maxf(0.45, (w - door_w) * 0.5)
		LandmarkCollision.add_box_col(parent, Vector3(-(door_w * 0.5 + side_w * 0.5), wh * 0.5, d * 0.5), Vector3(side_w, wh, 0.16), assets.mat_plank)
		LandmarkCollision.add_box_col(parent, Vector3(door_w * 0.5 + side_w * 0.5, wh * 0.5, d * 0.5), Vector3(side_w, wh, 0.16), assets.mat_plank)
		LandmarkCollision.add_box_col(parent, Vector3(0.0, wh - 0.38, d * 0.5), Vector3(door_w, 0.76, 0.16), assets.mat_plank)
		var jamb_l := LandmarkGeometry.make_box(Vector3(0.10, wh - 0.76, 0.22), assets.mat_creosote)
		jamb_l.position = Vector3(-door_w * 0.5, (wh - 0.76) * 0.5, d * 0.5)
		parent.add_child(jamb_l)
		var jamb_r := LandmarkGeometry.make_box(Vector3(0.10, wh - 0.76, 0.22), assets.mat_creosote)
		jamb_r.position = Vector3(door_w * 0.5, (wh - 0.76) * 0.5, d * 0.5)
		parent.add_child(jamb_r)
		var lintel := LandmarkGeometry.make_box(Vector3(door_w + 0.20, 0.12, 0.24), assets.mat_creosote)
		lintel.position = Vector3(0.0, wh - 0.74, d * 0.5)
		parent.add_child(lintel)
	else:
		LandmarkCollision.add_box_col(parent, Vector3(0.0, wh * 0.5, d * 0.5), Vector3(w, wh, 0.16), assets.mat_plank)

	var mat_win_glass := StandardMaterial3D.new()
	mat_win_glass.albedo_color = Color(0.76, 0.85, 0.92, 0.18)
	mat_win_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_win_glass.roughness = 0.035
	mat_win_glass.metallic = 0.14
	mat_win_glass.metallic_specular = 0.96
	mat_win_glass.clearcoat_enabled = true
	mat_win_glass.clearcoat = 1.0
	mat_win_glass.clearcoat_roughness = 0.02
	mat_win_glass.refraction_enabled = true
	mat_win_glass.refraction_scale = 0.025
	mat_win_glass.cull_mode = BaseMaterial3D.CULL_DISABLED

	for sx in [-w * 0.5, w * 0.5]:
		var side_sign: float = signf(sx)
		var sill := LandmarkGeometry.make_box(Vector3(0.26, 0.07, 1.24), assets.mat_creosote)
		sill.position = Vector3(sx, 1.04, 0.05)
		parent.add_child(sill)
		var head_bar := LandmarkGeometry.make_box(Vector3(0.24, 0.07, 1.24), assets.mat_creosote)
		head_bar.position = Vector3(sx, 1.92, 0.05)
		parent.add_child(head_bar)
		var jamb_a := LandmarkGeometry.make_box(Vector3(0.24, 0.92, 0.07), assets.mat_creosote)
		jamb_a.position = Vector3(sx, 1.48, -0.53)
		parent.add_child(jamb_a)
		var jamb_b := LandmarkGeometry.make_box(Vector3(0.24, 0.92, 0.07), assets.mat_creosote)
		jamb_b.position = Vector3(sx, 1.48, 0.63)
		parent.add_child(jamb_b)
		var win_pane := LandmarkGeometry.make_box(Vector3(0.025, 0.84, 1.12), mat_win_glass)
		win_pane.name = "WinPane_%s" % ("L" if sx < 0.0 else "R")
		win_pane.position = Vector3(sx, 1.48, 0.05)
		win_pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(win_pane)
		var win_sb := StaticBody3D.new()
		win_sb.name = "WinGlassCol_%s" % ("L" if sx < 0.0 else "R")
		win_sb.position = win_pane.position
		win_sb.set_meta("surface_type", "glass")
		win_sb.set_meta("destructible_glass", true)
		win_sb.set_meta("linked_glass_name", win_pane.name)
		var win_cs := CollisionShape3D.new()
		var win_bs := BoxShape3D.new(); win_bs.size = Vector3(0.09, 0.86, 1.14)
		win_cs.shape = win_bs
		win_sb.add_child(win_cs)
		parent.add_child(win_sb)
		var mullion_v := LandmarkGeometry.make_box(Vector3(0.08, 0.86, 0.05), assets.mat_creosote)
		mullion_v.position = Vector3(sx, 1.48, 0.05)
		parent.add_child(mullion_v)
		var mullion_h := LandmarkGeometry.make_box(Vector3(0.08, 0.05, 1.14), assets.mat_creosote)
		mullion_h.position = Vector3(sx, 1.48, 0.05)
		parent.add_child(mullion_h)
		if open_doorway:
			var win_spill := OmniLight3D.new()
			win_spill.position = Vector3(sx + side_sign * 0.55, 1.48, 0.05)
			win_spill.light_color = Color(1.0, 0.68, 0.30)
			win_spill.light_energy = 0.72
			win_spill.light_volumetric_fog_energy = 1.6
			win_spill.omni_range = 3.6
			win_spill.shadow_enabled = false
			parent.add_child(win_spill)

	if w >= 4.0 and open_doorway:
		var cabin_mirror := PlanarMirror.new()
		cabin_mirror.name = "CabinWallMirror"
		cabin_mirror.position = Vector3(0.0, 1.54, -d * 0.5 + 0.12)
		parent.add_child(cabin_mirror)
		var m_glass_tint := StandardMaterial3D.new()
		m_glass_tint.albedo_color = Color(0.56, 0.60, 0.58, 0.22)
		m_glass_tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m_glass_tint.roughness = 0.24
		var m_dust := LandmarkGeometry.make_box(Vector3(0.68, 0.90, 0.008), m_glass_tint)
		m_dust.position = Vector3(0.0, 1.54, -d * 0.5 + 0.135)
		parent.add_child(m_dust)
		var mir_sb := StaticBody3D.new()
		mir_sb.name = "CabinMirrorGlassCol"
		mir_sb.position = Vector3(0.0, 1.54, -d * 0.5 + 0.14)
		mir_sb.set_meta("surface_type", "glass")
		mir_sb.set_meta("destructible_glass", true)
		mir_sb.set_meta("is_mirror", true)
		var mir_cs := CollisionShape3D.new()
		var mir_bs := BoxShape3D.new(); mir_bs.size = Vector3(0.72, 0.92, 0.08)
		mir_cs.shape = mir_bs
		mir_sb.add_child(mir_cs)
		parent.add_child(mir_sb)
		for fbar in [
			[Vector3(0.76, 0.06, 0.05), Vector3(0.0, 2.01, -d * 0.5 + 0.13)],
			[Vector3(0.76, 0.06, 0.05), Vector3(0.0, 1.07, -d * 0.5 + 0.13)],
			[Vector3(0.06, 0.94, 0.05), Vector3(-0.35, 1.54, -d * 0.5 + 0.13)],
			[Vector3(0.06, 0.94, 0.05), Vector3(0.35, 1.54, -d * 0.5 + 0.13)],
		]:
			var fb := LandmarkGeometry.make_box(fbar[0], assets.mat_creosote)
			fb.position = fbar[1]
			parent.add_child(fb)
		var rprobe := ReflectionProbe.new()
		rprobe.position = Vector3(0.0, wh * 0.5, 0.0)
		rprobe.size = Vector3(w + 1.2, wh + 0.8, d + 1.2)
		rprobe.box_projection = true
		rprobe.interior = true
		rprobe.enable_shadows = true
		rprobe.intensity = 1.05
		parent.add_child(rprobe)
		var porch_z: float = d * 0.5 + 0.95
		for px_p in [-w * 0.44, w * 0.44]:
			var ppost := LandmarkGeometry.make_cyl(0.085, h + 0.05, assets.mat_creosote)
			ppost.position = Vector3(px_p, (h + 0.05) * 0.5, porch_z)
			parent.add_child(ppost)
			LandmarkCollision.attach_box_col(parent, ppost.position, Vector3(0.20, h + 0.05, 0.20), Vector3.ZERO)
		var porch_gap_half: float = minf(1.24, w * 0.30) * 0.5 + 0.18
		var rail_span: float = maxf(0.40, w * 0.44 - porch_gap_half)
		var rail_cx: float = porch_gap_half + rail_span * 0.5
		for side_s in [-1.0, 1.0]:
			var top_rail := LandmarkGeometry.make_box(Vector3(rail_span, 0.08, 0.09), assets.mat_creosote)
			top_rail.position = Vector3(side_s * rail_cx, 0.88, porch_z)
			parent.add_child(top_rail)
			var bot_rail := LandmarkGeometry.make_box(Vector3(rail_span, 0.06, 0.07), assets.mat_creosote)
			bot_rail.position = Vector3(side_s * rail_cx, 0.18, porch_z)
			parent.add_child(bot_rail)
			var end_post := LandmarkGeometry.make_box(Vector3(0.10, 0.94, 0.10), assets.mat_creosote)
			end_post.position = Vector3(side_s * porch_gap_half, 0.47, porch_z)
			parent.add_child(end_post)
			for b_idx in range(1, 4):
				var bx: float = side_s * (porch_gap_half + rail_span * (float(b_idx) / 4.0))
				var baluster := LandmarkGeometry.make_box(Vector3(0.05, 0.72, 0.05), assets.mat_creosote)
				baluster.position = Vector3(bx, 0.52, porch_z)
				parent.add_child(baluster)
			LandmarkCollision.attach_box_col(parent, Vector3(side_s * rail_cx, 0.48, porch_z), Vector3(rail_span, 0.96, 0.12), Vector3.ZERO)
		AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_ladder/wooden_ladder.gltf", parent, "CabinWallLadder", Vector3(w * 0.5 + 0.52, 0.0, -1.32), Vector3(-0.14, PI * 0.5, 0.0), Vector3(0.88, 2.25, 0.88))

	var roof := LandmarkGeometry.make_box(Vector3(w + 0.95, 0.10, d + 2.15), assets.mat_corrugated)
	roof.position = Vector3(0.0, h + 0.06, 0.42)
	roof.rotation.x = 0.12
	parent.add_child(roof)
	for rf_x in [-w * 0.45, 0.0, w * 0.45]:
		var rafter := LandmarkGeometry.make_box(Vector3(0.10, 0.16, d + 2.0), assets.mat_creosote)
		rafter.position = Vector3(rf_x, h - 0.04, 0.40)
		rafter.rotation.x = 0.12
		parent.add_child(rafter)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "industrial_wall_lamp/industrial_wall_lamp.gltf", parent, "DoorSconceLamp", Vector3(w * 0.24, 2.02, d * 0.5 + 0.12), Vector3.ZERO, Vector3.ONE * 1.15)
	if open_doorway:
		var sconce_lt := OmniLight3D.new()
		sconce_lt.position = Vector3(w * 0.24, 1.92, d * 0.5 + 0.36)
		sconce_lt.light_color = Color(1.0, 0.72, 0.36)
		sconce_lt.light_energy = 1.35
		sconce_lt.omni_range = 6.0
		sconce_lt.shadow_enabled = false
		parent.add_child(sconce_lt)


static func place_chainlink_run(parent: Node3D, start_pos: Vector3, segments: int, yaw: float) -> void:
	var panel_mesh: ArrayMesh = ForestMaterials.extract_gltf_kit_mesh(AssetPlacement.PROPS_HD_BASE + "modular_chainlink_fence/modular_chainlink_fence.gltf", ["modular_chainlink_fence_double"], Vector3.ZERO, true, true, 0.0)
	if panel_mesh == null:
		return
	var holder := Node3D.new()
	holder.name = "ChainlinkPerimeter"
	holder.position = start_pos
	holder.rotation.y = yaw
	parent.add_child(holder)
	for i in range(segments):
		var mi := MeshInstance3D.new()
		mi.mesh = panel_mesh
		mi.position = Vector3(float(i) * 1.92, 0.0, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		holder.add_child(mi)
	var pbb: AABB = panel_mesh.get_aabb()
	var total_len: float = float(maxi(1, segments - 1)) * 1.92 + pbb.size.x
	var f_ctr_x: float = (float(maxi(1, segments - 1)) * 1.92) * 0.5 + pbb.get_center().x
	LandmarkCollision.attach_box_col(holder, Vector3(f_ctr_x, pbb.get_center().y, pbb.get_center().z), Vector3(total_len, maxf(1.8, pbb.size.y), maxf(0.18, pbb.size.z)), Vector3.ZERO)


static func place_floodlight_stand(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var holder := Node3D.new()
	holder.name = "YardFloodStand"
	holder.position = pos
	holder.rotation.y = yaw
	parent.add_child(holder)
	var stand_mesh: ArrayMesh = ForestMaterials.extract_gltf_kit_mesh(AssetPlacement.PROPS_BASE + "flood_lights/flood_lights.gltf", ["flood_lights_standing_double_c_*"], Vector3.ZERO, true, true, 0.0)
	if stand_mesh != null:
		var mi := MeshInstance3D.new()
		mi.mesh = stand_mesh
		holder.add_child(mi)
		LandmarkCollision.attach_box_col(holder, Vector3(0.0, 0.85, 0.0), Vector3(0.65, 1.70, 0.65), Vector3.ZERO)
	var spot := SpotLight3D.new()
	spot.position = Vector3(0.0, 1.48, 0.08)
	spot.rotation_degrees = Vector3(14.0, 180.0, 0.0)
	spot.light_color = Color(0.95, 0.96, 1.0)
	spot.light_energy = 5.5
	spot.spot_range = 24.0
	spot.spot_angle = 46.0
	spot.shadow_enabled = false
	holder.add_child(spot)


static func place_hd_expedition_tent(parent: Node3D, node_name: String, pos: Vector3, rot_y: float, assets: CascadeAssetBank) -> void:
	var tent := Node3D.new()
	tent.name = node_name
	tent.position = pos
	tent.rotation.y = rot_y
	parent.add_child(tent)

	var mat_tarp := ForestMaterials.build_canvas_material(Color(0.20, 0.25, 0.17), Vector2(2.4, 2.4))
	mat_tarp.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mat_pad := ForestMaterials.build_canvas_material(Color(0.14, 0.16, 0.15), Vector2(1.5, 1.5))
	var mat_rope := ForestMaterials.build_dark_metal_material(Color(0.46, 0.42, 0.34), 0.92, 0.0)

	LandmarkCollision.add_box_col(tent, Vector3(0.0, 0.03, 0.0), Vector3(1.85, 0.06, 2.35), mat_pad)
	var bag := LandmarkGeometry.make_box(Vector3(0.78, 0.14, 1.65), ForestMaterials.build_canvas_material(Color(0.28, 0.18, 0.13), Vector2(1.0, 1.0)))
	bag.position = Vector3(-0.32, 0.12, -0.1)
	tent.add_child(bag)

	var ridge := LandmarkGeometry.make_cyl(0.038, 2.65, assets.mat_creosote)
	ridge.position = Vector3(0.0, 1.38, 0.0)
	ridge.rotation.x = PI * 0.5
	tent.add_child(ridge)
	for ez in [-1.18, 1.18]:
		LandmarkGeometry.add_strut(tent, Vector3(-0.98, 0.0, ez), Vector3(0.06, 1.44, ez), 0.032, assets.mat_creosote)
		LandmarkGeometry.add_strut(tent, Vector3(0.98, 0.0, ez), Vector3(-0.06, 1.44, ez), 0.032, assets.mat_creosote)

	var side_w: float = 1.70
	var pitch_ang: float = atan2(1.38, 0.96)
	for sx in [-1.0, 1.0]:
		var flap := LandmarkGeometry.make_box(Vector3(side_w, 0.03, 2.46), mat_tarp)
		flap.position = Vector3(sx * 0.48, 0.69, 0.0)
		flap.rotation.z = -sx * pitch_ang
		tent.add_child(flap)
		LandmarkCollision.attach_box_col(tent, flap.position, Vector3(side_w, 0.05, 2.46), flap.rotation)
		for gz in [-0.95, 0.95]:
			LandmarkGeometry.add_strut(tent, Vector3(sx * 0.96, 0.10, gz), Vector3(sx * 1.38, 0.0, gz), 0.008, mat_rope)
			var peg := LandmarkGeometry.make_cyl(0.018, 0.24, assets.mat_dark_wood)
			peg.position = Vector3(sx * 1.38, 0.08, gz)
			peg.rotation.z = -sx * 0.28
			tent.add_child(peg)
	var rear_flap := LandmarkGeometry.make_box(Vector3(1.10, 0.88, 0.03), mat_tarp)
	rear_flap.position = Vector3(0.0, 0.44, -1.16)
	tent.add_child(rear_flap)
	LandmarkCollision.attach_box_col(tent, rear_flap.position, Vector3(1.10, 0.88, 0.08), Vector3.ZERO)


static func place_hd_log_pile(parent: Node3D, node_name: String, pos: Vector3, rot_y: float, assets: CascadeAssetBank) -> void:
	var pile := Node3D.new()
	pile.name = node_name
	pile.position = pos
	pile.rotation.y = rot_y
	parent.add_child(pile)
	var offsets: Array[Vector3] = [
		Vector3(0.0, 0.04, -0.30), Vector3(0.02, 0.04, 0.0), Vector3(-0.02, 0.04, 0.30),
		Vector3(0.01, 0.26, -0.15), Vector3(-0.01, 0.26, 0.15),
		Vector3(0.0, 0.48, 0.0),
	]
	for idx in range(offsets.size()):
		AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "dead_tree_trunk/dead_tree_trunk.gltf", pile, "LogTrunk_%d" % idx, offsets[idx], Vector3(0.0, (0.04 if idx % 2 == 0 else -0.04) + PI * 0.5, 0.0), Vector3(0.68, 0.94, 0.94), 0)
	for sx in [-0.48, 0.48]:
		for sz in [-0.62, 0.62]:
			var stake := LandmarkGeometry.make_cyl(0.038, 0.78, assets.mat_rusted_iron)
			stake.position = Vector3(sx, 0.39, sz)
			pile.add_child(stake)
	LandmarkCollision.attach_box_col(pile, Vector3(0.0, 0.36, 0.0), Vector3(1.05, 0.75, 2.05), Vector3.ZERO)


static func place_hd_rail_track(parent: Node3D, node_name: String, pos: Vector3, length_m: float, rot_y: float, assets: CascadeAssetBank) -> void:
	var trk := Node3D.new()
	trk.name = node_name
	trk.position = pos
	trk.rotation.y = rot_y
	parent.add_child(trk)
	var bed := LandmarkGeometry.make_box(Vector3(2.8, 0.10, length_m), assets.mat_concrete)
	bed.position = Vector3(0.0, 0.04, 0.0)
	trk.add_child(bed)
	var n_ties := int(maxf(4.0, length_m / 0.65))
	for i in range(n_ties):
		var tz: float = -length_m * 0.5 + (float(i) + 0.5) * (length_m / float(n_ties))
		var tie := LandmarkGeometry.make_box(Vector3(2.45, 0.13, 0.24), assets.mat_creosote)
		tie.position = Vector3(0.0, 0.12, tz)
		trk.add_child(tie)
	for rx in [-0.72, 0.72]:
		var rail_web := LandmarkGeometry.make_box(Vector3(0.08, 0.16, length_m), assets.mat_rusted_iron)
		rail_web.position = Vector3(rx, 0.24, 0.0)
		trk.add_child(rail_web)
		var rail_head := LandmarkGeometry.make_box(Vector3(0.11, 0.05, length_m), assets.mat_rusted_iron)
		rail_head.position = Vector3(rx, 0.31, 0.0)
		trk.add_child(rail_head)


static func place_hd_logging_flatcar(parent: Node3D, node_name: String, pos: Vector3, rot: Vector3, assets: CascadeAssetBank) -> void:
	var car := Node3D.new()
	car.name = node_name
	car.position = pos
	car.rotation = rot
	parent.add_child(car)
	for bz in [-2.2, 2.2]:
		var bogie := LandmarkGeometry.make_box(Vector3(1.85, 0.32, 1.35), assets.mat_rusted_iron)
		bogie.position = Vector3(0.0, 0.32, bz)
		car.add_child(bogie)
		for wx in [-0.74, 0.74]:
			for az in [-0.42, 0.42]:
				var wh := LandmarkGeometry.make_cyl(0.28, 0.10, assets.mat_rusted_iron)
				wh.position = Vector3(wx, 0.28, bz + az)
				wh.rotation.z = PI * 0.5
				car.add_child(wh)
	LandmarkCollision.add_box_col(car, Vector3(0.0, 0.62, 0.0), Vector3(2.45, 0.28, 6.8), assets.mat_rusted_iron)
	var deck := LandmarkGeometry.make_box(Vector3(2.38, 0.10, 6.65), assets.mat_creosote)
	deck.position = Vector3(0.0, 0.80, 0.0)
	car.add_child(deck)
	for sx in [-1.14, 1.14]:
		for sz in [-2.8, -1.0, 1.0, 2.8]:
			var st := LandmarkGeometry.make_box(Vector3(0.10, 1.45, 0.10), assets.mat_rusted_iron)
			st.position = Vector3(sx, 1.48, sz)
			car.add_child(st)
	place_hd_log_pile(car, "FlatcarTimberLoad", Vector3(0.0, 0.86, -1.6), 0.0, assets)
	place_hd_log_pile(car, "FlatcarTimberLoadB", Vector3(0.0, 0.86, 1.6), 0.04, assets)
	LandmarkCollision.attach_box_col(car, Vector3(0.0, 1.25, 0.0), Vector3(2.5, 1.8, 6.8), Vector3.ZERO)


static func place_hd_freight_boxcar(parent: Node3D, node_name: String, pos: Vector3, rot: Vector3, assets: CascadeAssetBank) -> void:
	var box := Node3D.new()
	box.name = node_name
	box.position = pos
	box.rotation = rot
	parent.add_child(box)
	var mat_boxcar := ForestMaterials.build_corrugated_iron_material(Color(0.32, 0.14, 0.12), Vector2(3.0, 1.5), true)
	for bz in [-2.3, 2.3]:
		var bogie := LandmarkGeometry.make_box(Vector3(1.85, 0.34, 1.4), assets.mat_rusted_iron)
		bogie.position = Vector3(0.0, 0.32, bz)
		box.add_child(bogie)
		for wx in [-0.74, 0.74]:
			for az in [-0.42, 0.42]:
				var wh := LandmarkGeometry.make_cyl(0.28, 0.10, assets.mat_rusted_iron)
				wh.position = Vector3(wx, 0.28, bz + az)
				wh.rotation.z = PI * 0.5
				box.add_child(wh)
	for cz in [-3.75, 3.75]:
		var coupler := LandmarkGeometry.make_box(Vector3(0.28, 0.20, 0.45), assets.mat_rusted_iron)
		coupler.position = Vector3(0.0, 0.62, cz)
		box.add_child(coupler)
	LandmarkCollision.add_box_col(box, Vector3(0.0, 0.62, 0.0), Vector3(2.68, 0.30, 7.2), assets.mat_rusted_iron)
	LandmarkCollision.add_box_col(box, Vector3(0.0, 1.88, 0.0), Vector3(2.56, 2.25, 6.9), mat_boxcar)
	var roof_l := LandmarkGeometry.make_box(Vector3(1.42, 0.10, 7.08), assets.mat_rusted_iron)
	roof_l.position = Vector3(-0.68, 3.06, 0.0)
	roof_l.rotation.z = 0.14
	box.add_child(roof_l)
	var roof_r := LandmarkGeometry.make_box(Vector3(1.42, 0.10, 7.08), assets.mat_rusted_iron)
	roof_r.position = Vector3(0.68, 3.06, 0.0)
	roof_r.rotation.z = -0.14
	box.add_child(roof_r)
	var catwalk := LandmarkGeometry.make_box(Vector3(0.42, 0.05, 7.12), assets.mat_creosote)
	catwalk.position = Vector3(0.0, 3.19, 0.0)
	box.add_child(catwalk)
	for rx in [-1.29, 1.29]:
		var top_rail := LandmarkGeometry.make_box(Vector3(0.10, 0.10, 6.95), assets.mat_rusted_iron)
		top_rail.position = Vector3(rx, 2.98, 0.0)
		box.add_child(top_rail)
		for rz in [-3.4, -2.1, -0.9, 0.9, 2.1, 3.4]:
			var rib := LandmarkGeometry.make_box(Vector3(0.08, 2.32, 0.12), assets.mat_rusted_iron)
			rib.position = Vector3(rx, 1.88, rz)
			box.add_child(rib)
	for sx in [-1.32, 1.32]:
		var door := LandmarkGeometry.make_box(Vector3(0.08, 2.02, 1.75), assets.mat_creosote)
		door.position = Vector3(sx, 1.78, 0.0)
		box.add_child(door)
		var d_track := LandmarkGeometry.make_box(Vector3(0.12, 0.07, 3.2), assets.mat_rusted_iron)
		d_track.position = Vector3(sx, 2.82, 0.0)
		box.add_child(d_track)
	for lx in [-0.72, -0.32]:
		var stile := LandmarkGeometry.make_box(Vector3(0.04, 2.55, 0.04), assets.mat_rusted_iron)
		stile.position = Vector3(lx, 1.90, 3.52)
		box.add_child(stile)
	for ry_i in range(6):
		var rung := LandmarkGeometry.make_box(Vector3(0.42, 0.035, 0.035), assets.mat_rusted_iron)
		rung.position = Vector3(-0.52, 0.85 + float(ry_i) * 0.38, 3.53)
		box.add_child(rung)


static func place_hd_trail_sign(parent: Node3D, node_name: String, pos: Vector3, rot_y: float, assets: CascadeAssetBank) -> void:
	var sign_root := Node3D.new()
	sign_root.name = node_name
	sign_root.position = pos
	sign_root.rotation.y = rot_y
	parent.add_child(sign_root)

	for px in [-0.52, 0.52]:
		var post := LandmarkGeometry.make_box(Vector3(0.10, 1.84, 0.10), assets.mat_creosote)
		post.position = Vector3(px, 0.92, 0.0)
		sign_root.add_child(post)

	var board := LandmarkGeometry.make_box(Vector3(0.96, 0.48, 0.055), assets.mat_plank)
	board.position = Vector3(0.0, 1.56, 0.0)
	sign_root.add_child(board)

	var lower_rail := LandmarkGeometry.make_box(Vector3(0.96, 0.10, 0.04), assets.mat_creosote)
	lower_rail.position = Vector3(0.0, 1.18, 0.0)
	sign_root.add_child(lower_rail)

	var sign_tex: Texture2D = null
	var decal_path := "res://assets/textures/decals/road_closed_sign.png"
	if ResourceLoader.exists(decal_path):
		sign_tex = ResourceLoader.load(decal_path) as Texture2D
	if sign_tex == null:
		var abs_p := ProjectSettings.globalize_path(decal_path)
		if FileAccess.file_exists(abs_p):
			var img := Image.load_from_file(abs_p)
			if img != null and not img.is_empty():
				sign_tex = ImageTexture.create_from_image(img)

	var mat_decal := StandardMaterial3D.new()
	mat_decal.roughness = 0.62
	mat_decal.metallic = 0.08
	if sign_tex != null:
		mat_decal.albedo_texture = sign_tex
	else:
		mat_decal.albedo_color = Color(0.76, 0.56, 0.16)

	for side in [1.0, -1.0]:
		var quad := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.92, 0.44)
		quad.mesh = qm
		quad.material_override = mat_decal
		quad.position = Vector3(0.0, 1.56, side * 0.030)
		if side < 0.0:
			quad.rotation.y = PI
		sign_root.add_child(quad)

	var mat_refl := ForestMaterials.build_emissive_material(Color(1.0, 0.62, 0.14), 1.45)
	for px in [-0.52, 0.52]:
		for side in [1.0, -1.0]:
			var refl := LandmarkGeometry.make_box(Vector3(0.068, 0.055, 0.015), mat_refl)
			refl.position = Vector3(px, 1.18, side * 0.056)
			sign_root.add_child(refl)

	LandmarkCollision.attach_box_col(sign_root, Vector3(0.0, 0.92, 0.0), Vector3(1.18, 1.88, 0.24), Vector3.ZERO)


static func place_decal_placard(parent: Node3D, node_name: String, decal_path: String, pos: Vector3, rot_y: float, size_xy: Vector2, assets: CascadeAssetBank, double_sided: bool = false) -> void:
	var pr := Node3D.new()
	pr.name = node_name
	pr.position = pos
	pr.rotation.y = rot_y
	parent.add_child(pr)
	var board := LandmarkGeometry.make_box(Vector3(size_xy.x + 0.06, size_xy.y + 0.06, 0.04), assets.mat_rusted_iron)
	pr.add_child(board)
	var tex: Texture2D = null
	if ResourceLoader.exists(decal_path):
		tex = ResourceLoader.load(decal_path) as Texture2D
	if tex == null:
		var abs_p := ProjectSettings.globalize_path(decal_path)
		if FileAccess.file_exists(abs_p):
			var img := Image.load_from_file(abs_p)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.56
	mat.metallic = 0.14
	if tex != null:
		mat.albedo_texture = tex
	else:
		mat.albedo_color = Color(0.68, 0.66, 0.60)
	var sides: Array[float] = [1.0]
	if double_sided:
		sides.append(-1.0)
	for sd in sides:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = size_xy
		q.mesh = qm
		q.material_override = mat
		q.position = Vector3(0.0, 0.0, sd * 0.023)
		if sd < 0.0:
			q.rotation.y = PI
		pr.add_child(q)


static func place_hd_highway_guardrail(root: Node3D, assets: CascadeAssetBank) -> void:
	var mat_steel := ForestMaterials.build_dark_metal_material(Color(0.46, 0.48, 0.50), 0.45, 0.85)
	var mat_refl := ForestMaterials.build_emissive_material(Color(1.0, 0.62, 0.12), 1.8)
	for zi in range(-5, 6):
		var gz: float = float(zi) * 2.5
		var post := LandmarkGeometry.make_box(Vector3(0.15, 0.88, 0.15), assets.mat_creosote)
		post.position = Vector3(-5.42, 0.42, gz)
		root.add_child(post)
		if zi % 2 == 0:
			var refl := LandmarkGeometry.make_box(Vector3(0.04, 0.09, 0.05), mat_refl)
			refl.position = Vector3(-5.33, 0.70, gz)
			root.add_child(refl)
	var rail_l := LandmarkGeometry.make_box(Vector3(0.09, 0.26, 26.5), mat_steel)
	rail_l.position = Vector3(-5.30, 0.62, 0.0)
	root.add_child(rail_l)
	LandmarkCollision.attach_box_col(root, Vector3(-5.35, 0.45, 0.0), Vector3(0.35, 0.90, 26.5), Vector3.ZERO)

	for side_z in [[-12.5, 4], [5.0, 4]]:
		var start_z: float = float(side_z[0])
		var n_posts: int = int(side_z[1])
		for k in range(n_posts):
			var gz: float = start_z + float(k) * 2.5
			var post := LandmarkGeometry.make_box(Vector3(0.15, 0.88, 0.15), assets.mat_creosote)
			post.position = Vector3(5.42, 0.42, gz)
			root.add_child(post)
			if k % 2 == 0:
				var refl := LandmarkGeometry.make_box(Vector3(0.04, 0.09, 0.05), mat_refl)
				refl.position = Vector3(5.33, 0.70, gz)
				root.add_child(refl)
	var rail_r_n := LandmarkGeometry.make_box(Vector3(0.09, 0.26, 8.2), mat_steel)
	rail_r_n.position = Vector3(5.30, 0.62, -8.8)
	root.add_child(rail_r_n)
	var rail_r_s := LandmarkGeometry.make_box(Vector3(0.09, 0.26, 8.2), mat_steel)
	rail_r_s.position = Vector3(5.30, 0.62, 8.8)
	root.add_child(rail_r_s)
	var snapped_post := LandmarkGeometry.make_box(Vector3(0.15, 0.58, 0.15), assets.mat_creosote)
	snapped_post.position = Vector3(5.40, 0.24, 4.55)
	snapped_post.rotation = Vector3(-0.16, 0.08, -0.22)
	root.add_child(snapped_post)
	var bent := LandmarkGeometry.make_box(Vector3(0.09, 0.26, 4.4), mat_steel)
	bent.position = Vector3(5.90, 0.36, 2.58)
	bent.rotation = Vector3(-0.115, -0.28, -0.14)
	root.add_child(bent)
	LandmarkCollision.attach_box_col(root, Vector3(5.35, 0.45, -8.8), Vector3(0.35, 0.90, 8.2), Vector3.ZERO)
	LandmarkCollision.attach_box_col(root, Vector3(5.35, 0.45, 8.8), Vector3(0.35, 0.90, 8.2), Vector3.ZERO)
