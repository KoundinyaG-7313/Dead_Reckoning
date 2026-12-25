class_name IsolatedDiscoveryBuilder
extends RefCounted

# Builds small isolated wilderness discovery sites (cairns, sheds, stands, pumps, dropped packs).


static func build(root: Node3D, site: Dictionary, assets: CascadeAssetBank, flickers: Array) -> void:
	var sid: int = int(site["id"])
	var sub: String = String(site.get("subtype", "survey_cairn"))

	match sub:
		"trail_cairn":
			AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "CairnRockA", Vector3(0.0, -0.18, 0.0), Vector3(0.0, 0.4, 0.0), Vector3.ONE * 0.72)
			AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "CairnRockB", Vector3(0.04, 0.34, -0.02), Vector3(0.1, 1.8, -0.08), Vector3.ONE * 0.44)
			var stake := LandmarkGeometry.make_cyl(0.045, 1.55, assets.mat_creosote)
			stake.position = Vector3(0.46, 0.72, 0.12)
			root.add_child(stake)
			LandmarkCollision.attach_box_col(root, stake.position, Vector3(0.10, 1.55, 0.10), Vector3.ZERO)
			var arrow_arm := LandmarkGeometry.make_box(Vector3(0.08, 0.14, 0.66), assets.mat_plank)
			arrow_arm.position = Vector3(0.46, 1.38, 0.34)
			root.add_child(arrow_arm)
			var flag_mat := ForestMaterials.build_emissive_material(Color(0.95, 0.32, 0.10), 0.9)
			var ribbon := LandmarkGeometry.make_box(Vector3(0.04, 0.24, 0.16), flag_mat)
			ribbon.position = Vector3(0.46, 1.24, 0.56)
			root.add_child(ribbon)
			EnvironmentalDressing.dress_clearing_perimeter(root, 0.9, 3.6, 5, sid * 19 + 3, false)
		"milepost_sign":
			var mp := LandmarkGeometry.make_box(Vector3(0.14, 2.05, 0.14), assets.mat_creosote)
			mp.position = Vector3(0.0, 0.98, 0.0)
			root.add_child(mp)
			LandmarkCollision.attach_box_col(root, mp.position, Vector3(0.18, 2.05, 0.18), Vector3.ZERO)
			# Offset sign cleanly in front of the -X post face so the timber post never slices across the legend
			StructuralDetails.place_decal_placard(root, "MilepostArrowBoard", "res://assets/textures/decals/milepost_arrow.png", Vector3(-0.102, 1.72, 0.24), -PI * 0.5, Vector2(1.24, 0.31), assets, false)
			for bz in [-0.02, 0.18]:
				var brk := LandmarkGeometry.make_box(Vector3(0.04, 0.06, 0.18), assets.mat_rusted_iron)
				brk.position = Vector3(-0.072, 1.72 + (0.09 if bz < 0.0 else -0.09), 0.04)
				root.add_child(brk)
			var refl_bezel := LandmarkGeometry.make_box(Vector3(0.035, 0.14, 0.085), assets.mat_rusted_iron)
			refl_bezel.position = Vector3(-0.075, 1.28, 0.0)
			root.add_child(refl_bezel)
			var refl := LandmarkGeometry.make_box(Vector3(0.016, 0.105, 0.055), ForestMaterials.build_emissive_material(Color(0.92, 0.46, 0.08), 0.55))
			refl.position = Vector3(-0.088, 1.28, 0.0)
			root.add_child(refl)
			AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "MileRock", Vector3(-0.42, -0.18, 0.28), Vector3(0.0, 1.1, 0.0), Vector3.ONE * 0.52)
			EnvironmentalDressing.dress_clearing_perimeter(root, 0.8, 3.8, 6, sid * 23 + 5, false)
		"fallen_patrol":
			AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_military_crate/wooden_military_crate.gltf", root, "PatrolCrate", Vector3(-0.65, 0.0, -0.55), Vector3(0.0, 0.52, 0.0), Vector3.ONE * 0.72)
			AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "ammo_box/ammo_box.gltf", root, "PatrolAmmo", Vector3(0.45, 0.02, -0.35), Vector3(0.0, -0.6, 0.0), Vector3.ONE * 1.15)
			LandmarkCollision.tag_interactable(root, Vector3(0.45, 0.16, -0.35), Vector3(0.55, 0.38, 0.45), "pickup", "Salvage Patrol Ammo & Flares", {"pickup_id": "pat_flare_%d" % sid, "loot_kind": "flare"})
			AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "vintage_flashlight/vintage_flashlight.gltf", root, "PatrolTorch", Vector3(0.18, 0.04, 0.55), Vector3(0.0, 0.9, PI * 0.5), Vector3.ONE)
			var bl_grad := Gradient.new()
			bl_grad.offsets = PackedFloat32Array([0.0, 0.45, 0.82, 1.0])
			bl_grad.colors = PackedColorArray([Color(0.22, 0.015, 0.015, 0.84), Color(0.28, 0.025, 0.02, 0.62), Color(0.20, 0.02, 0.02, 0.18), Color(0.18, 0.02, 0.02, 0.0)])
			var bl_tex := GradientTexture2D.new()
			bl_tex.gradient = bl_grad; bl_tex.fill = GradientTexture2D.FILL_RADIAL
			bl_tex.fill_from = Vector2(0.5, 0.5); bl_tex.fill_to = Vector2(1.0, 0.5); bl_tex.width = 64; bl_tex.height = 64
			var blood_q := MeshInstance3D.new()
			var bqm := QuadMesh.new(); bqm.size = Vector2(1.55, 1.35)
			blood_q.mesh = bqm; blood_q.rotation.x = -PI * 0.5; blood_q.position = Vector3(1.15, 0.035, 1.45)
			var bmat := StandardMaterial3D.new(); bmat.albedo_texture = bl_tex; bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; bmat.roughness = 0.14; bmat.metallic_specular = 0.38
			blood_q.material_override = bmat
			root.add_child(blood_q)
			EnvironmentalDressing.dress_clearing_perimeter(root, 1.6, 4.8, 6, sid * 29 + 7, false)
		"log_pile_marker":
			StructuralDetails.place_hd_log_pile(root, "TrailLogs", Vector3(0.0, 0.0, 0.0), 0.15, assets)
			AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_axe_02/wooden_axe_02.gltf", root, "TrailAxe", Vector3(0.65, 0.34, 0.45), Vector3(0.25, 0.6, 1.08), Vector3.ONE)
			AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "russian_food_cans_01/russian_food_cans_01.gltf", root, "TrailCans", Vector3(-0.78, 0.02, 0.95), Vector3.ZERO, Vector3.ONE)
			LandmarkCollision.tag_interactable(root, Vector3(-0.78, 0.16, 0.95), Vector3(0.55, 0.35, 0.55), "pickup", "Take Worker Rations", {"pickup_id": "log_rat_%d" % sid, "loot_kind": "ration"})
			var blaze_p := LandmarkGeometry.make_box(Vector3(0.12, 1.35, 0.12), assets.mat_creosote)
			blaze_p.position = Vector3(1.15, 0.65, 0.85)
			root.add_child(blaze_p)
			var paint := LandmarkGeometry.make_box(Vector3(0.14, 0.24, 0.04), ForestMaterials.build_emissive_material(Color(0.95, 0.44, 0.08), 0.75))
			paint.position = Vector3(1.15, 1.05, 0.92)
			root.add_child(paint)
			EnvironmentalDressing.dress_clearing_perimeter(root, 1.5, 4.5, 6, sid * 31 + 11, false)
		"road_flare_remnant":
			var fcyl := LandmarkGeometry.make_cyl(0.028, 0.28, ForestMaterials.build_emissive_material(Color(1.0, 0.16, 0.08), 5.4))
			fcyl.position = Vector3(0.0, 0.03, 0.0)
			fcyl.rotation = Vector3(PI * 0.5, 0.45, 0.0)
			root.add_child(fcyl)
			var fl_lt := OmniLight3D.new()
			fl_lt.position = Vector3(0.0, 0.26, 0.0)
			fl_lt.light_color = Color(1.0, 0.18, 0.10)
			fl_lt.light_energy = 1.85
			fl_lt.light_volumetric_fog_energy = 2.4
			fl_lt.omni_range = 14.0
			fl_lt.shadow_enabled = false
			root.add_child(fl_lt)
			flickers.append({"light": fl_lt, "base": 1.65, "speed": 5.2, "phase": float(sid) * 0.7})
			AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "medical_box/medical_box.gltf", root, "RemnantMed", Vector3(0.62, 0.03, 0.35), Vector3(0.0, -0.5, 0.0), Vector3.ONE * 0.95)
			LandmarkCollision.tag_interactable(root, Vector3(0.62, 0.16, 0.35), Vector3(0.55, 0.35, 0.45), "pickup", "Take Dropped Medkit", {"pickup_id": "flare_med_%d" % sid, "loot_kind": "medkit"})
			EnvironmentalDressing.dress_clearing_perimeter(root, 1.0, 3.8, 5, sid * 37 + 13, false)
		"survey_cairn":
			AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "CairnBase", Vector3(0.0, -0.15, 0.0), Vector3(0.0, 0.5, 0.0), Vector3.ONE * 1.1)
			StructuralDetails.place_hd_trail_sign(root, "SurveyMarkerPost", Vector3(0.8, 0.0, 0.2), 0.6, assets)
			AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "seadogs_compass/seadogs_compass.gltf", root, "CairnCompass", Vector3(0.3, 0.12, 0.8), Vector3(0.0, 0.9, 0.0), Vector3.ONE * 1.3)
			LandmarkCollision.tag_interactable(root, Vector3(0.3, 0.22, 0.8), Vector3(0.55, 0.4, 0.55), "pickup", "Pick Up Survey Compass", {"pickup_id": "iso_comp_%d" % sid, "loot_kind": "compass"})
		"collapsed_shed":
			LandmarkCollision.add_box_col(root, Vector3(0.0, 0.45, 0.0), Vector3(2.8, 0.16, 2.4), assets.mat_plank)
			AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_crate_01/wooden_crate_01.gltf", root, "ShedCrate", Vector3(1.2, 0.0, 0.8), Vector3(0.0, 0.4, 0.0), Vector3.ONE)
			AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "metal_toolbox/metal_toolbox.gltf", root, "ShedToolbox", Vector3(-1.0, 0.05, 0.9), Vector3(0.0, -0.6, 0.0), Vector3.ONE)
			LandmarkCollision.tag_interactable(root, Vector3(-1.0, 0.16, 0.9), Vector3(0.55, 0.35, 0.45), "pickup", "Salvage Spark Plug", {"pickup_id": "iso_plug_%d" % sid, "loot_kind": "spark_plug"})
			AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_axe_02/wooden_axe_02.gltf", root, "ShedAxe", Vector3(0.5, 0.08, -1.1), Vector3(0.1, 0.2, 1.35), Vector3.ONE)
		"tree_stand":
			for sx in [-0.85, 0.85]:
				for sz in [-0.85, 0.85]:
					var st := LandmarkGeometry.make_cyl(0.09, 3.2, assets.mat_creosote)
					st.position = Vector3(sx, 1.5, sz)
					root.add_child(st)
					LandmarkCollision.attach_box_col(root, st.position, Vector3(0.20, 3.2, 0.20), Vector3.ZERO)
			LandmarkCollision.add_box_col(root, Vector3(0.0, 3.05, 0.0), Vector3(2.0, 0.16, 2.0), assets.mat_plank)
			AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_ladder/wooden_ladder.gltf", root, "StandLadder", Vector3(0.0, 0.0, 1.25), Vector3(-0.22, 0.0, 0.0), Vector3(0.85, 2.2, 0.85))
			AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "russian_food_cans_01/russian_food_cans_01.gltf", root, "StandCans", Vector3(0.6, 0.04, 1.6), Vector3.ZERO, Vector3.ONE)
			LandmarkCollision.tag_interactable(root, Vector3(0.6, 0.18, 1.6), Vector3(0.55, 0.35, 0.55), "pickup", "Take Cached Rations", {"pickup_id": "iso_rat_%d" % sid, "loot_kind": "ration"})
		"spring_pump":
			LandmarkCollision.add_box_col(root, Vector3(0.0, 0.25, 0.0), Vector3(1.8, 0.7, 1.8), assets.mat_concrete)
			AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "water_manhole_cover/water_manhole_cover.gltf", root, "SpringCap", Vector3(0.0, 0.62, 0.0), Vector3.ZERO, Vector3.ONE * 1.1)
			AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "plastic_bottle_gallon/plastic_bottle_gallon.gltf", root, "SpringJug", Vector3(1.2, 0.02, 0.5), Vector3(0.0, 0.7, 0.0), Vector3.ONE * 1.15)
			AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "Barrel_01/Barrel_01.gltf", root, "SpringDrum", Vector3(-1.3, 0.0, -0.4), Vector3.ZERO, Vector3.ONE)
		"dropped_pack":
			AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_military_crate/wooden_military_crate.gltf", root, "DroppedCrate", Vector3.ZERO, Vector3(0.0, 0.6, 0.0), Vector3.ONE * 0.78)
			AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "medical_box/medical_box.gltf", root, "DroppedMed", Vector3(0.9, 0.04, 0.4), Vector3(0.0, -0.4, 0.0), Vector3.ONE)
			LandmarkCollision.tag_interactable(root, Vector3(0.9, 0.16, 0.4), Vector3(0.55, 0.35, 0.45), "pickup", "Take Abandoned Medkit", {"pickup_id": "iso_med_%d" % sid, "loot_kind": "medkit"})
			AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "clipboard/clipboard.gltf", root, "DroppedLog", Vector3(-0.6, 0.04, 0.7), Vector3(0.0, 1.1, 0.0), Vector3.ONE * 1.25)
		_:
			AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "stone_fire_pit/stone_fire_pit.gltf", root, "BurnedPit", Vector3(0.0, 0.14, 0.0), Vector3.ZERO, Vector3.ONE)
			AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "vintage_radio_transceiver/vintage_radio_transceiver.gltf", root, "BurnedRadio", Vector3(1.1, 0.04, 0.4), Vector3(0.15, 0.8, 0.2), Vector3.ONE)
			LandmarkCollision.tag_interactable(root, Vector3(1.1, 0.20, 0.4), Vector3(0.65, 0.42, 0.55), "radio_box", "Toggle Scorched Field Radio", {"radio_id": "burned_rad_%d" % sid, "radio_label": "Scorched Field Transceiver"})
			AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "ammo_box/ammo_box.gltf", root, "BurnedBattBox", Vector3(-0.9, 0.04, 0.6), Vector3(0.0, 0.3, 0.0), Vector3.ONE * 1.2)
			LandmarkCollision.tag_interactable(root, Vector3(-0.9, 0.16, 0.6), Vector3(0.55, 0.35, 0.45), "pickup", "Salvage Spare Battery", {"pickup_id": "iso_batt_%d" % sid, "loot_kind": "battery"})
			var emb := OmniLight3D.new()
			emb.position = Vector3(0.0, 0.35, 0.0)
			emb.light_color = Color(1.0, 0.42, 0.14)
			emb.light_energy = 1.2
			emb.omni_range = 6.0
			emb.shadow_enabled = false
			root.add_child(emb)
			flickers.append({"light": emb, "base": 1.2, "speed": 3.4, "phase": float(sid)})
