class_name FinaleCacheBuilder
extends RefCounted

# Builds the Emergency HF Survey Cache (Station HF-01) finale pad, hatch, console, and beacon mast.


static func build(root: Node3D, assets: CascadeAssetBank, beacons: Array, flickers: Array) -> void:
	LandmarkCollision.add_box_col(root, Vector3(0.0, -0.725, 0.0), Vector3(8.2, 1.80, 8.2), assets.mat_concrete)
	for sx in [-4.1, 4.1]:
		var curb_x := LandmarkGeometry.make_box(Vector3(0.18, 0.24, 8.4), assets.mat_concrete)
		curb_x.position = Vector3(sx, 0.14, 0.0)
		root.add_child(curb_x)
		LandmarkCollision.attach_box_col(root, curb_x.position, Vector3(0.18, 0.24, 8.4), Vector3.ZERO)
	for sz in [-4.1, 4.1]:
		var curb_z := LandmarkGeometry.make_box(Vector3(8.4, 0.24, 0.18), assets.mat_concrete)
		curb_z.position = Vector3(0.0, 0.14, sz)
		root.add_child(curb_z)
		LandmarkCollision.attach_box_col(root, curb_z.position, Vector3(8.4, 0.24, 0.18), Vector3.ZERO)
	var mat_tarp := ForestMaterials.build_canvas_material(Color(0.18, 0.24, 0.16), Vector2(2.4, 2.4))
	for cx in [-2.6, 2.6]:
		for cz in [-2.6, 2.6]:
			var post := LandmarkGeometry.make_cyl(0.09, 3.0, assets.mat_rusted_iron)
			post.position = Vector3(cx, 1.5, cz)
			root.add_child(post)
			LandmarkCollision.attach_box_col(root, post.position, Vector3(0.20, 3.0, 0.20), Vector3.ZERO)
	var roof := LandmarkGeometry.make_box(Vector3(5.8, 0.14, 5.8), mat_tarp)
	roof.position = Vector3(0.0, 3.05, 0.0)
	root.add_child(roof)

	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "WoodenTable_01/WoodenTable_01.gltf", root, "HFConsoleDesk", Vector3(0.0, 0.175, -0.8), Vector3.ZERO, Vector3.ONE * 1.4)
	var hf_top: float = 0.944
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "vintage_radio_transceiver/vintage_radio_transceiver.gltf", root, "HFTransceiver", Vector3(-0.35, hf_top, -0.8), Vector3.ZERO, Vector3.ONE * 1.35)
	LandmarkCollision.tag_interactable(root, Vector3(-0.35, hf_top + 0.22, -0.8), Vector3(0.85, 0.55, 0.68), "hf_console", "Send Evac Telemetry (Call Extraction)", {"site_id": 9999})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "cassette_player/cassette_player.gltf", root, "HFRecorder", Vector3(0.55, hf_top, -0.78), Vector3(0.0, -0.35, 0.0), Vector3.ONE * 1.4)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "vintage_oil_lamp/vintage_oil_lamp.gltf", root, "HFLamp", Vector3(-1.05, hf_top, -0.88), Vector3.ZERO, Vector3.ONE * 0.72)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "portable_generator/portable_generator.gltf", root, "CacheGen", Vector3(-2.4, 0.175, 2.2), Vector3(0.0, 0.4, 0.0), Vector3.ONE * 1.3)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "old_military_compressor/old_military_compressor.gltf", root, "CacheCompressor", Vector3(-2.6, 0.175, -0.6), Vector3(0.0, 0.8, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "worn_metal_rack/worn_metal_rack.gltf", root, "CacheRack", Vector3(2.2, 0.175, -0.2), Vector3(0.0, -PI * 0.5, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "water_manhole_cover/water_manhole_cover.gltf", root, "CacheHatch", Vector3(0.0, 0.19, 1.8), Vector3.ZERO, Vector3.ONE * 1.3)
	LandmarkCollision.tag_interactable(root, Vector3(0.0, 0.28, 1.8), Vector3(1.15, 0.45, 1.15), "hf_hatch", "Inspect Sub-Level 04 Access Hatch", {"site_id": 9999})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "power_box_01/power_box_01.gltf", root, "CachePowerBox", Vector3(2.68, 1.45, -2.6), Vector3(0.0, -PI * 0.5, 0.0), Vector3.ONE * 1.2)
	LandmarkCollision.tag_interactable(root, Vector3(2.68, 1.45, -2.6), Vector3(0.75, 0.90, 0.75), "hf_purge", "Pull Thermal Purge Breaker (Burn Site 04)", {"site_id": 9999})
	StructuralDetails.place_decal_placard(root, "HF01SubLevelPlacard", "res://assets/textures/decals/hf01_sublevel_placard.png", Vector3(2.38, 2.32, -2.31), -PI * 0.25, Vector2(1.12, 0.70), assets, true)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_military_crate/wooden_military_crate.gltf", root, "CacheMilCrate", Vector3(2.1, 0.175, -1.6), Vector3(0.0, 0.35, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "medical_box/medical_box.gltf", root, "CacheMedKit", Vector3(2.2, 0.64, -1.6), Vector3(0.0, -0.4, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "metal_jerrycan_green/metal_jerrycan_green.gltf", root, "CacheJerrycan", Vector3(-1.4, 0.175, 2.2), Vector3(0.0, -0.2, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "ammo_box/ammo_box.gltf", root, "CacheEquipment", Vector3(1.8, 0.175, 1.4), Vector3.ZERO, Vector3.ONE * 1.5)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "lighting_tower.glb", root, "CacheLightTower", Vector3(-5.2, 0.0, 4.4), Vector3(0.0, 0.85, 0.0), Vector3.ONE)
	StructuralDetails.place_chainlink_run(root, Vector3(-3.8, 0.0, -4.4), 4, 0.0)

	var mast := LandmarkGeometry.make_cyl(0.07, 11.5, assets.mat_rusted_iron)
	mast.position = Vector3(2.8, 5.75, -2.6)
	root.add_child(mast)
	LandmarkCollision.attach_box_col(root, mast.position, Vector3(0.18, 11.5, 0.18), Vector3.ZERO)
	var mat_glow := ForestMaterials.build_emissive_material(Color(0.18, 1.0, 0.65), 10.0)
	var beacon_bulb := LandmarkGeometry.make_box(Vector3(0.25, 0.25, 0.25), mat_glow)
	beacon_bulb.position = Vector3(2.8, 11.6, -2.6)
	root.add_child(beacon_bulb)
	var beacon_lt := OmniLight3D.new()
	beacon_lt.position = Vector3(2.8, 11.7, -2.6)
	beacon_lt.light_color = Color(0.18, 1.0, 0.65)
	beacon_lt.light_energy = 7.5
	beacon_lt.omni_range = 32.0
	beacon_lt.shadow_enabled = false
	root.add_child(beacon_lt)
	beacons.append({"light": beacon_lt, "mat": mat_glow, "base": 7.5})

	var work_lt := OmniLight3D.new()
	work_lt.position = Vector3(0.0, 2.5, 0.0)
	work_lt.light_color = Color(1.0, 0.86, 0.56)
	work_lt.light_energy = 3.2
	work_lt.omni_range = 12.0
	work_lt.shadow_enabled = false
	root.add_child(work_lt)
	flickers.append({"light": work_lt, "base": 3.2, "speed": 2.8, "phase": 0.2})
	EnvironmentalDressing.dress_structure_skirt(root, Vector2(4.2, 4.2), 9999, 2)
