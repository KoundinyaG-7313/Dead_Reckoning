class_name RangerOutpostBuilder
extends RefCounted

# Builds ranger forestry stations, helipad clearings, weather posts, generators, and interior props.


static func build(root: Node3D, site: Dictionary, assets: CascadeAssetBank, swaying: Array, flickers: Array) -> void:
	var sid: int = int(site["id"])
	var sub: String = String(site.get("subtype", "forestry_station"))

	var main_cab := Node3D.new()
	main_cab.name = "OutpostMainCabin"
	main_cab.position = Vector3(-3.6, 0.0, -1.2)
	main_cab.rotation.y = 0.25
	root.add_child(main_cab)
	LandmarkCollision.add_box_col(main_cab, Vector3(0.0, -0.85, 0.0), Vector3(5.6, 1.7, 4.6), assets.mat_concrete)
	StructuralDetails.build_simple_shack_shell(main_cab, 5.4, 4.4, 2.9, assets, true)

	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "WoodenTable_01/WoodenTable_01.gltf", main_cab, "OutpostDesk", Vector3(1.1, 0.10, -0.5), Vector3.ZERO, Vector3.ONE * 1.25)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "vintage_radio_transceiver/vintage_radio_transceiver.gltf", main_cab, "OutpostRadio", Vector3(0.75, 0.78, -0.5), Vector3(0.0, -0.3, 0.0), Vector3.ONE * 1.1)
	LandmarkCollision.tag_interactable(main_cab, Vector3(0.75, 0.92, -0.5), Vector3(0.65, 0.42, 0.55), "radio_box", "Toggle Outpost Desk Radio", {"radio_id": "outpost_rad_%d" % sid, "radio_label": "Outpost VHF Desk Radio"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "cassette_player/cassette_player.gltf", main_cab, "OutpostTape", Vector3(1.38, 0.78, -0.45), Vector3(0.0, 0.35, 0.0), Vector3.ONE * 1.3)
	LandmarkCollision.tag_interactable(main_cab, Vector3(1.38, 0.92, -0.45), Vector3(0.52, 0.36, 0.45), "radio_box_take", "Pick Up Portable Radio Box", {"radio_id": "outpost_deck_%d" % sid, "radio_label": "Portable Cassette Radio"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "clipboard/clipboard.gltf", main_cab, "OutpostLogClipboard", Vector3(1.05, 0.78, -0.24), Vector3(0.0, 0.4, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "television_02/television_02.gltf", main_cab, "OutpostCRT", Vector3(0.45, 0.78, -0.64), Vector3(0.0, 0.45, 0.0), Vector3.ONE * 0.88)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "service_pistol/service_pistol.gltf", main_cab, "OutpostSidearm", Vector3(1.22, 0.80, -0.26), Vector3(0.0, 0.65, PI * 0.5), Vector3.ONE * 1.1)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "WoodenChair_01/WoodenChair_01.gltf", main_cab, "OutpostChair", Vector3(1.05, 0.10, 0.18), Vector3(0.0, 0.25, 0.0), Vector3.ONE * 0.36)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "barrel_stove/barrel_stove.gltf", main_cab, "OutpostStove", Vector3(-1.7, 0.10, -1.2), Vector3(0.0, 0.5, 0.0), Vector3.ONE, 0)
	LandmarkCollision.tag_interactable(main_cab, Vector3(-1.7, 0.52, -1.2), Vector3(0.85, 0.90, 0.85), "stove", "Warm / Boil Water at Outpost Stove", {"site_id": sid})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "vintage_day_bed/vintage_day_bed.gltf", main_cab, "OutpostCot", Vector3(-1.4, 0.10, 0.85), Vector3(0.0, PI * 0.5, 0.0), Vector3.ONE, 0)
	LandmarkCollision.tag_interactable(main_cab, Vector3(-1.4, 0.48, 0.85), Vector3(1.1, 0.75, 2.0), "cot", "Rest on Outpost Cot", {"site_id": sid})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "medical_box/medical_box.gltf", main_cab, "OutpostMedkit", Vector3(1.55, 0.78, -0.62), Vector3(0.0, -0.4, 0.0), Vector3.ONE)
	LandmarkCollision.tag_interactable(main_cab, Vector3(1.55, 0.86, -0.62), Vector3(0.55, 0.35, 0.45), "pickup", "Take Outpost Medkit", {"pickup_id": "ro_med_%d" % sid, "loot_kind": "medkit"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "boombox/boombox.gltf", main_cab, "OutpostBoombox", Vector3(1.55, 0.78, -0.24), Vector3(0.0, -0.35, 0.0), Vector3.ONE * 0.82)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "fire_alarm/fire_alarm.gltf", main_cab, "OutpostFireAlarm", Vector3(0.98, 1.55, 2.29), Vector3.ZERO, Vector3.ONE * 1.4)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "painted_wooden_bench/painted_wooden_bench.gltf", main_cab, "OutpostPorchBench", Vector3(1.62, 0.10, 2.55), Vector3.ZERO, Vector3.ONE * 0.78)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "bolt_action_rifle_7_62/bolt_action_rifle_7_62.gltf", main_cab, "OutpostRifle", Vector3(2.02, 0.52, -1.85), Vector3(1.38, 0.2, 0.0), Vector3.ONE * 1.05)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_bookshelf_worn/wooden_bookshelf_worn.gltf", main_cab, "OutpostBookshelf", Vector3(1.68, 0.10, -1.90), Vector3.ZERO, Vector3.ONE * 0.85)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_picnic_table/wooden_picnic_table.gltf", root, "OutpostPicnicTable", Vector3(2.2, 0.0, -5.2), Vector3(0.0, 0.25, 0.0), Vector3.ONE * 0.95)
	StructuralDetails.place_floodlight_stand(root, Vector3(-5.8, 0.0, 4.6), 0.6)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "utility_box_02/utility_box_02.gltf", root, "OutpostUtilityBox", Vector3(-6.5, 0.0, -1.6), Vector3(0.0, 0.8, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "Barrel_01/Barrel_01.gltf", root, "OutpostFuelDrum", Vector3(5.6, 0.0, -3.4), Vector3.ZERO, Vector3.ONE * 1.15)
	EnvironmentalDressing.attach_swaying_lantern(main_cab, Vector3(-1.7, 2.20, 2.45), assets, swaying, flickers, Color(1.0, 0.64, 0.28), 3.6)

	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "portable_generator/portable_generator.gltf", root, "OutpostGen", Vector3(-7.2, 0.0, 0.4), Vector3(0.0, 0.8, 0.0), Vector3.ONE * 1.2, 0)
	LandmarkCollision.tag_interactable(root, Vector3(-7.2, 0.35, 0.4), Vector3(1.0, 0.75, 0.8), "generator", "Service Outpost Generator", {"site_id": sid})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "metal_jerrycan_green/metal_jerrycan_green.gltf", root, "OutpostDiesel", Vector3(-6.4, 0.0, 1.5), Vector3(0.0, -0.3, 0.0), Vector3.ONE)
	LandmarkCollision.tag_interactable(root, Vector3(-6.4, 0.25, 1.5), Vector3(0.5, 0.5, 0.5), "pickup", "Take 5L Diesel Jerrycan", {"pickup_id": "ro_diesel_%d" % sid, "loot_kind": "diesel"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_military_crate/wooden_military_crate.gltf", root, "OutpostCrate", Vector3(1.8, 0.0, 3.2), Vector3(0.0, 0.5, 0.0), Vector3.ONE * 0.9, 0)
	LandmarkCollision.tag_interactable(root, Vector3(1.8, 0.25, 3.2), Vector3(1.1, 0.55, 0.6), "pickup", "Loot Outpost Rations", {"pickup_id": "ro_rat_%d" % sid, "loot_kind": "ration"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "metal_toolbox/metal_toolbox.gltf", root, "OutpostBatteryBox", Vector3(2.9, 0.0, 2.4), Vector3(0.0, -0.4, 0.0), Vector3.ONE)
	LandmarkCollision.tag_interactable(root, Vector3(2.9, 0.18, 2.4), Vector3(0.55, 0.35, 0.45), "pickup", "Take Outpost 6V Battery", {"pickup_id": "ro_batt_%d" % sid, "loot_kind": "battery"})
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(4.2, 0.0, 1.2), "ro_gear_a_%d" % sid, LandmarkLootTables.pick_gear(LandmarkLootTables.ALPINE_GEAR_POOL, sid * 3 + 1), assets, 0.2)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(-4.5, 0.0, -2.4), "ro_gear_b_%d" % sid, LandmarkLootTables.pick_gear(LandmarkLootTables.ALPINE_GEAR_POOL, sid * 7 + 4), assets, -1.1)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(0.5, 0.0, -4.2), "ro_gear_c_%d" % sid, LandmarkLootTables.pick_gear(LandmarkLootTables.CAMP_GEAR_POOL, sid * 11 + 2), assets, 0.8)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(-3.1, 0.0, 3.0), "ro_rep_%d" % sid, "repair_kit", assets, 0.4)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(3.4, 0.0, -2.8), "ro_food_%d" % sid, LandmarkLootTables.pick_gear(LandmarkLootTables.CAMPCRAFT_LOOT_POOL, sid * 11 + 3), assets, -0.7)

	var sanc_lt := OmniLight3D.new()
	sanc_lt.position = Vector3(0.0, 4.4, 1.2)
	sanc_lt.light_color = Color(0.95, 0.90, 0.78)
	sanc_lt.omni_range = 22.0
	sanc_lt.visible = false
	sanc_lt.set_meta("sanctuary_light", true)
	sanc_lt.set_meta("powered_energy", 5.5)
	root.add_child(sanc_lt)

	if sub == "helipad_clearing":
		LandmarkCollision.add_box_col(root, Vector3(4.8, -0.35, -1.0), Vector3(8.5, 0.90, 8.5), assets.mat_concrete)
		AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "lighting_tower.glb", root, "HelipadTower", Vector3(8.2, 0.0, 3.2), Vector3(0.0, -0.9, 0.0), Vector3.ONE)
	elif sub == "weather_post":
		var shed := Node3D.new()
		shed.position = Vector3(4.4, 0.0, -2.0)
		shed.rotation.y = -0.45
		root.add_child(shed)
		StructuralDetails.build_simple_shack_shell(shed, 3.0, 2.6, 2.5, assets, true)
		AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "utility_box_01/utility_box_01.gltf", root, "WeatherBox", Vector3(3.0, 0.0, 1.4), Vector3.ZERO, Vector3.ONE)
	else:
		AssetPlacement.place_gltf("res://assets/models/vehicles/station_wagon.glb", root, "OutpostWagon", Vector3(4.2, 0.0, 1.2), Vector3(0.0, -0.65, 0.0), Vector3.ONE)
		StructuralDetails.place_chainlink_run(root, Vector3(-4.2, 0.0, -6.2), 4, 0.0)
	EnvironmentalDressing.dress_clearing_perimeter(root, 6.5, 16.0, 34, sid * 19 + 5, true)
