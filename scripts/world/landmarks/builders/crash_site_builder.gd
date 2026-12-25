class_name CrashSiteBuilder
extends RefCounted

# Builds the Kilometer 0 Highway military convoy crash site with armored truck, fallen squadmates, flares, and salvage.


static func build(root: Node3D, assets: CascadeAssetBank, flickers: Array) -> void:
	var mat_cable := ForestMaterials.build_dark_metal_material(Color(0.04, 0.04, 0.05), 0.85, 0.4)
	StructuralDetails.place_hd_highway_guardrail(root, assets)

	var van := Node3D.new()
	van.name = "WreckedCargoVan"
	van.position = Vector3(2.35, 0.0, -0.8)
	van.rotation = Vector3(-0.015, -PI * 0.5 + 0.34, -0.025)
	root.add_child(van)

	var truck_ps: PackedScene = AssetPlacement.load_scene("res://assets/models/vehicles/cargo_van.glb")
	if truck_ps != null:
		var truck_inst := truck_ps.instantiate() as Node3D
		truck_inst.name = "MilitaryTransportModel"
		van.add_child(truck_inst)
		VehicleWeathering.paint_military_transport(truck_inst)
		_setup_hinged_passenger_door(van, truck_inst)
		_setup_open_rear_barn_doors(van, truck_inst)
		# Keep passenger door swung open post-crash so interior & fallen crew read clearly
		var pd := van.get_node_or_null("PassengerDoorHinge") as Node3D
		if pd != null:
			pd.rotation.y = 1.08
		LandmarkCollision.attach_box_col(van, Vector3(-1.85, 1.39, 0.0), Vector3(2.35, 2.78, 2.42), Vector3.ZERO)
		# Hollow walk-in rear cargo bay (floor y=0.56, walls z=±1.06, rear x=+2.86 completely open!)
		LandmarkCollision.attach_box_col(van, Vector3(1.10, 0.28, 0.0), Vector3(3.52, 0.56, 2.15), Vector3.ZERO)
		LandmarkCollision.attach_box_col(van, Vector3(1.15, 1.68, 1.06), Vector3(3.65, 2.20, 0.24), Vector3.ZERO)
		LandmarkCollision.attach_box_col(van, Vector3(1.15, 1.68, -1.06), Vector3(3.65, 2.20, 0.24), Vector3.ZERO)
		LandmarkCollision.attach_box_col(van, Vector3(1.15, 2.66, 0.0), Vector3(3.65, 0.24, 2.36), Vector3.ZERO)
		# Continuous 19-deg rear ramp meeting floor y=0.56 cleanly at x=2.88 with zero vertical step lip
		LandmarkCollision.attach_box_col(van, Vector3(3.58, 0.24, 0.0), Vector3(1.85, 0.12, 1.80), Vector3(0.0, 0.0, -0.35))
	else:
		LandmarkCollision.add_box_col(van, Vector3(0.0, 1.1, 0.0), Vector3(5.6, 2.2, 2.1), assets.mat_rusted_iron)

	# Tactical roof lightbar housing + amber/red emergency strobes
	var bar_housing := LandmarkGeometry.make_box(Vector3(0.28, 0.12, 1.24), ForestMaterials.build_dark_metal_material(Color(0.07, 0.08, 0.07), 0.5, 0.6))
	bar_housing.position = Vector3(-0.95, 2.76, 0.0)
	van.add_child(bar_housing)

	# Interior dim emergency dome lights so dead crew INSIDE the truck are clearly readable
	var cab_dome := OmniLight3D.new()
	cab_dome.position = Vector3(-1.30, 1.92, 0.0)
	cab_dome.light_color = Color(0.75, 0.30, 0.18)
	cab_dome.light_energy = 1.35
	cab_dome.omni_range = 3.2
	cab_dome.shadow_enabled = false
	van.add_child(cab_dome)

	var bay_dome := OmniLight3D.new()
	bay_dome.position = Vector3(1.55, 2.02, 0.0)
	bay_dome.light_color = Color(1.0, 0.42, 0.20)
	bay_dome.light_energy = 1.65
	bay_dome.omni_range = 4.6
	bay_dome.shadow_enabled = false
	van.add_child(bay_dome)

	var bay_led := OmniLight3D.new()
	bay_led.position = Vector3(1.30, 2.34, 0.0)
	bay_led.light_color = Color(0.84, 0.91, 0.98)
	bay_led.light_energy = 1.55
	bay_led.omni_range = 4.8
	bay_led.shadow_enabled = false
	van.add_child(bay_led)

	# Cinematic cold-open camera markers + player exit position (cleanly beside open passenger door)
	var mk_eye := Marker3D.new(); mk_eye.name = "DriverEyeMarker"
	mk_eye.transform = Transform3D(Basis.looking_at(Vector3(-4.2, 1.24, 0.12) - Vector3(-1.24, 1.46, -0.44), Vector3.UP), Vector3(-1.24, 1.46, -0.44))
	van.add_child(mk_eye)

	var mk_bag := Marker3D.new(); mk_bag.name = "GrabBagMarker"
	mk_bag.transform = Transform3D(Basis.looking_at(Vector3(-1.32, 1.12, 0.44) - Vector3(-1.26, 1.44, -0.35), Vector3.UP), Vector3(-1.26, 1.44, -0.35))
	van.add_child(mk_bag)

	var mk_crouch := Marker3D.new(); mk_crouch.name = "CrouchDoorMarker"
	mk_crouch.transform = Transform3D(Basis.looking_at(Vector3(1.55, 1.05, 0.0) - Vector3(-0.35, 1.38, -0.10), Vector3.UP), Vector3(-0.35, 1.38, -0.10))
	van.add_child(mk_crouch)

	var mk_kick := Marker3D.new(); mk_kick.name = "DoorKickMarker"
	mk_kick.transform = Transform3D(Basis.looking_at(Vector3(-1.55, 1.38, -2.20) - Vector3(-1.48, 1.48, -0.45), Vector3.UP), Vector3(-1.48, 1.48, -0.45))
	van.add_child(mk_kick)

	var mk_exit := Marker3D.new(); mk_exit.name = "ExitShoulderMarker"
	mk_exit.position = Vector3(-1.55, 0.0, -2.75)
	van.add_child(mk_exit)

	# Tactical roof emergency lightbar (pulsing amber & red strobe into volumetric rain fog)
	var bar_amber := OmniLight3D.new()
	bar_amber.position = Vector3(-0.95, 2.95, 0.48)
	bar_amber.light_color = Color(1.0, 0.50, 0.10)
	bar_amber.light_energy = 3.2
	bar_amber.light_volumetric_fog_energy = 2.8
	bar_amber.omni_range = 14.0
	bar_amber.shadow_enabled = false
	van.add_child(bar_amber)
	flickers.append({"light": bar_amber, "base": 3.2, "speed": 6.2, "phase": 0.0})

	var bar_red := OmniLight3D.new()
	bar_red.position = Vector3(-0.95, 2.95, -0.48)
	bar_red.light_color = Color(1.0, 0.12, 0.08)
	bar_red.light_energy = 2.6
	bar_red.light_volumetric_fog_energy = 2.4
	bar_red.omni_range = 12.0
	bar_red.shadow_enabled = false
	van.add_child(bar_red)
	flickers.append({"light": bar_red, "base": 2.6, "speed": 6.2, "phase": 3.14})

	# Warm smoking engine glow
	var eng_lt := OmniLight3D.new()
	eng_lt.position = Vector3(-2.65, 1.05, 0.15)
	eng_lt.light_color = Color(1.0, 0.34, 0.08)
	eng_lt.light_energy = 1.6
	eng_lt.light_volumetric_fog_energy = 1.9
	eng_lt.omni_range = 5.5
	eng_lt.shadow_enabled = false
	van.add_child(eng_lt)
	flickers.append({"light": eng_lt, "base": 1.6, "speed": 8.4, "phase": 0.9})

	for hz in [-0.78, 0.78]:
		var head_spot := SpotLight3D.new()
		head_spot.position = Vector3(-2.98, 0.82, hz)
		head_spot.rotation_degrees = Vector3(-4.0, 90.0, 0.0)
		head_spot.light_color = Color(1.0, 0.92, 0.78)
		head_spot.light_energy = 11.5
		head_spot.light_volumetric_fog_energy = 6.2
		head_spot.spot_range = 38.0
		head_spot.spot_angle = 36.0
		head_spot.shadow_enabled = true
		van.add_child(head_spot)

	var haz_lt := OmniLight3D.new()
	haz_lt.position = Vector3(3.15, 0.85, 0.0)
	haz_lt.light_color = Color(1.0, 0.40, 0.08)
	haz_lt.light_energy = 2.0
	haz_lt.light_volumetric_fog_energy = 1.8
	haz_lt.omni_range = 4.2
	haz_lt.shadow_enabled = false
	van.add_child(haz_lt)
	flickers.append({"light": haz_lt, "base": 2.0, "speed": 4.2, "phase": 0.4})

	# Fallen Recon Squadmates ACTUALLY INSIDE the wrecked military transport (pelvis offsets verified vs MakeHuman 0.96m hip height!):
	var squad_bodies: Array[Dictionary] = [
		{"id": "squad_driver", "outfit": "squad", "pose": "seated_slump", "tag": "Sgt. Miller (Driver)", "pickup_id": "body_squad_miller", "loot": "ammo_9mm", "obs": "Slumped dead against the driver seat & steering wheel. Harness sheared clean; zero pulse. Sidearm holster empty."},
		{"id": "squad_point", "outfit": "squad", "pose": "lying_flat", "tag": "Cpl. Reyes (Point)", "pickup_id": "body_squad_reyes", "loot": "ammo_762", "obs": "Thrown flat along the steel load floor of the troop bay next to the spilled weapon crate. Zero signs of breath."},
		{"id": "squad_comms", "outfit": "squad", "pose": "lying_flat", "tag": "Spc. Chen (Comms)", "pickup_id": "body_squad_chen", "loot": "medkit", "obs": "Lying motionless in the rear doorway beside the dead VHF handset. Squad freq 148.42 MHz is dead air."},
	]
	# Driver seat cushion top = 0.945 -> seated_slump hip is at y+0.60, facing van forward (-X) requires holder yaw = +PI*0.5!
	PosedBodyBuilder.spawn_posed_body_vignette(van, Vector3(-1.26, 0.34, 0.47), PI * 0.5, squad_bodies[0], 0)
	# Rear bay load floor = (1.03, 0.56, 0.0) -> lay squadmates cleanly along each wall clear of crates & rifle!
	PosedBodyBuilder.spawn_posed_body_vignette(van, Vector3(0.72, 0.60, -0.48), -PI * 0.5 + 0.08, squad_bodies[1], 1)
	PosedBodyBuilder.spawn_posed_body_vignette(van, Vector3(1.48, 0.60, 0.54), PI * 0.5 + 0.06, squad_bodies[2], 2)

	# Dropped squad rifle & full lived-in military transport gear inside the hollow rear cargo bay!
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "bolt_action_rifle_7_62/bolt_action_rifle_7_62.gltf", van, "DroppedSquadRifle", Vector3(2.26, 0.62, -0.05), Vector3(1.52, 0.35, 0.12), Vector3.ONE * 1.15)
	LandmarkCollision.tag_interactable(van, Vector3(2.26, 0.68, -0.05), Vector3(0.86, 0.22, 0.38), "pickup", "Recover 7.62mm Service Rifle", {"pickup_id": "crash_squad_rifle", "loot_kind": "rifle", "linked_visual": "DroppedSquadRifle"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_military_crate/wooden_military_crate.gltf", van, "BayMilCrateA", Vector3(-0.38, 0.585, 0.62), Vector3(0.0, 0.12, 0.0), Vector3.ONE * 0.85, 0)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_military_crate/wooden_military_crate.gltf", van, "BayMilCrateB", Vector3(-0.40, 0.90, 0.60), Vector3(0.0, -0.24, 0.0), Vector3.ONE * 0.78, 0)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "vintage_radio_transceiver/vintage_radio_transceiver.gltf", van, "BayVHFRig", Vector3(-0.38, 0.585, -0.62), Vector3(0.0, 0.85, 0.0), Vector3.ONE * 1.25)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "metal_jerrycan_green/metal_jerrycan_green.gltf", van, "BayFuelCan", Vector3(0.45, 0.585, -0.78), Vector3(0.0, 1.32, 0.0), Vector3.ONE * 0.95)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "metal_toolbox/metal_toolbox.gltf", van, "BayToolbox", Vector3(1.56, 0.585, -0.74), Vector3(0.0, -0.45, 0.0), Vector3.ONE * 1.05)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "medical_box/medical_box.gltf", van, "BayMedBox", Vector3(1.98, 0.585, 0.68), Vector3(0.0, 0.55, 0.0), Vector3.ONE * 1.05)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "tactical_pack/tactical_pack.glb", van, "BayTacticalPack", Vector3(0.18, 0.64, 0.58), Vector3(-1.48, 0.3, 0.0), Vector3.ONE * 0.28)

	AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "dead_tree_trunk/dead_tree_trunk.gltf", root, "CrashedFallenPine", Vector3(3.4, 0.08, -5.8), Vector3(0.04, 1.15, 0.08), Vector3.ONE * 1.42)
	AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "HighwayCutRock_L1", Vector3(-8.8, -0.30, -4.2), Vector3(0.08, 0.85, -0.05), Vector3.ONE * 2.4)
	AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "HighwayCutRock_L2", Vector3(-9.4, -0.38, -2.5), Vector3(-0.05, 2.3, 0.10), Vector3.ONE * 1.85)
	AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "HighwayCutRock_R1", Vector3(9.1, -0.32, 3.8), Vector3(0.06, -2.15, 0.04), Vector3.ONE * 2.3)
	AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "HighwayCutRock_R2", Vector3(9.6, -0.40, 1.9), Vector3(-0.08, 1.4, -0.06), Vector3.ONE * 1.75)

	var flare_mesh := LandmarkGeometry.make_cyl(0.025, 0.30, ForestMaterials.build_emissive_material(Color(1.0, 0.14, 0.08), 8.5))
	flare_mesh.position = Vector3(4.85, 0.04, 2.75)
	flare_mesh.rotation = Vector3(PI * 0.5, 0.48, 0.0)
	root.add_child(flare_mesh)
	var flare_lt := OmniLight3D.new()
	flare_lt.position = Vector3(4.85, 0.25, 2.75)
	flare_lt.light_color = Color(1.0, 0.16, 0.08)
	flare_lt.light_energy = 4.2
	flare_lt.light_volumetric_fog_energy = 2.6
	flare_lt.omni_range = 14.0
	flare_lt.shadow_enabled = true
	root.add_child(flare_lt)
	flickers.append({"light": flare_lt, "base": 4.2, "speed": 11.5, "phase": 0.7})

	var pole := Node3D.new()
	pole.name = "SnappedCrashPole"
	pole.position = Vector3(6.3, -0.15, -5.8)
	pole.rotation = Vector3(0.10, -0.3, 0.38)
	root.add_child(pole)
	var hd_pole: ArrayMesh = ForestMaterials.extract_gltf_kit_mesh(AssetPlacement.PROPS_HD_BASE + "modular_electricity_poles/modular_electricity_poles.gltf", ["preset_03_*"], Vector3(-6.5, 0.0, 0.0), false, true, 0.25)
	if hd_pole != null:
		var p_mi := MeshInstance3D.new(); p_mi.mesh = hd_pole; p_mi.scale = Vector3.ONE * 1.26
		pole.add_child(p_mi)
	else:
		var shaft := LandmarkGeometry.make_cyl(0.15, 7.6, assets.mat_creosote); shaft.position = Vector3(0.0, 3.8, 0.0); pole.add_child(shaft)
	LandmarkCollision.attach_box_col(pole, Vector3(0.0, 3.6, 0.0), Vector3(0.42, 7.2, 0.42), Vector3.ZERO)

	# Drape the snapped live wire naturally onto the wet shoulder asphalt beside the downed pole (never through the truck hood)
	var wire_top: Vector3 = pole.position + (Basis.from_euler(pole.rotation) * Vector3(-0.6, 7.1, 0.0))
	var wire_road := Vector3(4.9, 0.08, -2.5)
	LandmarkGeometry.add_catenary(root, wire_top, wire_road, 2.05, 16, mat_cable)
	var spark_lt := OmniLight3D.new()
	spark_lt.position = wire_road + Vector3(0.0, 0.22, 0.0)
	spark_lt.light_color = Color(0.58, 0.84, 1.0)
	spark_lt.light_energy = 2.8
	spark_lt.light_volumetric_fog_energy = 3.0
	spark_lt.omni_range = 10.5
	spark_lt.shadow_enabled = false
	root.add_child(spark_lt)
	flickers.append({"light": spark_lt, "base": 2.8, "speed": 14.5, "phase": 1.1})

	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "concrete_road_barrier_02/concrete_road_barrier_02.gltf", root, "CrashBarrier_A", Vector3(-3.8, 0.0, 4.6), Vector3(0.0, -0.25, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "concrete_road_barrier_02/concrete_road_barrier_02.gltf", root, "CrashBarrier_B", Vector3(-2.6, 0.0, -6.5), Vector3(0.0, 0.38, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "utility_box_02/utility_box_02.gltf", root, "CrashRoadUtility", Vector3(8.2, 0.0, -6.2), Vector3(0.0, -0.45, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_crate_02/wooden_crate_02.gltf", root, "CrashSpillCrateA", Vector3(2.8, 0.02, 5.2), Vector3(0.0, 0.62, 0.0), Vector3.ONE * 1.1)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "Barrel_01/Barrel_01.gltf", root, "CrashSpillDrum", Vector3(6.2, 0.0, 4.6), Vector3(0.0, -0.45, 0.0), Vector3.ONE * 1.15)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "clipboard/clipboard.gltf", root, "CrashRouteLog", Vector3(4.0, 0.04, -2.5), Vector3(0.0, 0.85, 0.0), Vector3.ONE * 1.35)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_military_crate/wooden_military_crate.gltf", root, "SpilledCargoCrate", Vector3(0.4, 0.06, 4.3), Vector3(0.0, 0.42, 0.0), Vector3.ONE * 0.92, 0)
	LandmarkCollision.tag_interactable(root, Vector3(0.4, 0.25, 4.3), Vector3(1.1, 0.55, 0.6), "pickup", "Salvage Spare Batteries & Flares", {"pickup_id": "crash_crate", "loot_kind": "battery", "linked_visual": "SpilledCargoCrate"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "ammo_box/ammo_box.gltf", root, "CrashAmmoBox9mm", Vector3(1.05, 0.02, 4.65), Vector3(0.0, -0.35, 0.0), Vector3.ONE * 1.15)
	LandmarkCollision.tag_interactable(root, Vector3(1.05, 0.16, 4.65), Vector3(0.55, 0.35, 0.45), "pickup", "Take 9mm Ammo Box (+12)", {"pickup_id": "crash_ammo_9mm", "loot_kind": "ammo_9mm", "linked_visual": "CrashAmmoBox9mm"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "medical_box/medical_box.gltf", root, "CrashTraumaKit", Vector3(-0.9, 0.06, 2.3), Vector3(0.0, -0.55, 0.0), Vector3.ONE * 1.1)
	LandmarkCollision.tag_interactable(root, Vector3(-0.9, 0.14, 2.3), Vector3(0.55, 0.35, 0.45), "pickup", "Take Emergency Medkit", {"pickup_id": "crash_medkit", "loot_kind": "medkit", "linked_visual": "CrashTraumaKit"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "metal_toolbox/metal_toolbox.gltf", root, "CrashToolbox", Vector3(-1.8, 0.06, 3.2), Vector3(0.0, 0.85, 0.0), Vector3.ONE * 1.1)
	LandmarkCollision.tag_interactable(root, Vector3(-1.8, 0.15, 3.2), Vector3(0.55, 0.35, 0.45), "pickup", "Search Mechanic Case (Spark Plug)", {"pickup_id": "crash_plug", "loot_kind": "spark_plug", "linked_visual": "CrashToolbox"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "metal_jerrycan_green/metal_jerrycan_green.gltf", root, "CrashDieselCan", Vector3(1.3, 0.06, 3.5), Vector3(0.0, -0.25, 0.0), Vector3.ONE)
	LandmarkCollision.tag_interactable(root, Vector3(1.3, 0.25, 3.5), Vector3(0.5, 0.5, 0.5), "pickup", "Take 5L Diesel Jerrycan", {"pickup_id": "crash_diesel", "loot_kind": "diesel", "linked_visual": "CrashDieselCan"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "seadogs_compass/seadogs_compass.gltf", root, "CrashCompassPickup", Vector3(-2.9, 0.08, 1.5), Vector3(0.0, 0.7, 0.0), Vector3.ONE * 1.3)
	LandmarkCollision.tag_interactable(root, Vector3(-2.9, 0.18, 1.5), Vector3(0.55, 0.4, 0.55), "pickup", "Pick Up Dropped Lensatic Compass", {"pickup_id": "crash_compass", "loot_kind": "compass", "linked_visual": "CrashCompassPickup"})
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(2.4, 0.0, 3.8), "crash_gear_1", "trapper_hat", assets, 0.4)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(3.4, 0.0, 4.4), "crash_gear_2", "grid_fleece", assets, -0.3)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(1.8, 0.0, 4.9), "crash_gear_3", "microspikes", assets, 0.9)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(-2.9, 0.0, 2.8), "crash_filter", "water_filter", assets, 0.3)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(-3.3, 0.0, 3.7), "crash_alpine_meal", "alpine_meal", assets, -0.5)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(-2.5, 0.0, 0.5), "crash_med_splint", "splint", assets, 0.7)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(-3.1, 0.0, -3.2), "crash_bivvy", "bivvy_sack", assets, -0.4)
	EnvironmentalDressing.dress_highway_shoulders(root, 404)


static func _setup_hinged_passenger_door(van_root: Node3D, van_inst: Node3D) -> void:
	var hinge := Node3D.new()
	hinge.name = "PassengerDoorHinge"
	hinge.position = Vector3(-2.09, 0.50, -1.00)
	van_root.add_child(hinge)

	var door_parts: Array[String] = [
		"Passenger cab door",
		"Cab door window glazing_001",
		"Cab door window rubber seal_001",
		"Cab door pull handle_001",
		"Commercial door mirror arm_001",
		"Commercial door mirror glass_001",
		"Commercial door mirror housing_001",
		"Commercial door mirror lower convex divider_001",
	]
	var stack: Array[Node] = [van_inst]
	var found: Array[Node3D] = []
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Node3D and String(cur.name) in door_parts:
			found.append(cur as Node3D)
		for ch in cur.get_children():
			stack.append(ch)
	var rel_xforms: Array[Transform3D] = []
	for dn in found:
		var xf: Transform3D = dn.transform
		var p: Node = dn.get_parent()
		while p != null and p != van_inst:
			if p is Node3D:
				xf = (p as Node3D).transform * xf
			p = p.get_parent()
		rel_xforms.append(xf)
	for i in range(found.size()):
		var dn := found[i]
		dn.owner = null
		dn.get_parent().remove_child(dn)
		hinge.add_child(dn)
		dn.transform = Transform3D(Basis.IDENTITY, -hinge.position) * rel_xforms[i]


static func _setup_open_rear_barn_doors(van_root: Node3D, van_inst: Node3D) -> void:
	for side in [
		{
			"name": "RearDoorHinge_L",
			"hinge": Vector3(2.95, 1.40, 0.80),
			"yaw": -2.05,
			"parts": [
				"Left rear barn door",
				"Rear door window glazing",
				"Rear door window rubber seal",
			],
		},
		{
			"name": "RearDoorHinge_R",
			"hinge": Vector3(2.95, 1.40, -0.80),
			"yaw": 1.85,
			"parts": [
				"Right rear barn door",
				"Rear door window glazing_001",
				"Rear door window glazing.001",
				"Rear door window rubber seal_001",
				"Rear door window rubber seal.001",
				"Rear door handle",
				"Rear registration plate",
				"Rear registration plate border",
			],
		},
	]:
		var h := Node3D.new()
		h.name = String(side["name"])
		h.position = side["hinge"] as Vector3
		van_root.add_child(h)
		var plist: Array = side["parts"] as Array
		var found: Array[Node3D] = []
		var st: Array[Node] = [van_inst]
		while not st.is_empty():
			var cur: Node = st.pop_back()
			if cur is Node3D and String(cur.name) in plist:
				found.append(cur as Node3D)
			for ch in cur.get_children():
				st.append(ch)
		var rel_xforms: Array[Transform3D] = []
		for dn in found:
			var xf: Transform3D = dn.transform
			var p: Node = dn.get_parent()
			while p != null and p != van_inst:
				if p is Node3D:
					xf = (p as Node3D).transform * xf
				p = p.get_parent()
			rel_xforms.append(xf)
		for i in range(found.size()):
			var dn := found[i]
			dn.owner = null
			dn.get_parent().remove_child(dn)
			h.add_child(dn)
			dn.transform = Transform3D(Basis.IDENTITY, -h.position) * rel_xforms[i]
		h.rotation.y = float(side["yaw"])
