class_name IsolatedDiscoveryBuilder
extends RefCounted

# Builds small isolated wilderness discovery sites (cairns, sheds, stands, pumps, dropped packs).


static func build(root: Node3D, site: Dictionary, assets: CascadeAssetBank, flickers: Array) -> void:
	var sid: int = int(site["id"])
	var sub: String = String(site.get("subtype", "survey_cairn"))

	match sub:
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
