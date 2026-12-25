class_name StorytellingVignettes
extends RefCounted

# Places StoryLoreRegistry field documents and sparse body vignettes at eligible landmark sites.


static func build_storytelling_vignettes(
	root: Node3D,
	site: Dictionary,
	anchor_world: Vector3,
	sampler: TerrainSampler
) -> void:
	var sid: int = int(site.get("id", -1))
	var kind: int = int(site.get("kind", -1))
	var sub: String = String(site.get("subtype", ""))

	var crash_p: Vector3 = sampler.blueprint.crash_site_pos if sampler != null and sampler.blueprint != null else Vector3.ZERO
	var doc: Dictionary = StoryLoreRegistry.get_document_for_site(site, crash_p)
	if not doc.is_empty():
		var note_parent: Node3D = root
		var note_pos: Vector3 = Vector3.ZERO
		var use_binder: bool = (sid % 2 == 0) and kind != WorldBlueprint.StructureKind.ISOLATED_DISCOVERY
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
					AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_crate_01/wooden_crate_01.gltf", booth, "BoothNoteCrate", Vector3(0.55, 0.10, -0.45), Vector3(0.0, 0.3, 0.0), Vector3(0.55, 0.45, 0.45))
					note_pos = Vector3(0.55, 0.56, -0.45)
			WorldBlueprint.StructureKind.CAMPSITE_OR_DECOY:
				note_pos = Vector3(-0.18, 0.725, -2.55)
			WorldBlueprint.StructureKind.INDUSTRIAL_HUB:
				AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_crate_01/wooden_crate_01.gltf", root, "SiteNoteCrate_%d" % sid, Vector3(1.25, 0.15, 1.65), Vector3(0.0, 0.45, 0.0), Vector3(0.52, 0.38, 0.44))
				note_pos = Vector3(1.25, 0.54, 1.65)
			WorldBlueprint.StructureKind.FORESTRY_WORKSITE:
				var gy_fw: float = LandmarkGeometry.local_ground_y(site, anchor_world, sampler, Vector2(2.15, 2.55))
				AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_crate_01/wooden_crate_01.gltf", root, "SiteNoteCrate_%d" % sid, Vector3(2.15, gy_fw, 2.55), Vector3(0.0, 0.35, 0.0), Vector3(0.52, 0.38, 0.44))
				note_pos = Vector3(2.15, gy_fw + 0.39, 2.55)
			_:
				var lx: float = -0.85 if kind == WorldBlueprint.StructureKind.TUNNEL_PORTAL else (1.05 if kind == WorldBlueprint.StructureKind.ISOLATED_DISCOVERY else 1.25)
				var lz: float = 1.95 if kind == WorldBlueprint.StructureKind.TUNNEL_PORTAL else (1.25 if kind == WorldBlueprint.StructureKind.ISOLATED_DISCOVERY else 1.65)
				var gy: float = LandmarkGeometry.local_ground_y(site, anchor_world, sampler, Vector2(lx, lz))
				if kind == WorldBlueprint.StructureKind.TUNNEL_PORTAL:
					gy = maxf(0.05, gy)
				AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_crate_01/wooden_crate_01.gltf", root, "SiteNoteCrate_%d" % sid, Vector3(lx, gy, lz), Vector3(0.0, 0.45, 0.0), Vector3(0.52, 0.38, 0.44))
				note_pos = Vector3(lx, gy + 0.39, lz)

		if spawn_prop:
			var model_rel: String = "binder_notebook/binder_notebook.gltf" if use_binder else "clipboard/clipboard.gltf"
			AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + model_rel, note_parent, "LoreNoteProp_%d" % sid, note_pos, Vector3(0.0, 0.38, 0.0), Vector3.ONE * 1.15)
		LandmarkCollision.tag_interactable(note_parent, note_pos + Vector3(0.0, 0.08, 0.0), Vector3(0.58, 0.42, 0.58), "field_note", "Read " + String(doc.get("medium", "Field Note")), {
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
					AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "vintage_flashlight/vintage_flashlight.gltf", cab, "FallenTorch_%d" % sid, Vector3(0.62, 0.12, 0.25), Vector3(0.0, 0.85, PI * 0.5), Vector3.ONE)
			WorldBlueprint.StructureKind.RELAY_TOWER:
				var gy := LandmarkGeometry.local_ground_y(site, anchor_world, sampler, Vector2(-1.95, -4.25))
				body_pos = Vector3(-1.95, gy, -4.25)
				body_yaw = 0.15
				AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "adjustable_wrench/adjustable_wrench.gltf", root, "LinemanWrench_%d" % sid, Vector3(-1.55, gy + 0.04, -3.95), Vector3(0.0, 0.5, 0.0), Vector3.ONE)
			WorldBlueprint.StructureKind.ABANDONED_VEHICLE:
				var v_off := Vector2(-1.55, 2.35) if sub == "forestry_pickup" else Vector2(-1.65, 0.45)
				var gy := LandmarkGeometry.local_ground_y(site, anchor_world, sampler, v_off)
				body_pos = Vector3(v_off.x, gy, v_off.y)
				body_yaw = -1.2
				AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "vintage_flashlight/vintage_flashlight.gltf", root, "DriverTorch_%d" % sid, Vector3(v_off.x - 0.35, gy + 0.03, v_off.y + 0.30), Vector3(0.0, 0.4, PI * 0.5), Vector3.ONE)
			WorldBlueprint.StructureKind.SAFE_HOUSE:
				var gy := LandmarkGeometry.local_ground_y(site, anchor_world, sampler, Vector2(2.35, 3.85))
				body_pos = Vector3(2.35, gy, 3.85)
				body_yaw = 0.25
			WorldBlueprint.StructureKind.FORESTRY_WORKSITE:
				var gy := LandmarkGeometry.local_ground_y(site, anchor_world, sampler, Vector2(-1.55, 1.35))
				body_pos = Vector3(-1.55, gy, 1.35)
				body_yaw = 0.85
				AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "clipboard/clipboard.gltf", root, "SurveyorClip_%d" % sid, Vector3(-1.25, gy + 0.03, 1.05), Vector3(0.0, 0.45, 0.0), Vector3.ONE)
			WorldBlueprint.StructureKind.TUNNEL_PORTAL:
				var gy := maxf(0.05, LandmarkGeometry.local_ground_y(site, anchor_world, sampler, Vector2(-2.0, 3.35)))
				body_pos = Vector3(-2.0, gy, 3.35)
				body_yaw = -0.35
				AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "vintage_flashlight/vintage_flashlight.gltf", root, "SurveyorTorch_%d" % sid, Vector3(-1.62, gy + 0.03, 3.05), Vector3(0.0, 1.1, PI * 0.5), Vector3.ONE)
			_:
				var bx: float = 2.35 if kind == WorldBlueprint.StructureKind.ISOLATED_DISCOVERY else 1.75
				var bz: float = 2.55 if kind == WorldBlueprint.StructureKind.ISOLATED_DISCOVERY else 2.35
				var gy := LandmarkGeometry.local_ground_y(site, anchor_world, sampler, Vector2(bx, bz))
				body_pos = Vector3(bx, gy, bz)
				body_yaw = 2.45
				AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "seadogs_compass/seadogs_compass.gltf", root, "SmashedCompass_%d" % sid, Vector3(bx - 0.42, gy + 0.03, bz - 0.32), Vector3(0.18, 1.2, 0.0), Vector3.ONE * 1.2)
		PosedBodyBuilder.spawn_posed_body_vignette(body_parent, body_pos, body_yaw, bv, sid)
