class_name QuarantineGateBuilder
extends RefCounted

# Builds outer quarantine highway checkpoints, guard booths, and the northern mountain-pass exit trigger.


static func build(root: Node3D, site_id: int, assets: CascadeAssetBank, flickers: Array, is_mountain_exit: bool = false) -> void:
	var gate_holder := Node3D.new()
	gate_holder.name = "CheckpointGantry"
	gate_holder.position = Vector3(-1.83, 0.02, -0.51)
	root.add_child(gate_holder)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "checkpoint_barrier.glb", gate_holder, "CheckpointBarrierModel", Vector3.ZERO, Vector3.ZERO, Vector3.ONE)
	LandmarkCollision.attach_box_col(root, Vector3(-4.4, 1.6, 0.0), Vector3(1.1, 3.2, 1.1), Vector3.ZERO)
	LandmarkCollision.attach_box_col(root, Vector3(4.4, 1.6, 0.0), Vector3(1.1, 3.2, 1.1), Vector3.ZERO)

	var booth := Node3D.new()
	booth.name = "GateGuardBooth"
	booth.position = Vector3(6.8, 0.0, -0.5)
	booth.rotation = Vector3(0.0, -0.32, 0.0)
	root.add_child(booth)
	LandmarkCollision.add_box_col(booth, Vector3(0.0, -0.82, 0.0), Vector3(3.4, 1.75, 3.4), assets.mat_concrete)
	StructuralDetails.build_simple_shack_shell(booth, 2.8, 2.5, 2.65, assets, true)
	var booth_int := OmniLight3D.new()
	booth_int.position = Vector3(0.0, 1.9, 0.1)
	booth_int.light_color = Color(1.0, 0.68, 0.32)
	booth_int.light_energy = 1.65
	booth_int.omni_range = 6.0
	booth_int.shadow_enabled = false
	booth.add_child(booth_int)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "power_box_01/power_box_01.gltf", booth, "GatePowerBox", Vector3(-1.53, 1.35, 0.0), Vector3(0.0, -PI * 0.5, 0.0), Vector3.ONE * 1.15)

	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "concrete_road_barrier_02/concrete_road_barrier_02.gltf", root, "GateJersey_L", Vector3(-3.0, 0.0, 3.1), Vector3(0.0, 0.18, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "concrete_road_barrier_02/concrete_road_barrier_02.gltf", root, "GateJersey_R", Vector3(2.8, 0.0, 3.3), Vector3(0.0, -0.22, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "concrete_road_barrier_02/concrete_road_barrier_02.gltf", root, "GateJersey_OuterL", Vector3(-5.8, 0.0, 2.2), Vector3(0.0, 0.08, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "utility_box_01/utility_box_01.gltf", root, "GateUtility", Vector3(-5.2, 0.0, 0.4), Vector3.ZERO, Vector3.ONE)
	AssetPlacement.place_gltf("res://assets/models/vehicles/station_wagon.glb", root, "GateAbandonedWagon", Vector3(-2.1, 0.0, 6.2), Vector3(0.0, -PI * 0.5 + 0.18, 0.0), Vector3.ONE)
	var wag_spot := SpotLight3D.new()
	wag_spot.position = Vector3(-2.1, 0.72, 4.1)
	wag_spot.rotation_degrees = Vector3(-4.0, 12.0, 0.0)
	wag_spot.light_color = Color(1.0, 0.88, 0.68)
	wag_spot.light_energy = 4.2
	wag_spot.light_volumetric_fog_energy = 3.8
	wag_spot.spot_range = 24.0
	wag_spot.spot_angle = 32.0
	wag_spot.shadow_enabled = false
	root.add_child(wag_spot)

	AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "GateRockL1", Vector3(-9.5, -0.38, -3.5), Vector3(0.05, 0.65, 0.0), Vector3.ONE * 2.5)
	AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "GateRockL2", Vector3(-10.8, -0.45, -1.6), Vector3(-0.06, 2.1, 0.04), Vector3.ONE * 1.9)
	if is_mountain_exit:
		AssetPlacement.place_gltf(AssetPlacement.KENNEY_BASE + "sign.glb", root, "OuterPassTrailSign", Vector3(3.4, 0.0, -4.6), Vector3(0.0, PI, 0.0), Vector3.ONE * 1.45, 0)
		var pass_lt := OmniLight3D.new()
		pass_lt.position = Vector3(3.4, 1.85, -4.6)
		pass_lt.light_color = Color(0.56, 0.92, 0.72)
		pass_lt.light_energy = 1.9
		pass_lt.omni_range = 14.0
		pass_lt.shadow_enabled = false
		root.add_child(pass_lt)
		LandmarkCollision.tag_interactable(root, Vector3(3.4, 1.15, -4.6), Vector3(1.1, 2.1, 1.1), "mountain_exit_gate", "Follow Outer Mountain Pass Out of Basin", {"site_id": site_id})
	AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "GateRockR1", Vector3(10.6, -0.38, -3.2), Vector3(0.04, -1.85, -0.05), Vector3.ONE * 2.4)
	AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "GateRockR2", Vector3(11.4, -0.45, -1.2), Vector3(0.08, 0.9, 0.06), Vector3.ONE * 1.85)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "security_light/security_light.gltf", booth, "BoothSecLight", Vector3(-1.45, 2.45, 0.4), Vector3(0.0, -PI * 0.5, 0.0), Vector3.ONE * 1.2)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "plastic_crate_02/plastic_crate_02.gltf", root, "GateCrates", Vector3(4.5, 0.0, 4.2), Vector3(0.0, 0.4, 0.0), Vector3.ONE * 1.2)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "lighting_tower.glb", root, "GateLightTower", Vector3(-6.4, 0.0, -3.2), Vector3(0.0, 0.75, 0.0), Vector3.ONE)
	var gate_tl := OmniLight3D.new()
	gate_tl.position = Vector3(-6.4, 9.2, -3.2)
	gate_tl.light_color = Color(0.95, 0.96, 1.0)
	gate_tl.light_energy = 5.8
	gate_tl.light_volumetric_fog_energy = 3.4
	gate_tl.omni_range = 34.0
	gate_tl.shadow_enabled = false
	root.add_child(gate_tl)
	StructuralDetails.place_chainlink_run(root, Vector3(-11.2, 0.0, 0.4), 3, 0.0)
	StructuralDetails.place_chainlink_run(root, Vector3(8.2, 0.0, 0.4), 3, 0.0)
	StructuralDetails.place_hd_trail_sign(root, "QuarantineStopSign", Vector3(4.5, 0.0, 2.4), -0.35, assets)
	StructuralDetails.place_decal_placard(root, "BlackwoodQuarantinePlacard", "res://assets/textures/decals/blackwood_quarantine_placard.png", Vector3(2.8, 1.82, 0.55), 0.0, Vector2(1.25, 0.78), assets, true)
	StructuralDetails.place_decal_placard(booth, "BoothBioPlacard", "res://assets/textures/decals/blackwood_quarantine_placard.png", Vector3(-1.46, 1.72, -0.78), -PI * 0.5, Vector2(0.84, 0.52), assets, false)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "old_tyre/old_tyre.gltf", root, "GateOldTyre", Vector3(-4.4, 0.16, 4.2), Vector3(1.42, 0.5, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "Barrel_01/Barrel_01.gltf", root, "GateDrum", Vector3(4.6, 0.0, 1.2), Vector3.ZERO, Vector3.ONE * 1.15)

	var amber := OmniLight3D.new()
	amber.position = Vector3(0.0, 3.6, 0.4)
	amber.light_color = Color(1.0, 0.52, 0.14)
	amber.light_energy = 3.2
	amber.omni_range = 16.0
	amber.shadow_enabled = false
	root.add_child(amber)
	flickers.append({"light": amber, "base": 3.2, "speed": 2.4, "phase": 0.9})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_military_crate/wooden_military_crate.gltf", root, "GateFlareCrate", Vector3(4.8, 0.0, -0.6), Vector3(0.0, 0.35, 0.0), Vector3.ONE * 0.85, 0)
	LandmarkCollision.tag_interactable(root, Vector3(4.8, 0.25, -0.6), Vector3(1.0, 0.55, 0.6), "pickup", "Take Checkpoint Road Flares", {"pickup_id": "qg_flare_%d" % site_id, "loot_kind": "flare"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "medical_box/medical_box.gltf", root, "GateMedkit", Vector3(-5.2, 0.0, 1.4), Vector3(0.0, -0.4, 0.0), Vector3.ONE * 1.05)
	LandmarkCollision.tag_interactable(root, Vector3(-5.2, 0.18, 1.4), Vector3(0.55, 0.35, 0.45), "pickup", "Take Checkpoint Medkit", {"pickup_id": "qg_med_%d" % site_id, "loot_kind": "medkit"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "metal_toolbox/metal_toolbox.gltf", root, "GateBattBox", Vector3(-4.6, 0.0, -1.6), Vector3(0.0, 0.2, 0.0), Vector3.ONE)
	LandmarkCollision.tag_interactable(root, Vector3(-4.6, 0.18, -1.6), Vector3(0.55, 0.35, 0.45), "pickup", "Salvage 6V Battery", {"pickup_id": "qg_batt_%d" % site_id, "loot_kind": "battery"})
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(5.6, 0.0, 1.8), "qg_gear_a_%d" % site_id, LandmarkLootTables.pick_gear(LandmarkLootTables.ALPINE_GEAR_POOL, site_id * 7 + 2), assets, 0.4)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(-5.8, 0.0, -2.5), "qg_gear_b_%d" % site_id, LandmarkLootTables.pick_gear(LandmarkLootTables.CAMP_GEAR_POOL, site_id * 9 + 4), assets, -0.9)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(4.2, 0.0, 2.6), "qg_med_pack_%d" % site_id, LandmarkLootTables.pick_gear(LandmarkLootTables.MEDICAL_LOOT_POOL, site_id * 5 + 1), assets, 0.4)
	EnvironmentalDressing.dress_structure_skirt(root, Vector2(9.2, 4.8), site_id * 51 + 17, 2)
