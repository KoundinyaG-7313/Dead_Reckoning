class_name CrashSiteBuilder
extends RefCounted

# Builds the Kilometer 0 Highway crash site with cargo van, hinged passenger door, downed wire, and salvage.


static func build(root: Node3D, assets: CascadeAssetBank, flickers: Array) -> void:
	var mat_cable := ForestMaterials.build_dark_metal_material(Color(0.04, 0.04, 0.05), 0.85, 0.4)
	StructuralDetails.place_hd_highway_guardrail(root, assets)

	var van := Node3D.new()
	van.name = "WreckedCargoVan"
	van.position = Vector3(2.35, 0.05, -0.8)
	van.rotation = Vector3(-0.015, -PI * 0.5 + 0.34, -0.02)
	root.add_child(van)

	var van_ps: PackedScene = AssetPlacement.load_scene("res://assets/models/vehicles/cargo_van.glb")
	if van_ps != null:
		var van_inst := van_ps.instantiate() as Node3D
		van_inst.name = "CargoVanModel"
		van.add_child(van_inst)
		EnvironmentalDressing.weather_vehicle(van_inst, Color(0.50, 0.54, 0.50), 0.52)
		_setup_hinged_passenger_door(van, van_inst)
		LandmarkCollision.attach_box_col(van, Vector3(0.0, 1.39, 0.0), Vector3(6.03, 2.78, 2.50), Vector3.ZERO)
	else:
		LandmarkCollision.add_box_col(van, Vector3(0.0, 1.1, 0.0), Vector3(5.6, 2.2, 2.1), assets.mat_rusted_iron)

	var mk_eye := Marker3D.new(); mk_eye.name = "DriverEyeMarker"
	mk_eye.transform = Transform3D(Basis.looking_at(Vector3(-4.2, 1.24, 0.12) - Vector3(-1.20, 1.47, 0.47), Vector3.UP), Vector3(-1.20, 1.47, 0.47))
	van.add_child(mk_eye)

	var mk_bag := Marker3D.new(); mk_bag.name = "GrabBagMarker"
	mk_bag.transform = Transform3D(Basis.looking_at(Vector3(-1.32, 1.08, -0.55) - Vector3(-1.28, 1.44, 0.24), Vector3.UP), Vector3(-1.28, 1.44, 0.24))
	van.add_child(mk_bag)

	var mk_crouch := Marker3D.new(); mk_crouch.name = "CrouchDoorMarker"
	mk_crouch.transform = Transform3D(Basis.looking_at(Vector3(-1.55, 1.35, -1.85) - Vector3(-1.42, 1.44, -0.32), Vector3.UP), Vector3(-1.42, 1.44, -0.32))
	van.add_child(mk_crouch)

	var mk_kick := Marker3D.new(); mk_kick.name = "DoorKickMarker"
	mk_kick.transform = Transform3D(Basis.looking_at(Vector3(-1.55, 1.38, -2.20) - Vector3(-1.48, 1.48, -0.45), Vector3.UP), Vector3(-1.48, 1.48, -0.45))
	van.add_child(mk_kick)

	var mk_exit := Marker3D.new(); mk_exit.name = "ExitShoulderMarker"
	mk_exit.position = Vector3(-1.55, 0.0, -2.28)
	van.add_child(mk_exit)

	var pack_mesh := LandmarkGeometry.make_box(Vector3(0.36, 0.44, 0.28), ForestMaterials.build_canvas_material(Color(0.20, 0.26, 0.16)))
	pack_mesh.name = "CabSeatRucksack"
	pack_mesh.position = Vector3(-1.30, 1.22, -0.34)
	pack_mesh.rotation = Vector3(0.08, 0.3, -0.12)
	van.add_child(pack_mesh)
	var duff_mesh := LandmarkGeometry.make_cyl(0.16, 0.56, ForestMaterials.build_canvas_material(Color(0.28, 0.22, 0.16)))
	duff_mesh.name = "CabSeatDuffel"
	duff_mesh.position = Vector3(-1.32, 1.14, -0.68)
	duff_mesh.rotation = Vector3(0.0, 0.15, PI * 0.5)
	van.add_child(duff_mesh)

	var cab_dome := OmniLight3D.new()
	cab_dome.position = Vector3(-1.35, 1.98, 0.0)
	cab_dome.light_color = Color(0.56, 0.68, 0.84)
	cab_dome.light_energy = 0.24
	cab_dome.omni_range = 2.1
	cab_dome.shadow_enabled = false
	van.add_child(cab_dome)

	var dash_strip := LandmarkGeometry.make_box(Vector3(0.020, 0.026, 0.30), ForestMaterials.build_emissive_material(Color(0.18, 0.56, 0.38), 0.36))
	dash_strip.position = Vector3(-1.82, 1.21, 0.46)
	van.add_child(dash_strip)
	var hazard_led := LandmarkGeometry.make_box(Vector3(0.016, 0.014, 0.030), ForestMaterials.build_emissive_material(Color(0.95, 0.20, 0.10), 0.65))
	hazard_led.position = Vector3(-1.82, 1.25, 0.18)
	van.add_child(hazard_led)
	var dash_lt := OmniLight3D.new()
	dash_lt.position = Vector3(-1.75, 1.22, 0.46)
	dash_lt.light_color = Color(0.42, 0.78, 0.62)
	dash_lt.light_energy = 0.14
	dash_lt.omni_range = 0.60
	van.add_child(dash_lt)

	for hz in [-0.72, 0.72]:
		var head_spot := SpotLight3D.new()
		head_spot.position = Vector3(-2.98, 0.72, hz)
		head_spot.rotation_degrees = Vector3(-5.0, 90.0, 0.0)
		head_spot.light_color = Color(1.0, 0.92, 0.76)
		head_spot.light_energy = 7.2
		head_spot.light_volumetric_fog_energy = 4.6
		head_spot.spot_range = 32.0
		head_spot.spot_angle = 34.0
		head_spot.shadow_enabled = false
		van.add_child(head_spot)

	var haz_lt := OmniLight3D.new()
	haz_lt.position = Vector3(3.15, 0.85, 0.0)
	haz_lt.light_color = Color(1.0, 0.40, 0.08)
	haz_lt.light_energy = 1.8
	haz_lt.light_volumetric_fog_energy = 1.6
	haz_lt.omni_range = 3.2
	haz_lt.shadow_enabled = false
	van.add_child(haz_lt)
	flickers.append({"light": haz_lt, "base": 1.8, "speed": 4.2, "phase": 0.4})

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

	var wire_top: Vector3 = pole.position + (Basis.from_euler(pole.rotation) * Vector3(-0.6, 7.1, 0.0))
	var wire_road: Vector3 = van.position + (Basis.from_euler(van.rotation) * Vector3(-2.45, 0.96, 0.16))
	LandmarkGeometry.add_catenary(root, wire_top, wire_road, 1.15, 14, mat_cable)
	var spark_lt := OmniLight3D.new()
	spark_lt.position = wire_road + Vector3(0.0, 0.20, 0.0)
	spark_lt.light_color = Color(0.58, 0.84, 1.0)
	spark_lt.light_energy = 2.8
	spark_lt.light_volumetric_fog_energy = 3.0
	spark_lt.omni_range = 10.5
	spark_lt.shadow_enabled = false
	root.add_child(spark_lt)
	flickers.append({"light": spark_lt, "base": 2.8, "speed": 14.5, "phase": 1.1})

	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "concrete_road_barrier_02/concrete_road_barrier_02.gltf", root, "CrashBarrier_A", Vector3(-3.8, 0.0, 4.6), Vector3(0.0, -0.25, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "concrete_road_barrier_02/concrete_road_barrier_02.gltf", root, "CrashBarrier_B", Vector3(-2.6, 0.0, -6.5), Vector3(0.0, 0.38, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "utility_box_02/utility_box_02.gltf", root, "CrashRoadUtility", Vector3(6.8, 0.0, -4.4), Vector3(0.0, -0.45, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_crate_02/wooden_crate_02.gltf", root, "CrashSpillCrateA", Vector3(2.8, 0.02, 5.2), Vector3(0.0, 0.62, 0.0), Vector3.ONE * 1.1)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "Barrel_01/Barrel_01.gltf", root, "CrashSpillDrum", Vector3(6.2, 0.0, 4.6), Vector3(0.0, -0.45, 0.0), Vector3.ONE * 1.15)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "clipboard/clipboard.gltf", root, "CrashRouteLog", Vector3(4.0, 0.04, -2.5), Vector3(0.0, 0.85, 0.0), Vector3.ONE * 1.35)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_military_crate/wooden_military_crate.gltf", root, "SpilledCargoCrate", Vector3(0.4, 0.06, 4.3), Vector3(0.0, 0.42, 0.0), Vector3.ONE * 0.92, 0)
	LandmarkCollision.tag_interactable(root, Vector3(0.4, 0.25, 4.3), Vector3(1.1, 0.55, 0.6), "pickup", "Salvage Spare Batteries & Flares", {"pickup_id": "crash_crate", "loot_kind": "battery", "linked_visual": "SpilledCargoCrate"})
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
