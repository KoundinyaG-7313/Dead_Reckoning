class_name ForestryWorksiteBuilder
extends RefCounted

# Builds clearcut landings, portable sawmills, cable yarders, log piles, and salvage tools.


static func build(root: Node3D, site: Dictionary, assets: CascadeAssetBank, flickers: Array) -> void:
	var sid: int = int(site["id"])
	var sub: String = String(site.get("subtype", "clearcut_landing"))

	StructuralDetails.place_hd_log_pile(root, "WorkLogsA", Vector3(-3.8, 0.0, -2.4), 0.25, assets)
	StructuralDetails.place_hd_log_pile(root, "WorkLogsB", Vector3(-3.4, 0.0, 1.8), -0.35, assets)
	AssetPlacement.place_gltf("res://assets/models/vehicles/cargo_van.glb", root, "WorkTruck", Vector3(3.6, 0.0, -0.8), Vector3(0.0, -0.55, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "portable_generator/portable_generator.gltf", root, "WorkGen", Vector3(-0.6, 0.0, -3.2), Vector3(0.0, 0.6, 0.0), Vector3.ONE * 1.25)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "tool_cart/tool_cart.gltf", root, "WorkCart", Vector3(0.8, 0.0, 1.6), Vector3(0.0, 0.4, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "metal_toolbox/metal_toolbox.gltf", root, "WorkToolbox", Vector3(1.1, 0.04, 2.6), Vector3(0.0, -0.4, 0.0), Vector3.ONE * 1.1)
	LandmarkCollision.tag_interactable(root, Vector3(1.1, 0.16, 2.6), Vector3(0.55, 0.35, 0.45), "pickup", "Search Worksite Toolbox (Spark Plug)", {"pickup_id": "fw_plug_%d" % sid, "loot_kind": "spark_plug"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "metal_jerrycan_green/metal_jerrycan_green.gltf", root, "WorkDiesel", Vector3(-1.4, 0.0, -2.6), Vector3(0.0, 0.5, 0.0), Vector3.ONE)
	LandmarkCollision.tag_interactable(root, Vector3(-1.4, 0.25, -2.6), Vector3(0.5, 0.5, 0.5), "pickup", "Take 5L Diesel Jerrycan", {"pickup_id": "fw_diesel_%d" % sid, "loot_kind": "diesel"})
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(2.4, 0.0, -1.8), "fw_gear_%d" % sid, LandmarkLootTables.pick_gear(LandmarkLootTables.CAMP_GEAR_POOL, sid * 6 + 1), assets, 0.5)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_axe_03/wooden_axe_03.gltf", root, "WorkAxe", Vector3(-2.1, 0.26, 0.4), Vector3(1.42, 0.8, 0.2), Vector3.ONE * 1.15)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "rusted_spade_01/rusted_spade_01.gltf", root, "WorkSpade", Vector3(-2.5, 0.50, 0.9), Vector3(0.22, 0.3, 0.12), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "sledgehammer_01/sledgehammer_01.gltf", root, "WorkSledge", Vector3(-1.8, 0.55, -0.5), Vector3(0.15, -0.4, -0.18), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "hand_truck/hand_truck.gltf", root, "WorkHandTruck", Vector3(1.6, 0.0, 0.8), Vector3(0.0, -0.7, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "old_tyre/old_tyre.gltf", root, "WorkTyre", Vector3(2.8, 0.16, 1.4), Vector3(1.45, 0.4, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "Barrel_01/Barrel_01.gltf", root, "WorkDrum", Vector3(-0.4, 0.0, 3.0), Vector3.ZERO, Vector3.ONE * 1.15)

	if sub == "portable_sawmill" or sub == "cable_yarder":
		AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "old_military_compressor/old_military_compressor.gltf", root, "WorkCompressor", Vector3(0.4, 0.0, -0.6), Vector3(0.0, 0.9, 0.0), Vector3.ONE)
		StructuralDetails.place_floodlight_stand(root, Vector3(2.4, 0.0, 3.8), -0.6)
	else:
		AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_crate_01/wooden_crate_01.gltf", root, "WorkCrate", Vector3(0.4, 0.0, -0.8), Vector3(0.0, 0.3, 0.0), Vector3.ONE * 1.15)
		var work_lt := OmniLight3D.new()
		work_lt.position = Vector3(0.0, 2.6, 0.0)
		work_lt.light_color = Color(1.0, 0.72, 0.36)
		work_lt.light_energy = 2.2
		work_lt.omni_range = 12.0
		work_lt.shadow_enabled = false
		root.add_child(work_lt)
		flickers.append({"light": work_lt, "base": 2.2, "speed": 6.4, "phase": float(sid)})
