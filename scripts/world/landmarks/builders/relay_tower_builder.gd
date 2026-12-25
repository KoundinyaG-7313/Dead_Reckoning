class_name RelayTowerBuilder
extends RefCounted

# Builds RF relay lattice towers, operator maintenance shacks, generators, and breakers.


static func build(root: Node3D, site_id: int, site_name: String, assets: CascadeAssetBank, beacons: Array, swaying: Array, flickers: Array) -> void:
	var mat_steel: StandardMaterial3D = ForestMaterials.build_dark_metal_material(Color(0.28, 0.30, 0.31), 0.58, 0.85)
	var mat_red: StandardMaterial3D = ForestMaterials.build_dark_metal_material(Color(0.38, 0.14, 0.12), 0.65, 0.65)
	var mat_cable := ForestMaterials.build_dark_metal_material(Color(0.04, 0.04, 0.05), 0.85, 0.4)

	var tower := Node3D.new()
	tower.position = Vector3(4.2, 0.0, -2.6)
	root.add_child(tower)
	LandmarkCollision.add_box_col(tower, Vector3(0.0, 0.15, 0.0), Vector3(4.2, 0.5, 4.2), assets.mat_concrete)
	for lc in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		LandmarkCollision.attach_box_col(tower, Vector3(lc.x * 1.25, 2.2, lc.y * 1.25), Vector3(0.35, 4.4, 0.35), Vector3.ZERO)

	var bays: int = 8
	var tower_h: float = 26.0
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for b in range(bays):
		var t0: float = float(b) / float(bays)
		var t1: float = float(b + 1) / float(bays)
		var y0: float = 0.25 + t0 * tower_h
		var y1: float = 0.25 + t1 * tower_h
		var r0: float = lerpf(1.45, 0.42, t0)
		var r1: float = lerpf(1.45, 0.42, t1)
		var leg_mat: Material = mat_steel if (b % 2 == 0) else mat_red
		for c in range(4):
			var cn: int = (c + 1) % 4
			var p0 := Vector3(corners[c].x * r0, y0, corners[c].y * r0)
			var p1 := Vector3(corners[c].x * r1, y1, corners[c].y * r1)
			var p1_n := Vector3(corners[cn].x * r1, y1, corners[cn].y * r1)
			LandmarkGeometry.add_strut(tower, p0, p1, 0.065, leg_mat)
			LandmarkGeometry.add_strut(tower, p1, p1_n, 0.036, mat_steel)
			LandmarkGeometry.add_strut(tower, p0, p1_n, 0.025, mat_steel)

	var spire := LandmarkGeometry.make_cyl(0.055, 4.0, mat_steel)
	spire.position = Vector3(0.0, tower_h + 2.1, 0.0)
	tower.add_child(spire)

	var mat_beacon: StandardMaterial3D = ForestMaterials.build_emissive_material(Color(1.0, 0.12, 0.08), 11.0)
	var bulb := MeshInstance3D.new()
	var sph := SphereMesh.new(); sph.radius = 0.28; sph.height = 0.56
	bulb.mesh = sph; bulb.material_override = mat_beacon
	bulb.position = Vector3(0.0, tower_h + 4.2, 0.0)
	tower.add_child(bulb)

	var b_lt := OmniLight3D.new()
	b_lt.position = Vector3(0.0, tower_h + 4.3, 0.0)
	b_lt.light_color = Color(1.0, 0.12, 0.08)
	b_lt.light_energy = 9.0
	b_lt.omni_range = 38.0
	b_lt.shadow_enabled = false
	tower.add_child(b_lt)
	beacons.append({"light": b_lt, "mat": mat_beacon, "base": 9.0})

	var shack := Node3D.new()
	shack.position = Vector3(-4.2, 0.0, 1.4)
	shack.rotation.y = 0.85
	root.add_child(shack)
	StructuralDetails.build_simple_shack_shell(shack, 4.4, 3.6, 2.75, assets, true)

	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "WoodenTable_01/WoodenTable_01.gltf", shack, "Desk", Vector3(0.85, 0.10, 0.1), Vector3.ZERO, Vector3.ONE * 1.22)
	var desk_top_y: float = 0.77
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "vintage_radio_transceiver/vintage_radio_transceiver.gltf", shack, "RelayTransceiver", Vector3(0.42, desk_top_y, 0.08), Vector3(0.0, -0.35, 0.0), Vector3.ONE * 1.05)
	LandmarkCollision.tag_interactable(shack, Vector3(0.42, desk_top_y + 0.14, 0.08), Vector3(0.65, 0.42, 0.55), "radio_box", "Toggle Relay Radio Box", {"radio_id": "relay_rad_%d" % site_id, "radio_label": "Relay VHF Transceiver"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "cassette_player/cassette_player.gltf", shack, "RadioDeck", Vector3(1.08, desk_top_y, 0.16), Vector3(0.0, 0.35, 0.0), Vector3.ONE * 1.3)
	LandmarkCollision.tag_interactable(shack, Vector3(1.08, desk_top_y + 0.14, 0.16), Vector3(0.52, 0.36, 0.45), "radio_box_take", "Pick Up Portable Radio Box", {"radio_id": "relay_deck_%d" % site_id, "radio_label": "Portable Cassette Radio"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "vintage_oil_lamp/vintage_oil_lamp.gltf", shack, "DeskOilLamp", Vector3(0.18, desk_top_y, -0.14), Vector3.ZERO, Vector3.ONE * 0.65)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "ammo_box/ammo_box.gltf", shack, "ToolCase", Vector3(1.48, desk_top_y, 0.0), Vector3(0.0, -0.4, 0.0), Vector3.ONE * 1.3)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "WoodenChair_01/WoodenChair_01.gltf", shack, "OperatorChair", Vector3(0.82, 0.10, -0.58), Vector3(0.0, 0.25, 0.0), Vector3.ONE * 0.36)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "caged_hanging_light/caged_hanging_light.gltf", shack, "ShackCeilingLamp", Vector3(0.0, 2.77, 0.0), Vector3.ZERO, Vector3.ONE * 0.72)

	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "Barrel_01/Barrel_01.gltf", shack, "DieselDrum", Vector3(-2.6, 0.0, -0.5), Vector3.ZERO, Vector3.ONE * 1.1, 0)
	LandmarkCollision.tag_interactable(shack, Vector3(-2.6, 0.45, -0.5), Vector3(0.7, 0.95, 0.7), "pickup", "Siphon Diesel Fuel", {"pickup_id": "relay_diesel_%d" % site_id, "loot_kind": "diesel", "linked_visual": "DieselDrum"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "portable_generator/portable_generator.gltf", shack, "RelayGenerator", Vector3(-2.9, 0.0, 0.6), Vector3(0.0, 0.7, 0.0), Vector3.ONE * 1.2, 0)
	LandmarkCollision.tag_interactable(shack, Vector3(-2.9, 0.35, 0.6), Vector3(1.0, 0.75, 0.8), "generator", "Service & Start Relay Generator", {"site_id": site_id})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "power_box_01/power_box_01.gltf", shack, "RelayBreakerBox", Vector3(2.33, 1.45, 0.2), Vector3(0.0, PI * 0.5, 0.0), Vector3.ONE * 1.2)
	LandmarkCollision.tag_interactable(shack, Vector3(2.45, 1.45, 0.2), Vector3(0.55, 0.7, 0.55), "relay_breaker", "Throw Relay Main Breaker", {"site_id": site_id, "site_name": site_name})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_military_crate/wooden_military_crate.gltf", root, "TowerCrate", Vector3(1.5, 0.0, -2.5), Vector3(0.0, -0.45, 0.0), Vector3.ONE * 0.85, 0)
	LandmarkCollision.tag_interactable(root, Vector3(1.5, 0.25, -2.5), Vector3(1.1, 0.55, 0.6), "pickup", "Loot Supply Crate (Flares)", {"pickup_id": "relay_crate_%d" % site_id, "loot_kind": "flare", "linked_visual": "TowerCrate"})
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(-2.4, 0.0, 2.2), "rel_gear_a_%d" % site_id, LandmarkLootTables.pick_gear(LandmarkLootTables.ALPINE_GEAR_POOL, site_id * 17 + 3), assets, 0.6)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(2.8, 0.0, 1.9), "rel_gear_b_%d" % site_id, LandmarkLootTables.pick_gear(LandmarkLootTables.ALPINE_GEAR_POOL, site_id * 19 + 8), assets, -0.4)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "utility_box_01/utility_box_01.gltf", tower, "TowerUtilityBox", Vector3(-2.3, 0.0, 1.5), Vector3(0.0, 0.65, 0.0), Vector3.ONE)
	var sanc_lt := OmniLight3D.new()
	sanc_lt.position = Vector3(-1.5, 4.2, 2.2)
	sanc_lt.light_color = Color(0.95, 0.90, 0.76)
	sanc_lt.omni_range = 24.0
	sanc_lt.visible = false
	sanc_lt.set_meta("sanctuary_light", true)
	sanc_lt.set_meta("powered_energy", 6.5)
	root.add_child(sanc_lt)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "portable_searchlight/portable_searchlight.gltf", root, "TowerSearchlight", Vector3(0.2, 0.0, 4.4), Vector3(0.0, 2.55, 0.0), Vector3.ONE * 1.15)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "worn_metal_rack/worn_metal_rack.gltf", shack, "OperatorRack", Vector3(-1.55, 0.10, -1.05), Vector3.ZERO, Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "tool_cart/tool_cart.gltf", tower, "TowerToolCart", Vector3(-2.6, 0.0, -0.8), Vector3(0.0, 0.45, 0.0), Vector3.ONE)
	StructuralDetails.place_chainlink_run(root, Vector3(-3.8, 0.0, -5.8), 4, 0.0)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "utility_box_02/utility_box_02.gltf", root, "RelaySwitchBox", Vector3(-1.4, 0.0, -4.8), Vector3(0.0, 0.25, 0.0), Vector3.ONE)
	StructuralDetails.place_chainlink_run(root, Vector3(1.0, 0.0, -5.6), 4, 0.0)

	LandmarkCollision.add_box_col(tower, Vector3(0.0, -0.85, 0.0), Vector3(4.3, 1.8, 4.3), assets.mat_concrete)
	LandmarkCollision.add_box_col(shack, Vector3(0.0, -0.75, 0.0), Vector3(4.6, 1.5, 3.8), assets.mat_concrete)

	EnvironmentalDressing.attach_swaying_lantern(shack, Vector3(-1.55, 2.15, 2.05), assets, swaying, flickers, Color(1.0, 0.62, 0.24), 3.6)
	LandmarkGeometry.add_catenary(root, shack.position + Vector3(1.5, 2.6, 0.0), tower.position + Vector3(-1.2, 2.4, 0.0), 0.55, 8, mat_cable)
	EnvironmentalDressing.dress_clearing_perimeter(root, 4.2, 12.5, 26, site_id * 17 + 3, true)
