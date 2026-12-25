class_name CampsiteBuilder
extends RefCounted

# Builds field campsites, decoy relay beacons, expedition tents, fire pits, and gear caches.


static func build(root: Node3D, site_id: int, assets: CascadeAssetBank, beacons: Array, flickers: Array) -> void:
	StructuralDetails.place_hd_expedition_tent(root, "CampTent", Vector3(2.0, 0.0, -1.2), -0.75, assets)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "stone_fire_pit/stone_fire_pit.gltf", root, "CampStoneFirePit", Vector3(-0.5, 0.08, 0.8), Vector3.ZERO, Vector3.ONE)
	var tbl_rig := Node3D.new()
	tbl_rig.name = "CampTableRig"
	tbl_rig.position = Vector3(-0.6, 0.0, -2.8)
	tbl_rig.rotation = Vector3(0.0, 0.35, 0.0)
	root.add_child(tbl_rig)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_picnic_table/wooden_picnic_table.gltf", tbl_rig, "CampPicnicTable", Vector3.ZERO, Vector3.ZERO, Vector3.ONE * 0.92)
	var tbl_top: float = 0.686
	# Parent ALL tabletop props directly to CampTableRig so they stay 100% flush & parallel to the rotated planks!
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_lantern_01/wooden_lantern_01.gltf", tbl_rig, "CampTableLantern", Vector3(0.0, tbl_top + 0.011, -0.35), Vector3.ZERO, Vector3.ONE)
	var camp_lt := OmniLight3D.new()
	camp_lt.position = Vector3(0.0, tbl_top + 0.25, -0.35)
	camp_lt.light_color = Color(1.0, 0.62, 0.24)
	camp_lt.light_energy = 1.15
	camp_lt.omni_range = 5.0
	camp_lt.shadow_enabled = false
	tbl_rig.add_child(camp_lt)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "wooden_crate_02/wooden_crate_02.gltf", root, "CampGearCrate", Vector3(-1.8, 0.0, 2.2), Vector3(0.0, 0.55, 0.0), Vector3.ONE * 0.95, 0)
	LandmarkCollision.tag_interactable(root, Vector3(-1.8, 0.24, 2.2), Vector3(1.1, 0.55, 0.6), "pickup", "Scavenge Lensatic Compass & Rations", {"pickup_id": "camp_compass_%d" % site_id, "loot_kind": "compass"})
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "medical_box/medical_box.gltf", root, "CampMedBox", Vector3(1.15, 0.01, -0.35), Vector3(0.0, -0.72, 0.0), Vector3.ONE * 0.78)
	LandmarkCollision.tag_interactable(root, Vector3(1.15, 0.12, -0.35), Vector3(0.48, 0.30, 0.38), "pickup", "Loot Field Rations", {"pickup_id": "camp_med_%d" % site_id, "loot_kind": "ration"})
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(2.1, 0.0, 1.4), "camp_gear_a_%d" % site_id, LandmarkLootTables.pick_gear(LandmarkLootTables.CAMP_GEAR_POOL, site_id * 7 + 1), assets, 0.5)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(-2.2, 0.0, -1.5), "camp_gear_b_%d" % site_id, LandmarkLootTables.pick_gear(LandmarkLootTables.CAMP_GEAR_POOL, site_id * 11 + 5), assets, -0.8)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(0.4, 0.0, 2.7), "camp_gear_c_%d" % site_id, LandmarkLootTables.pick_gear(LandmarkLootTables.ALPINE_GEAR_POOL, site_id * 13 + 3), assets, 1.4)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(-1.35, 0.0, -1.85), "camp_rep_%d" % site_id, "repair_kit", assets, 0.35)
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(-1.8, 0.0, 0.5), "camp_food_%d" % site_id, LandmarkLootTables.pick_gear(LandmarkLootTables.CAMPCRAFT_LOOT_POOL, site_id * 5 + 2), assets, -0.3)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "vintage_oil_lamp/vintage_oil_lamp.gltf", root, "CampLamp", Vector3(1.1, 0.02, 0.4), Vector3.ZERO, Vector3.ONE * 0.72)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "barrel_03/barrel_03.gltf", root, "CampDrum", Vector3(-2.6, 0.0, -1.2), Vector3.ZERO, Vector3.ONE * 1.1)

	# Firearms & Ammunition camp caches (alternating pistol/rifle + guaranteed ammo box aligned to CampTableRig!)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "ammo_box/ammo_box.gltf", tbl_rig, "CampAmmoBox_%d" % site_id, Vector3(0.28, tbl_top, 0.16), Vector3(0.0, 0.12, 0.0), Vector3.ONE * 1.15)
	if site_id % 2 == 0:
		LandmarkCollision.tag_interactable(tbl_rig, Vector3(0.28, tbl_top + 0.12, 0.16), Vector3(0.55, 0.35, 0.45), "pickup", "Take 9mm Ammo Box (+12)", {"pickup_id": "camp_ammo9_%d" % site_id, "loot_kind": "ammo_9mm", "linked_visual": "CampAmmoBox_%d" % site_id})
		AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "bolt_action_rifle_7_62/bolt_action_rifle_7_62.gltf", tbl_rig, "CampWeapon_%d" % site_id, Vector3(-0.04, tbl_top + 0.045, 0.78), Vector3(1.57, PI * 0.5, 0.0), Vector3.ONE * 1.05)
		LandmarkCollision.tag_interactable(tbl_rig, Vector3(-0.04, tbl_top + 0.12, 0.78), Vector3(0.45, 0.32, 1.10), "pickup", "Recover 7.62mm Bolt-Action Rifle", {"pickup_id": "camp_rifle_%d" % site_id, "loot_kind": "rifle", "linked_visual": "CampWeapon_%d" % site_id})
	else:
		LandmarkCollision.tag_interactable(tbl_rig, Vector3(0.28, tbl_top + 0.12, 0.16), Vector3(0.55, 0.35, 0.45), "pickup", "Take 7.62mm Ammo Box (+5)", {"pickup_id": "camp_ammo762_%d" % site_id, "loot_kind": "ammo_762", "linked_visual": "CampAmmoBox_%d" % site_id})
		AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "service_pistol/service_pistol.gltf", tbl_rig, "CampWeapon_%d" % site_id, Vector3(-0.22, tbl_top + 0.025, 0.56), Vector3(PI * 0.5, 0.35, 0.0), Vector3.ONE * 1.15)
		LandmarkCollision.tag_interactable(tbl_rig, Vector3(-0.22, tbl_top + 0.10, 0.56), Vector3(0.45, 0.30, 0.45), "pickup", "Recover 9mm Pistol & Mag", {"pickup_id": "camp_pistol_%d" % site_id, "loot_kind": "pistol", "linked_visual": "CampWeapon_%d" % site_id})
		var cw := tbl_rig.get_node_or_null("CampWeapon_%d" % site_id)
		if cw != null:
			for sub_n in cw.find_children("*", "Node", true, false):
				var sn := String(sub_n.name).to_lower()
				if sn.ends_with("_b") or sn.contains("magazine") or sn.contains("bullet"):
					if sub_n.get_parent() != null: sub_n.get_parent().remove_child(sub_n)
					sub_n.free()

	if site_id % 2 == 1:
		var mat_mast := ForestMaterials.build_dark_metal_material(Color(0.24, 0.25, 0.27), 0.62, 0.78)
		var base_plate := LandmarkGeometry.make_cyl(0.22, 0.10, assets.mat_concrete)
		base_plate.position = Vector3(1.1, 0.05, 1.8)
		root.add_child(base_plate)
		var pole := LandmarkGeometry.make_cyl(0.036, 3.85, mat_mast)
		pole.position = Vector3(1.1, 1.95, 1.8)
		root.add_child(pole)
		var collar := LandmarkGeometry.make_cyl(0.085, 0.10, mat_mast)
		collar.position = Vector3(1.1, 3.86, 1.8)
		root.add_child(collar)
		var cap := LandmarkGeometry.make_cyl(0.095, 0.04, mat_mast)
		cap.position = Vector3(1.1, 4.08, 1.8)
		root.add_child(cap)
		var mat_led := ForestMaterials.build_emissive_material(Color(1.0, 0.14, 0.10), 4.8)
		var tip := MeshInstance3D.new()
		var sph := SphereMesh.new(); sph.radius = 0.075; sph.height = 0.16; sph.radial_segments = 12; sph.rings = 6
		tip.mesh = sph; tip.material_override = mat_led
		tip.position = Vector3(1.1, 3.98, 1.8)
		root.add_child(tip)
		var lt := OmniLight3D.new()
		lt.position = Vector3(1.1, 4.0, 1.8)
		lt.light_color = Color(1.0, 0.14, 0.10)
		lt.light_energy = 2.4
		lt.omni_range = 14.0
		lt.shadow_enabled = false
		root.add_child(lt)
		beacons.append({"light": lt, "mat": mat_led, "base": 2.4})
	else:
		var ember := OmniLight3D.new()
		ember.position = Vector3(-0.5, 0.4, 0.8)
		ember.light_color = Color(1.0, 0.45, 0.14)
		ember.light_energy = 1.6
		ember.omni_range = 8.5
		ember.shadow_enabled = false
		root.add_child(ember)
		flickers.append({"light": ember, "base": 1.6, "speed": 3.5, "phase": float(site_id)})
	EnvironmentalDressing.dress_clearing_perimeter(root, 4.9, 10.5, 22, site_id * 31 + 9, false)
