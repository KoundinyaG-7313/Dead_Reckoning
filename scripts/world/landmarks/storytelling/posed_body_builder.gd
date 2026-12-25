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
		var coat_col := Color(0.14, 0.17, 0.13) if outfit == "squad" else (Color(0.20, 0.25, 0.19) if outfit == "ranger" else (Color(0.42, 0.34, 0.16) if outfit == "lineman" else (Color(0.26, 0.30, 0.35) if outfit == "soils" else Color(0.32, 0.20, 0.18))))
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
					mat.roughness = 0.90
					mat.metallic_specular = 0.14
					mat.clearcoat_enabled = false
				elif mn == "Cloth_shirt":
					mat.albedo_color = Color(0.16, 0.17, 0.15) if outfit == "squad" else mat.albedo_color
					mat.roughness = 0.92
					mat.metallic_specular = 0.12
				elif mn == "Cloth_jeans":
					mat.albedo_color = Color(0.12, 0.14, 0.12) if outfit == "squad" else Color(0.18, 0.21, 0.26)
					mat.roughness = 0.92
					mat.metallic_specular = 0.12
					mat.clearcoat_enabled = false
				elif mn == "Cloth_boots":
					mat.albedo_color = Color(0.08, 0.08, 0.07) if outfit == "squad" else Color(0.14, 0.11, 0.09)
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
		if skel.is_inside_tree():
			SkeletonPoseController.pose_corpse_skeleton(inst, skel, pose_name)
		else:
			skel.tree_entered.connect(func() -> void:
				SkeletonPoseController.pose_corpse_skeleton(inst, skel, pose_name)
			, CONNECT_ONE_SHOT)

	LandmarkCollision.tag_interactable(holder, Vector3(0.0, 0.45, 0.0), Vector3(0.95, 0.95, 0.95), "body_inspect", String(bv.get("tag", "Inspect Body")), {
		"pickup_id": String(bv["pickup_id"]),
		"loot_kind": String(bv["loot"]),
		"obs_text": String(bv["obs"]),
		"body_title": String(bv["tag"]).to_upper(),
	})
