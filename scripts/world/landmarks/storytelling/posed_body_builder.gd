class_name PosedBodyBuilder
extends RefCounted

# Assembles clothed, posed corpse vignettes with inspectable loot/observation metadata.


static func spawn_posed_body_vignette(parent: Node3D, pos: Vector3, yaw_rad: float, bv: Dictionary, sid: int) -> void:
	var body_ps: PackedScene = AssetPlacement.load_scene("res://assets/characters/base_body_anim.glb")
	if body_ps == null:
		return
	var holder := Node3D.new()
	holder.name = "FallenBody_%s_%d" % [String(bv["id"]), sid]
	holder.position = pos
	holder.rotation.y = yaw_rad
	parent.add_child(holder)

	var inst: Node3D = body_ps.instantiate() as Node3D
	inst.rotation.y = PI
	holder.add_child(inst)

	for ap_node in inst.find_children("*", "AnimationPlayer", true, false):
		var ap := ap_node as AnimationPlayer
		if ap.has_animation("idle"):
			ap.play("idle")
			ap.seek(0.1, true)
			ap.stop(true)
		else:
			ap.stop(true)
		ap.free()

	var skel_arr := inst.find_children("*", "Skeleton3D", true, false)
	if not skel_arr.is_empty():
		var skel := skel_arr[0] as Skeleton3D
		for pf in ["clothing_shirt.glb", "clothing_jeans.glb", "clothing_boots.glb", "clothing_jacket.glb", "hair_short04.glb"]:
			var cps: PackedScene = AssetPlacement.load_scene("res://assets/characters/" + pf)
			if cps == null:
				continue
			var ci := cps.instantiate()
			for mi in ci.find_children("*", "MeshInstance3D", true, false):
				var dup := (mi as MeshInstance3D).duplicate() as MeshInstance3D
				dup.skin = (mi as MeshInstance3D).skin
				dup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				skel.add_child(dup)
				dup.skeleton = NodePath("..")
			ci.free()

		var outfit: String = String(bv.get("outfit", "camper"))
		var coat_col := Color(0.46, 0.52, 0.42) if outfit == "squad" else (Color(0.26, 0.32, 0.24) if outfit == "ranger" else (Color(0.48, 0.38, 0.18) if outfit == "lineman" else (Color(0.32, 0.36, 0.42) if outfit == "soils" else Color(0.38, 0.24, 0.20))))
		for mi_node in skel.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_node as MeshInstance3D
			if mi.mesh == null:
				continue
			for s in range(mi.mesh.get_surface_count()):
				var src := mi.get_active_material(s)
				if not (src is StandardMaterial3D):
					continue
				var mat := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
				var mn := String(mi.name)
				if mn == "Cloth_jacket":
					mat.albedo_color = coat_col
					mat.roughness = 0.88
					mat.metallic_specular = 0.16
					mat.clearcoat_enabled = false
				elif mn == "Cloth_shirt":
					mat.albedo_color = Color(0.40, 0.42, 0.38) if outfit == "squad" else mat.albedo_color
					mat.roughness = 0.90
					mat.metallic_specular = 0.14
				elif mn == "Cloth_jeans":
					mat.albedo_color = Color(0.34, 0.38, 0.32) if outfit == "squad" else Color(0.24, 0.28, 0.34)
					mat.roughness = 0.90
					mat.metallic_specular = 0.14
					mat.clearcoat_enabled = false
				elif mn == "Cloth_boots":
					mat.albedo_color = Color(0.24, 0.20, 0.16) if outfit == "squad" else Color(0.20, 0.16, 0.12)
					mat.roughness = 0.56
					mat.clearcoat_enabled = true
					mat.clearcoat = 0.22
					mat.clearcoat_roughness = 0.34
				elif String(mat.resource_name).begins_with("Skin"):
					var is_dead: bool = String(bv.get("pose", "")) != "seated_drive"
					mat.albedo_color = Color(0.58, 0.51, 0.47) if is_dead else Color(0.76, 0.64, 0.55)
					mat.roughness = 0.74 if is_dead else 0.68
					mat.metallic_specular = 0.22
					mat.subsurf_scatter_enabled = true
					mat.subsurf_scatter_strength = 0.12
					mat.clearcoat_enabled = false
				elif String(mat.resource_name).to_lower().contains("eye"):
					# Darken eyes on corpses so dead crew don't stare brightly into headlights
					if String(bv.get("pose", "")) != "seated_drive":
						mat.albedo_color = Color(0.10, 0.09, 0.09)
						mat.roughness = 0.85
				mi.set_surface_override_material(s, mat)

		var pose_name: String = String(bv.get("pose", "collapsed_wall"))
		if outfit == "squad":
			_attach_squad_tactical_headgear(skel)
		if skel.is_inside_tree():
			SkeletonPoseController.pose_corpse_skeleton(inst, skel, pose_name)
		else:
			skel.tree_entered.connect(func() -> void:
				SkeletonPoseController.pose_corpse_skeleton(inst, skel, pose_name)
			, CONNECT_ONE_SHOT)

	var pose_id: String = String(bv.get("pose", "collapsed_wall"))
	var is_prone: bool = (pose_id == "lying_flat" or pose_id == "curled_ground")
	var col_pos := Vector3(0.0, 0.13, 0.0) if is_prone else Vector3(0.0, 0.45, 0.0)
	var col_size := Vector3(0.85, 0.26, 0.85) if is_prone else Vector3(0.95, 0.95, 0.95)
	LandmarkCollision.tag_interactable(holder, col_pos, col_size, "body_inspect", String(bv.get("tag", "Inspect Body")), {
		"pickup_id": String(bv["pickup_id"]),
		"loot_kind": String(bv["loot"]),
		"obs_text": String(bv["obs"]),
		"body_title": String(bv["tag"]).to_upper(),
	})


static func _attach_squad_tactical_headgear(skel: Skeleton3D) -> void:
	if skel.find_bone("head") < 0:
		return
	var att := BoneAttachment3D.new()
	att.name = "SquadHeadgear"
	att.bone_name = "head"
	skel.add_child(att)

	# Matte OD-green PASGT Kevlar ballistic helmet (zero plastic bowling-ball gloss!)
	var helmet_mat := StandardMaterial3D.new()
	helmet_mat.albedo_color = Color(0.14, 0.17, 0.12)
	helmet_mat.roughness = 0.88
	helmet_mat.metallic_specular = 0.14
	helmet_mat.clearcoat_enabled = false

	var gear_black := StandardMaterial3D.new()
	gear_black.albedo_color = Color(0.045, 0.05, 0.05)
	gear_black.roughness = 0.88
	gear_black.metallic = 0.10

	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = Color(0.03, 0.04, 0.05)
	visor_mat.roughness = 0.12
	visor_mat.metallic = 0.68
	visor_mat.clearcoat_enabled = true
	visor_mat.clearcoat = 0.85
	visor_mat.clearcoat_roughness = 0.06

	# Tightly seated dome shell wrapping snugly down over hairline & upper brow
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.114; sm.height = 0.135
	sm.radial_segments = 24; sm.rings = 14; sm.is_hemisphere = true
	dome.mesh = sm
	dome.position = Vector3(0.0, 0.064, -0.008)
	dome.scale = Vector3(1.02, 1.06, 1.16)
	dome.rotation.x = deg_to_rad(-10.0)
	dome.material_override = helmet_mat
	att.add_child(dome)

	# Flared lower Kevlar brim hugging the browline & temples
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new(); tm.inner_radius = 0.098; tm.outer_radius = 0.118
	rim.mesh = tm
	rim.position = Vector3(0.0, 0.064, -0.010)
	rim.scale = Vector3(1.02, 0.42, 1.16)
	rim.rotation.x = deg_to_rad(-10.0)
	rim.material_override = helmet_mat
	att.add_child(rim)

	# Front NVG rhino mount shroud
	var nvg := MeshInstance3D.new()
	var nb := BoxMesh.new(); nb.size = Vector3(0.040, 0.036, 0.018)
	nvg.mesh = nb; nvg.position = Vector3(0.0, 0.118, 0.114)
	nvg.rotation.x = deg_to_rad(-18.0); nvg.material_override = gear_black
	att.add_child(nvg)

	# Smoked tactical goggles mounted cleanly against browline / upper helmet rim
	var gog := MeshInstance3D.new()
	var gb := BoxMesh.new(); gb.size = Vector3(0.132, 0.034, 0.036)
	gog.mesh = gb; gog.position = Vector3(0.0, 0.056, 0.094)
	gog.material_override = visor_mat
	att.add_child(gog)

	var strap := MeshInstance3D.new()
	var stb := TorusMesh.new(); stb.inner_radius = 0.096; stb.outer_radius = 0.106
	strap.mesh = stb; strap.position = Vector3(0.0, 0.060, -0.002)
	strap.scale = Vector3(1.01, 0.85, 1.12); strap.material_override = gear_black
	att.add_child(strap)

	# Compact tactical comms earcups + subtle boom mic (no rigid collar ring)
	for side in [-1.0, 1.0]:
		var cup := MeshInstance3D.new()
		var cb := CylinderMesh.new(); cb.top_radius = 0.030; cb.bottom_radius = 0.030; cb.height = 0.022
		cup.mesh = cb; cup.position = Vector3(side * 0.092, 0.032, -0.004)
		cup.rotation.z = PI * 0.5; cup.material_override = gear_black
		att.add_child(cup)
	var mic := MeshInstance3D.new()
	var mb := CylinderMesh.new(); mb.top_radius = 0.003; mb.bottom_radius = 0.004; mb.height = 0.085
	mic.mesh = mb; mic.position = Vector3(0.066, 0.006, 0.058)
	mic.rotation = Vector3(deg_to_rad(74.0), deg_to_rad(-28.0), 0.0)
	mic.material_override = gear_black
	att.add_child(mic)
