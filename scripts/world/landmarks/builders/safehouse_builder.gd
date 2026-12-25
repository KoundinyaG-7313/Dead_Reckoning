class_name SafehouseBuilder
extends RefCounted

# Builds ground safe-house cabins and elevated fire-lookout towers with woodstove, cot, and supplies.


static func build(root: Node3D, site_id: int, assets: CascadeAssetBank, elevated_lookout: bool, swaying: Array, flickers: Array) -> void:
	var deck_h: float = 4.2 if elevated_lookout else 0.0
	var deck := Node3D.new()
	deck.name = "DeckFloor"
	deck.position = Vector3(0.0, deck_h, 0.0)
	root.add_child(deck)

	if elevated_lookout:
		for sx in [-2.2, 2.2]:
			for sz in [-1.8, 1.8]:
				var stilt := LandmarkGeometry.make_cyl(0.16, deck_h + 1.4, assets.mat_creosote)
				stilt.position = Vector3(sx, -deck_h * 0.5 - 0.5, sz)
				deck.add_child(stilt)
				LandmarkCollision.attach_box_col(deck, stilt.position, Vector3(0.34, deck_h + 1.4, 0.34), Vector3.ZERO)
		var ramp_pos := Vector3(-1.2, -deck_h * 0.5, 4.4)
		var r_pitch: float = atan2(deck_h, 5.2)
		var ramp_mesh := LandmarkGeometry.make_box(Vector3(1.4, 0.18, 6.6), assets.mat_plank)
		ramp_mesh.position = ramp_pos
		ramp_mesh.rotation.x = r_pitch
		deck.add_child(ramp_mesh)
		LandmarkCollision.attach_box_col(deck, ramp_pos, Vector3(1.4, 0.20, 6.6), Vector3(r_pitch, 0.0, 0.0))
	else:
		LandmarkCollision.add_box_col(deck, Vector3(0.0, -0.85, 0.0), Vector3(5.0, 1.7, 4.2), assets.mat_concrete)

	StructuralDetails.build_simple_shack_shell(deck, 4.8, 4.0, 2.85, assets, true)
	var pipe := LandmarkGeometry.make_cyl(0.11, 2.95, assets.mat_rusted_iron)
	pipe.position = Vector3(-1.55, 2.25, -1.15)
	deck.add_child(pipe)

	var flue_collar := LandmarkGeometry.make_cyl(0.165, 0.06, assets.mat_rusted_iron)
	flue_collar.position = Vector3(-1.55, 0.96, -1.15)
	deck.add_child(flue_collar)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "barrel_stove/barrel_stove.gltf", deck, "CabinStove", Vector3(-1.55, 0.115, -1.15), Vector3(0.0, 0.45, 0.0), Vector3.ONE, 0)
	LandmarkCollision.tag_interactable(deck, Vector3(-1.55, 0.52, -1.15), Vector3(0.85, 0.90, 0.85), "stove", "Warm / Boil Water at Woodstove", {"site_id": site_id})
	var stove_rig := Node3D.new()
	stove_rig.position = Vector3(-1.55, 0.44, -1.15)
	stove_rig.rotation.y = 0.45
	deck.add_child(stove_rig)
	var stove_frame := LandmarkGeometry.make_box(Vector3(0.28, 0.18, 0.05), assets.mat_rusted_iron)
	stove_frame.position = Vector3(0.0, 0.0, 0.285)
	stove_rig.add_child(stove_frame)
	var ember_mat := StandardMaterial3D.new()
	ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember_mat.albedo_color = Color(0.92, 0.28, 0.05)
	var stove_glow := LandmarkGeometry.make_box(Vector3(0.20, 0.10, 0.025), ember_mat)
	stove_glow.position = Vector3(0.0, 0.0, 0.305)
	stove_rig.add_child(stove_glow)
	# Cast-iron slatted grate bars across the recessed firebox opening + hinge & handle
	for gx in [-0.06, 0.0, 0.06]:
		var bar := LandmarkGeometry.make_box(Vector3(0.014, 0.11, 0.018), assets.mat_creosote)
		bar.position = Vector3(gx, 0.0, 0.316)
		stove_rig.add_child(bar)
	var door_handle := LandmarkGeometry.make_box(Vector3(0.018, 0.06, 0.03), assets.mat_creosote)
	door_handle.position = Vector3(0.115, 0.0, 0.322)
	stove_rig.add_child(door_handle)
	var stove_lt := OmniLight3D.new()
	stove_lt.position = Vector3(-1.42, 0.56, -0.66)
	stove_lt.light_color = Color(1.0, 0.42, 0.12)
	stove_lt.light_energy = 1.65
	stove_lt.omni_range = 4.2
	deck.add_child(stove_lt)

	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "vintage_day_bed/vintage_day_bed.gltf", deck, "CabinCot", Vector3(-1.25, 0.115, 0.78), Vector3(0.0, PI * 0.5, 0.0), Vector3.ONE, 0)
	LandmarkCollision.tag_interactable(deck, Vector3(-1.25, 0.48, 0.78), Vector3(1.1, 0.75, 2.0), "cot", "Sleep & Recover on Cabin Cot", {"site_id": site_id})

	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "WoodenTable_01/WoodenTable_01.gltf", deck, "CabinTable", Vector3(1.0, 0.115, -0.4), Vector3.ZERO, Vector3.ONE * 1.20)
	var cab_top: float = 0.774
	# Clean 3-cluster tabletop layout (zero overlapping footprints across the 2.16m x 0.79m table!)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "vintage_oil_lamp/vintage_oil_lamp.gltf", deck, "CabinOilLamp", Vector3(0.92, cab_top, -0.46), Vector3.ZERO, Vector3.ONE * 0.56)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "cassette_player/cassette_player.gltf", deck, "CabinTape", Vector3(0.32, cab_top, -0.40), Vector3(0.0, 0.25, 0.0), Vector3.ONE * 1.20)
	LandmarkCollision.tag_interactable(deck, Vector3(0.32, cab_top + 0.12, -0.40), Vector3(0.45, 0.34, 0.40), "radio_box", "Toggle Cabin Cassette Radio", {"radio_id": "cabin_rad_%d" % site_id, "radio_label": "Cabin Cassette Box"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "medical_box/medical_box.gltf", deck, "CabinFirstAid", Vector3(1.60, cab_top, -0.44), Vector3(0.0, -0.15, 0.0), Vector3.ONE * 0.72)
	LandmarkCollision.tag_interactable(deck, Vector3(1.60, cab_top + 0.08, -0.44), Vector3(0.42, 0.26, 0.32), "pickup", "Take Cabin Medkit", {"pickup_id": "sh_med_%d" % site_id, "loot_kind": "medkit"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "russian_food_cans_01/russian_food_cans_01.gltf", deck, "CabinCans", Vector3(0.84, cab_top, -0.16), Vector3(0.0, -0.4, 0.0), Vector3.ONE * 0.96)
	LandmarkCollision.tag_interactable(deck, Vector3(0.84, cab_top + 0.08, -0.16), Vector3(0.38, 0.26, 0.32), "pickup", "Take Cabin Rations", {"pickup_id": "sh_rat_%d" % site_id, "loot_kind": "ration"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "plastic_bottle_gallon/plastic_bottle_gallon.gltf", deck, "CabinWater", Vector3(1.56, 0.10, 0.35), Vector3(0.0, 0.6, 0.0), Vector3.ONE * 1.15)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "metal_jerrycan_green/metal_jerrycan_green.gltf", root, "CabinJerrycan", Vector3(-2.6, 0.0, 0.25), Vector3(0.0, -0.35, 0.0), Vector3.ONE)
	LandmarkCollision.tag_interactable(root, Vector3(-2.6, 0.25, 0.25), Vector3(0.5, 0.5, 0.5), "pickup", "Take 5L Diesel Jerrycan", {"pickup_id": "sh_diesel_%d" % site_id, "loot_kind": "diesel"})
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(2.8, 0.0, 1.6), "sh_gear_a_%d" % site_id, LandmarkLootTables.pick_gear(LandmarkLootTables.ALPINE_GEAR_POOL if elevated_lookout else LandmarkLootTables.CAMP_GEAR_POOL, site_id * 5 + 2), assets, 0.3)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(-2.8, 0.0, -1.9), "sh_gear_b_%d" % site_id, LandmarkLootTables.pick_gear(LandmarkLootTables.ALPINE_GEAR_POOL, site_id * 9 + 7), assets, -0.6)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(2.1, 0.0, -2.2), "sh_rep_%d" % site_id, "repair_kit", assets, 0.9)
	ClothingCacheBuilder.spawn_clothing_cache(deck, Vector3(-1.85, 0.10, 2.55), "sh_food_%d" % site_id, LandmarkLootTables.pick_gear(LandmarkLootTables.CAMPCRAFT_LOOT_POOL, site_id * 7 + 1), assets, 0.6)
	ClothingCacheBuilder.spawn_clothing_cache(deck, Vector3(1.85, 0.10, 2.55), "sh_med_pack_%d" % site_id, LandmarkLootTables.pick_gear(LandmarkLootTables.MEDICAL_LOOT_POOL, site_id * 9 + 2), assets, -0.3)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "WoodenChair_01/WoodenChair_01.gltf", deck, "CabinChair", Vector3(0.45, 0.115, 0.56), Vector3(0.0, 2.75, 0.0), Vector3.ONE * 0.36)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "caged_hanging_light/caged_hanging_light.gltf", deck, "CabinCeilingLamp", Vector3(0.0, 2.87, 0.0), Vector3.ZERO, Vector3.ONE * 0.72)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "portable_generator/portable_generator.gltf", root, "CabinGen", Vector3(-3.3, 0.0, 0.8), Vector3(0.0, 0.9, 0.0), Vector3.ONE * 1.15, 0)
	LandmarkCollision.tag_interactable(root, Vector3(-3.3, 0.35, 0.8), Vector3(1.0, 0.75, 0.8), "generator", "Repair & Fuel Sanctuary Generator", {"site_id": site_id})
	var sh_sanc := OmniLight3D.new()
	sh_sanc.position = Vector3(0.0, deck_h + 2.7, 2.75)
	sh_sanc.light_color = Color(1.0, 0.82, 0.56)
	sh_sanc.omni_range = 14.0
	sh_sanc.visible = false
	sh_sanc.set_meta("sanctuary_light", true)
	sh_sanc.set_meta("powered_energy", 3.2)
	root.add_child(sh_sanc)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_bookshelf_worn/wooden_bookshelf_worn.gltf", deck, "CabinBookshelf", Vector3(1.58, 0.10, -1.76), Vector3.ZERO, Vector3.ONE * 0.85)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "binoculars/binoculars.gltf", deck, "CabinBinoculars", Vector3(0.38, cab_top, -0.14), Vector3(0.0, 0.65, 0.0), Vector3.ONE * 1.05)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "vintage_flashlight/vintage_flashlight.gltf", deck, "CabinSpareTorch", Vector3(1.44, cab_top, -0.14), Vector3(0.0, -0.45, 0.0), Vector3.ONE * 0.92)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_lantern_01/wooden_lantern_01.gltf", deck, "CabinPorchLantern", Vector3(1.85, 0.92, 2.95), Vector3.ZERO, Vector3.ONE)
	var porch_lt := OmniLight3D.new()
	porch_lt.position = Vector3(1.85, 1.15, 2.95)
	porch_lt.light_color = Color(1.0, 0.62, 0.24)
	porch_lt.light_energy = 1.15
	porch_lt.omni_range = 5.0
	porch_lt.shadow_enabled = false
	deck.add_child(porch_lt)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "painted_wooden_bench/painted_wooden_bench.gltf", deck, "CabinPorchBench", Vector3(-1.35, 0.10, 2.18), Vector3.ZERO, Vector3.ONE * 0.78)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "long_life_food/long_life_food.gltf", deck, "CabinDryRation", Vector3(1.18, cab_top, -0.52), Vector3(0.0, 0.22, 0.0), Vector3.ONE * 1.05)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "modified_thermos/modified_thermos.gltf", deck, "CabinThermos", Vector3(0.62, cab_top, -0.56), Vector3(0.0, -0.35, 0.0), Vector3.ONE * 1.08)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "fire_alarm/fire_alarm.gltf", deck, "CabinFireAlarm", Vector3(0.26, 1.55, 2.09), Vector3.ZERO, Vector3.ONE * 1.4)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "sledgehammer_01/sledgehammer_01.gltf", root, "CabinSledge", Vector3(2.58, 0.72, 0.95), Vector3(0.04, 0.0, 0.20), Vector3.ONE)
	StructuralDetails.place_hd_log_pile(root, "FirewoodStack", Vector3(3.1, 0.05, 0.2), 0.35, assets)
	EnvironmentalDressing.attach_swaying_lantern(deck, Vector3(-1.55, 2.20, 2.25), assets, swaying, flickers, Color(1.0, 0.64, 0.28), 3.4)
	EnvironmentalDressing.dress_clearing_perimeter(root, 5.0, 10.8, 30, site_id * 23 + 1, true)
