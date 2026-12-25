class_name IndustrialHubBuilder
extends RefCounted

# Builds industrial warehouse hubs, optional rail spur rolling stock, workshop props, and loot.


static func build(root: Node3D, site: Dictionary, assets: CascadeAssetBank, flickers: Array) -> void:
	LandmarkCollision.add_box_col(root, Vector3(0.0, -0.75, 0.0), Vector3(17.2, 1.80, 15.6), assets.mat_concrete)
	LandmarkCollision.add_box_col(root, Vector3(-5.8, 2.6, 0.0), Vector3(0.24, 5.2, 11.5), assets.mat_corrugated)
	LandmarkCollision.add_box_col(root, Vector3(5.8, 2.6, 0.0), Vector3(0.24, 5.2, 11.5), assets.mat_corrugated)
	LandmarkCollision.add_box_col(root, Vector3(0.0, 2.6, -5.75), Vector3(11.6, 5.2, 0.24), assets.mat_corrugated)
	for px_c in [-5.8, 5.8]:
		for pz_c in [-5.6, 0.0, 5.6]:
			var col_beam := LandmarkGeometry.make_box(Vector3(0.32, 5.4, 0.32), assets.mat_rusted_iron)
			col_beam.position = Vector3(px_c, 2.7, pz_c)
			root.add_child(col_beam)
			LandmarkCollision.attach_box_col(root, col_beam.position, Vector3(0.34, 5.4, 0.34), Vector3.ZERO)
	for rz_t in [-3.8, 0.0, 3.8]:
		var truss := LandmarkGeometry.make_box(Vector3(12.2, 0.24, 0.24), assets.mat_rusted_iron)
		truss.position = Vector3(0.0, 5.1, rz_t)
		root.add_child(truss)
	LandmarkCollision.add_box_col(root, Vector3(0.0, 5.3, 0.0), Vector3(12.6, 0.20, 12.6), assets.mat_corrugated)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "rollershutter_door/rollershutter_door.gltf", root, "HubBayShutter", Vector3(-1.45, 0.15, -5.58), Vector3.ZERO, Vector3.ONE * 1.45)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "rollershutter_window_01/rollershutter_window_01.gltf", root, "HubBayWindow", Vector3(-5.60, 1.8, 1.25), Vector3(0.0, PI * 0.5, 0.0), Vector3(0.85, 1.0, 1.0))
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "security_light/security_light.gltf", root, "HubSecLight", Vector3(0.0, 4.9, 5.7), Vector3.ZERO, Vector3.ONE * 1.3)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_ladder/wooden_ladder.gltf", root, "HubLadder", Vector3(5.45, 0.15, 2.6), Vector3(0.0, -PI * 0.5, 0.14), Vector3(0.95, 2.65, 0.95))
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_crate_01/wooden_crate_01.gltf", root, "HubWoodCrate", Vector3(3.4, 0.15, 1.2), Vector3(0.0, 0.35, 0.0), Vector3.ONE * 1.15)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "plastic_crate_02/plastic_crate_02.gltf", root, "HubPlasticCrate", Vector3(3.6, 0.15, 1.9), Vector3(0.0, -0.5, 0.0), Vector3.ONE * 1.2)

	for lx in [-3.4, 3.4]:
		StructuralDetails.place_hd_log_pile(root, "HubLogPile_%d" % int(lx), Vector3(lx, 0.15, -3.0), 0.15, assets)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "Barrel_01/Barrel_01.gltf", root, "HubFuel_A", Vector3(-4.4, 0.15, 3.6), Vector3.ZERO, Vector3.ONE * 1.2)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "barrel_03/barrel_03.gltf", root, "HubFuel_B", Vector3(-3.6, 0.15, 4.1), Vector3(0.0, 1.2, 0.0), Vector3.ONE * 1.15)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "WoodenTable_01/WoodenTable_01.gltf", root, "WorkBench", Vector3(4.1, 0.15, 3.2), Vector3(0.0, -0.4, 0.0), Vector3.ONE * 1.35)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "bench_vice_01/bench_vice_01.gltf", root, "HubBenchVice", Vector3(3.75, 0.99, 3.15), Vector3(0.0, -0.4, 0.0), Vector3.ONE * 1.1)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "metal_tool_chest/metal_tool_chest.gltf", root, "HubToolChest", Vector3(4.35, 1.08, 3.35), Vector3(0.0, -0.35, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "metal_toolbox/metal_toolbox.gltf", root, "HubToolbox", Vector3(4.2, 0.89, 2.85), Vector3(0.0, 0.2, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "portable_generator/portable_generator.gltf", root, "HubGen", Vector3(-4.2, 0.15, 1.4), Vector3(0.0, 1.1, 0.0), Vector3.ONE * 1.35)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "old_military_compressor/old_military_compressor.gltf", root, "HubCompressor", Vector3(-2.4, 0.15, -4.4), Vector3(0.0, 0.4, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "portable_welding_cart/portable_welding_cart.gltf", root, "HubWeldingCart", Vector3(-4.2, 0.15, -1.2), Vector3(0.0, 0.7, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "old_drill_press/old_drill_press.gltf", root, "HubDrillPress", Vector3(4.9, 0.15, 1.8), Vector3(0.0, -PI * 0.5, 0.0), Vector3.ONE * 1.15)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "propane_tank/propane_tank.gltf", root, "HubPropane", Vector3(-4.8, 0.15, -4.5), Vector3.ZERO, Vector3.ONE * 1.15)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "hand_truck/hand_truck.gltf", root, "HubHandTruck", Vector3(2.4, 0.15, 3.8), Vector3(0.0, 0.5, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "old_tyre/old_tyre.gltf", root, "HubSpareTyre", Vector3(5.3, 0.30, 4.4), Vector3(0.2, 0.8, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "overhead_crane/overhead_crane.gltf", root, "HubGantryCrane", Vector3(0.0, 4.45, -0.6), Vector3.ZERO, Vector3.ONE * 0.78)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "modular_industrial_pipes_01/modular_industrial_pipes_01.gltf", root, "HubWallPipes", Vector3(-5.55, 2.2, -3.2), Vector3(0.0, PI * 0.5, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "modular_airduct_circular_01/modular_airduct_circular_01.gltf", root, "HubAirDuct", Vector3(5.35, 3.6, -4.2), Vector3.ZERO, Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "steel_frame_shelves_01/steel_frame_shelves_01.gltf", root, "HubHeavyRack", Vector3(1.8, 0.15, -4.6), Vector3.ZERO, Vector3.ONE * 0.18)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "tool_cart/tool_cart.gltf", root, "HubToolCart", Vector3(2.8, 0.15, 2.2), Vector3(0.0, -0.6, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "worn_metal_rack/worn_metal_rack.gltf", root, "HubShelf", Vector3(5.2, 0.15, -1.8), Vector3(0.0, -PI * 0.5, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_military_crate/wooden_military_crate.gltf", root, "HubCrate", Vector3(4.4, 0.15, 0.4), Vector3(0.0, 1.5, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "utility_box_01/utility_box_01.gltf", root, "HubSwitchgear", Vector3(-5.55, 0.15, -0.8), Vector3(0.0, PI * 0.5, 0.0), Vector3.ONE * 1.1)
	AssetPlacement.place_gltf("res://assets/models/vehicles/station_wagon.glb", root, "HubParkedWagon", Vector3(-0.2, 0.15, 4.6), Vector3(0.0, 0.48, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "covered_car/covered_car.gltf", root, "HubCoveredCar", Vector3(7.4, 0.0, 1.6), Vector3(0.0, -0.45, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "Barrel_01/Barrel_01.gltf", root, "HubBarrels", Vector3(-6.2, 0.15, -3.5), Vector3(0.0, 0.35, 0.0), Vector3.ONE * 1.15)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "industrial_pipe_lamp/industrial_pipe_lamp.gltf", root, "HubPipeLamp", Vector3(-5.55, 2.6, 0.2), Vector3(0.0, PI * 0.5, 0.0), Vector3.ONE * 1.35)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "lighting_tower.glb", root, "HubLightTower", Vector3(7.2, 0.0, 5.4), Vector3(0.0, -0.65, 0.0), Vector3.ONE)
	var hub_tl := OmniLight3D.new()
	hub_tl.position = Vector3(7.2, 9.2, 5.4)
	hub_tl.light_color = Color(0.95, 0.96, 1.0)
	hub_tl.light_energy = 5.6
	hub_tl.light_volumetric_fog_energy = 3.2
	hub_tl.omni_range = 32.0
	hub_tl.shadow_enabled = false
	root.add_child(hub_tl)

	if str(site["name"]).contains("Rail"):
		StructuralDetails.place_hd_rail_track(root, "YardRailSpur", Vector3(-10.2, 0.0, -3.5), 25.0, 0.0, assets)
		StructuralDetails.place_hd_logging_flatcar(root, "YardLoggingFlatcar", Vector3(-10.2, 0.24, -6.8), Vector3.ZERO, assets)
		StructuralDetails.place_hd_freight_boxcar(root, "YardBoxcar", Vector3(-10.2, 0.24, 1.4), Vector3(0.0, 0.04, 0.0), assets)

	var cage := OmniLight3D.new()
	cage.position = Vector3(0.0, 4.7, 0.0)
	cage.light_color = Color(0.88, 0.94, 0.98)
	cage.light_energy = 3.2
	cage.omni_range = 18.0
	cage.shadow_enabled = false
	root.add_child(cage)
	flickers.append({"light": cage, "base": 3.2, "speed": 9.2, "phase": 2.4})
	var h_sid: int = int(site["id"])
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "metal_jerrycan_green/metal_jerrycan_green.gltf", root, "HubDiesel", Vector3(3.4, 0.0, 2.8), Vector3(0.0, 0.4, 0.0), Vector3.ONE)
	LandmarkCollision.tag_interactable(root, Vector3(3.4, 0.25, 2.8), Vector3(0.55, 0.55, 0.55), "pickup", "Take 5L Diesel Jerrycan", {"pickup_id": "hub_diesel_%d" % h_sid, "loot_kind": "diesel"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "metal_toolbox/metal_toolbox.gltf", root, "HubPlugBox", Vector3(-3.2, 0.0, 2.4), Vector3(0.0, -0.5, 0.0), Vector3.ONE * 1.1)
	LandmarkCollision.tag_interactable(root, Vector3(-3.2, 0.18, 2.4), Vector3(0.6, 0.4, 0.45), "pickup", "Search Hub Toolbox (Spark Plug)", {"pickup_id": "hub_plug_%d" % h_sid, "loot_kind": "spark_plug"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_military_crate/wooden_military_crate.gltf", root, "HubSupplyCrate", Vector3(2.8, 0.0, -3.1), Vector3(0.0, 0.3, 0.0), Vector3.ONE * 0.9, 0)
	LandmarkCollision.tag_interactable(root, Vector3(2.8, 0.25, -3.1), Vector3(1.1, 0.55, 0.6), "pickup", "Salvage 6V Batteries", {"pickup_id": "hub_batt_%d" % h_sid, "loot_kind": "battery"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "russian_food_cans_01/russian_food_cans_01.gltf", root, "HubRations", Vector3(-2.6, 0.0, -2.5), Vector3(0.0, 0.2, 0.0), Vector3.ONE * 1.15)
	LandmarkCollision.tag_interactable(root, Vector3(-2.6, 0.16, -2.5), Vector3(0.55, 0.35, 0.55), "pickup", "Loot Hub Rations", {"pickup_id": "hub_rat_%d" % h_sid, "loot_kind": "ration"})
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(4.2, 0.0, -1.6), "hub_gear_a_%d" % h_sid, LandmarkLootTables.pick_gear(LandmarkLootTables.CAMP_GEAR_POOL, h_sid * 5 + 3), assets, 0.7)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(-4.1, 0.0, 1.1), "hub_gear_b_%d" % h_sid, LandmarkLootTables.pick_gear(LandmarkLootTables.CAMP_GEAR_POOL, h_sid * 13 + 6), assets, -0.5)
	EnvironmentalDressing.dress_structure_skirt(root, Vector2(8.6, 7.8), h_sid * 43 + 9, 3)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(1.2, 0.0, 3.8), "hub_rep_%d" % h_sid, "repair_kit", assets, 0.1)
