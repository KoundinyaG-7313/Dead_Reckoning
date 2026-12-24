class_name LandmarkVignettes
extends RefCounted

# Composes sparse environmental storytelling vignettes (field documents, clipboards,
# binders, posed body scenes, and damaged gear) linked to StoryLoreRegistry.

const PROPS_HD_BASE: String = "res://assets/models/props_hd/"


static func build_storytelling_vignettes(
	root: Node3D,
	site: Dictionary,
	anchor_world: Vector3,
	sampler: TerrainSampler,
	place_gltf_cb: Callable
) -> void:
	var sid: int = int(site.get("id", -1))
	var kind: int = int(site.get("kind", -1))
	var sub: String = String(site.get("subtype", ""))

	var crash_p: Vector3 = sampler.blueprint.crash_site_pos if sampler != null and sampler.blueprint != null else Vector3.ZERO
	var doc: Dictionary = StoryLoreRegistry.get_document_for_site(site, crash_p)
	if not doc.is_empty():
		var note_parent: Node3D = root
		var note_pos: Vector3 = Vector3.ZERO
		var use_binder: bool = (sid % 2 == 0)
		var spawn_prop: bool = true

		match kind:
			WorldBlueprint.StructureKind.CRASH_SITE:
				note_pos = Vector3(4.0, 0.06, -2.5)
				spawn_prop = false
			WorldBlueprint.StructureKind.RANGER_OUTPOST:
				var cab := root.get_node_or_null("OutpostMainCabin") as Node3D
				if cab != null:
					note_parent = cab
					note_pos = Vector3(1.05, 0.80, -0.24)
					spawn_prop = false
			WorldBlueprint.StructureKind.RELAY_TOWER:
				var shack := LandmarkPrimitives.find_direct_child_containing(root, "RelayGenerator")
				if shack != null:
					note_parent = shack
					note_pos = Vector3(0.76, 0.78, 0.28)
			WorldBlueprint.StructureKind.SAFE_HOUSE:
				var deck := root.get_node_or_null("DeckFloor") as Node3D
				if deck != null:
					note_parent = deck
					note_pos = Vector3(1.12, 0.765, -0.18)
			WorldBlueprint.StructureKind.FINALE_CACHE:
				note_pos = Vector3(0.25, 0.948, -0.82)
			WorldBlueprint.StructureKind.QUARANTINE_GATE:
				var booth := root.get_node_or_null("GateGuardBooth") as Node3D
				if booth != null:
					note_parent = booth
					place_gltf_cb.call(PROPS_HD_BASE + "wooden_crate_01/wooden_crate_01.gltf", booth, "BoothNoteCrate", Vector3(0.55, 0.10, -0.45), Vector3(0.0, 0.3, 0.0), Vector3(0.55, 0.45, 0.45))
					note_pos = Vector3(0.55, 0.56, -0.45)
			WorldBlueprint.StructureKind.CAMPSITE_OR_DECOY:
				note_pos = Vector3(-0.18, 0.725, -2.55)
			WorldBlueprint.StructureKind.INDUSTRIAL_HUB:
				place_gltf_cb.call(PROPS_HD_BASE + "wooden_crate_01/wooden_crate_01.gltf", root, "SiteNoteCrate_%d" % sid, Vector3(1.25, 0.15, 1.65), Vector3(0.0, 0.45, 0.0), Vector3(0.52, 0.38, 0.44))
				note_pos = Vector3(1.25, 0.54, 1.65)
			WorldBlueprint.StructureKind.FORESTRY_WORKSITE:
				var gy_fw: float = LandmarkPrimitives.local_ground_y(site, anchor_world, sampler, Vector2(2.15, 2.55))
				place_gltf_cb.call(PROPS_HD_BASE + "wooden_crate_01/wooden_crate_01.gltf", root, "SiteNoteCrate_%d" % sid, Vector3(2.15, gy_fw, 2.55), Vector3(0.0, 0.35, 0.0), Vector3(0.52, 0.38, 0.44))
				note_pos = Vector3(2.15, gy_fw + 0.39, 2.55)
			_:
				var lx: float = -0.85 if kind == WorldBlueprint.StructureKind.TUNNEL_PORTAL else 1.25
				var lz: float = 1.95 if kind == WorldBlueprint.StructureKind.TUNNEL_PORTAL else 1.65
				var gy: float = LandmarkPrimitives.local_ground_y(site, anchor_world, sampler, Vector2(lx, lz))
				if kind == WorldBlueprint.StructureKind.TUNNEL_PORTAL:
					gy = maxf(0.05, gy)
				place_gltf_cb.call(PROPS_HD_BASE + "wooden_crate_01/wooden_crate_01.gltf", root, "SiteNoteCrate_%d" % sid, Vector3(lx, gy, lz), Vector3(0.0, 0.45, 0.0), Vector3(0.52, 0.38, 0.44))
				note_pos = Vector3(lx, gy + 0.39, lz)

		if spawn_prop:
			var model_rel: String = "binder_notebook/binder_notebook.gltf" if use_binder else "clipboard/clipboard.gltf"
			place_gltf_cb.call(PROPS_HD_BASE + model_rel, note_parent, "LoreNoteProp_%d" % sid, note_pos, Vector3(0.0, 0.38, 0.0), Vector3.ONE * 1.15)
		LandmarkPrimitives.tag_interactable(note_parent, note_pos + Vector3(0.0, 0.08, 0.0), Vector3(0.58, 0.42, 0.58), "field_note", "Read " + String(doc.get("medium", "Field Note")), {
			"clue_key": String(doc["clue_key"]),
			"doc_id": String(doc["doc_id"]),
			"site_id": sid,
		})

	var bv: Dictionary = StoryLoreRegistry.get_body_vignette_for_site(site)
	if not bv.is_empty():
		var body_parent: Node3D = root
		var body_pos: Vector3 = Vector3.ZERO
		var body_yaw: float = 0.0
		match kind:
			WorldBlueprint.StructureKind.RANGER_OUTPOST:
				var cab := root.get_node_or_null("OutpostMainCabin") as Node3D
				if cab != null:
					body_parent = cab
					body_pos = Vector3(1.05, 0.12, 0.14)
					body_yaw = PI
					place_gltf_cb.call(PROPS_HD_BASE + "vintage_flashlight/vintage_flashlight.gltf", cab, "FallenTorch_%d" % sid, Vector3(0.62, 0.12, 0.25), Vector3(0.0, 0.85, PI * 0.5), Vector3.ONE)
			WorldBlueprint.StructureKind.RELAY_TOWER:
				var gy := LandmarkPrimitives.local_ground_y(site, anchor_world, sampler, Vector2(-1.95, -4.25))
				body_pos = Vector3(-1.95, gy, -4.25)
				body_yaw = 0.15
				place_gltf_cb.call(PROPS_HD_BASE + "adjustable_wrench/adjustable_wrench.gltf", root, "LinemanWrench_%d" % sid, Vector3(-1.55, gy + 0.04, -3.95), Vector3(0.0, 0.5, 0.0), Vector3.ONE)
			WorldBlueprint.StructureKind.ABANDONED_VEHICLE:
				var v_off := Vector2(-1.55, 2.35) if sub == "forestry_pickup" else Vector2(-1.65, 0.45)
				var gy := LandmarkPrimitives.local_ground_y(site, anchor_world, sampler, v_off)
				body_pos = Vector3(v_off.x, gy, v_off.y)
				body_yaw = -1.2
				place_gltf_cb.call(PROPS_HD_BASE + "vintage_flashlight/vintage_flashlight.gltf", root, "DriverTorch_%d" % sid, Vector3(v_off.x - 0.35, gy + 0.03, v_off.y + 0.30), Vector3(0.0, 0.4, PI * 0.5), Vector3.ONE)
			WorldBlueprint.StructureKind.SAFE_HOUSE:
				var gy := LandmarkPrimitives.local_ground_y(site, anchor_world, sampler, Vector2(2.35, 3.85))
				body_pos = Vector3(2.35, gy, 3.85)
				body_yaw = 0.25
			WorldBlueprint.StructureKind.FORESTRY_WORKSITE:
				var gy := LandmarkPrimitives.local_ground_y(site, anchor_world, sampler, Vector2(-1.55, 1.35))
				body_pos = Vector3(-1.55, gy, 1.35)
				body_yaw = 0.85
				place_gltf_cb.call(PROPS_HD_BASE + "clipboard/clipboard.gltf", root, "SurveyorClip_%d" % sid, Vector3(-1.25, gy + 0.03, 1.05), Vector3(0.0, 0.45, 0.0), Vector3.ONE)
			WorldBlueprint.StructureKind.TUNNEL_PORTAL:
				var gy := maxf(0.05, LandmarkPrimitives.local_ground_y(site, anchor_world, sampler, Vector2(-2.0, 3.35)))
				body_pos = Vector3(-2.0, gy, 3.35)
				body_yaw = -0.35
				place_gltf_cb.call(PROPS_HD_BASE + "vintage_flashlight/vintage_flashlight.gltf", root, "SurveyorTorch_%d" % sid, Vector3(-1.62, gy + 0.03, 3.05), Vector3(0.0, 1.1, PI * 0.5), Vector3.ONE)
			_:
				var gy := LandmarkPrimitives.local_ground_y(site, anchor_world, sampler, Vector2(1.75, 2.35))
				body_pos = Vector3(1.75, gy, 2.35)
				body_yaw = 2.45
				place_gltf_cb.call(PROPS_HD_BASE + "seadogs_compass/seadogs_compass.gltf", root, "SmashedCompass_%d" % sid, Vector3(1.45, gy + 0.03, 2.05), Vector3(0.18, 1.2, 0.0), Vector3.ONE * 1.2)
		spawn_posed_body_vignette(body_parent, body_pos, body_yaw, bv, sid)


static func spawn_posed_body_vignette(parent: Node3D, pos: Vector3, yaw_rad: float, bv: Dictionary, sid: int) -> void:
	var body_ps: PackedScene = LandmarkPrimitives.load_scene("res://assets/characters/base_body_anim.glb")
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
			var cps: PackedScene = LandmarkPrimitives.load_scene("res://assets/characters/" + pf)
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
		var coat_col := Color(0.20, 0.25, 0.19) if outfit == "ranger" else (Color(0.42, 0.34, 0.16) if outfit == "lineman" else (Color(0.26, 0.30, 0.35) if outfit == "soils" else Color(0.32, 0.20, 0.18)))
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
					mat.roughness = 0.72
				elif mn == "Cloth_jeans":
					mat.albedo_color = Color(0.18, 0.21, 0.26)
					mat.roughness = 0.85
				elif mn == "Cloth_boots":
					mat.albedo_color = Color(0.14, 0.11, 0.09)
					mat.roughness = 0.65
				elif String(mat.resource_name).begins_with("Skin"):
					mat.albedo_color = Color(0.62, 0.59, 0.56)
					mat.roughness = 0.78
				mi.set_surface_override_material(s, mat)

		pose_corpse_skeleton(inst, skel, String(bv.get("pose", "collapsed_wall")))

	LandmarkPrimitives.tag_interactable(holder, Vector3(0.0, 0.45, 0.0), Vector3(0.95, 0.95, 0.95), "body_inspect", String(bv.get("tag", "Inspect Body")), {
		"pickup_id": String(bv["pickup_id"]),
		"loot_kind": String(bv["loot"]),
		"obs_text": String(bv["obs"]),
		"body_title": String(bv["tag"]).to_upper(),
	})


static func pose_corpse_skeleton(inst: Node3D, skel: Skeleton3D, pose_kind: String) -> void:
	var add_delta := func(bname: String, axis: Vector3, deg: float) -> void:
		var bi := skel.find_bone(bname)
		if bi >= 0:
			var cur := skel.get_bone_pose_rotation(bi)
			skel.set_bone_pose_rotation(bi, cur * Quaternion(axis.normalized(), deg_to_rad(deg)))

	match pose_kind:
		"seated_slump":
			inst.position.y = -0.36
			add_delta.call("thigh_l", Vector3.LEFT, 78.0)
			add_delta.call("thigh_r", Vector3.LEFT, 78.0)
			add_delta.call("calf_l", Vector3.RIGHT, 74.0)
			add_delta.call("calf_r", Vector3.RIGHT, 74.0)
			add_delta.call("spine_01", Vector3.LEFT, 26.0)
			add_delta.call("spine_02", Vector3.LEFT, 18.0)
			add_delta.call("head", Vector3.LEFT, 30.0)
			add_delta.call("upperarm_l", Vector3.LEFT, 28.0)
			add_delta.call("upperarm_r", Vector3.LEFT, 34.0)
			add_delta.call("lowerarm_l", Vector3.LEFT, 35.0)
			add_delta.call("lowerarm_r", Vector3.LEFT, 42.0)
		"curled_ground":
			inst.position.y = 0.16
			inst.rotation.z = deg_to_rad(86.0)
			add_delta.call("thigh_l", Vector3.LEFT, 70.0)
			add_delta.call("thigh_r", Vector3.LEFT, 62.0)
			add_delta.call("calf_l", Vector3.RIGHT, 88.0)
			add_delta.call("calf_r", Vector3.RIGHT, 82.0)
			add_delta.call("spine_01", Vector3.LEFT, 22.0)
			add_delta.call("head", Vector3.LEFT, 24.0)
			add_delta.call("upperarm_l", Vector3.LEFT, 38.0)
			add_delta.call("upperarm_r", Vector3.LEFT, 30.0)
			add_delta.call("lowerarm_l", Vector3.LEFT, 58.0)
			add_delta.call("lowerarm_r", Vector3.LEFT, 48.0)
		_:
			inst.position.y = -0.72
			add_delta.call("thigh_l", Vector3.LEFT, 82.0)
			add_delta.call("thigh_r", Vector3.LEFT, 78.0)
			add_delta.call("calf_l", Vector3.RIGHT, 14.0)
			add_delta.call("calf_r", Vector3.RIGHT, 22.0)
			add_delta.call("spine_01", Vector3.RIGHT, 14.0)
			add_delta.call("spine_03", Vector3.LEFT, 16.0)
			add_delta.call("head", Vector3.LEFT, 28.0)
			add_delta.call("head", Vector3.FORWARD, 18.0)
			add_delta.call("upperarm_l", Vector3.LEFT, 16.0)
			add_delta.call("upperarm_r", Vector3.LEFT, 18.0)
			add_delta.call("lowerarm_l", Vector3.LEFT, 22.0)
			add_delta.call("lowerarm_r", Vector3.LEFT, 18.0)
	skel.force_update_all_bone_transforms()
