class_name AbandonedVehicleBuilder
extends RefCounted

# Builds abandoned roadside vehicles and derailed rail boxcars with salvage crates.


static func build(root: Node3D, site: Dictionary, assets: CascadeAssetBank, flickers: Array) -> void:
	var sid: int = int(site["id"])
	var sub: String = String(site.get("subtype", "station_wagon"))

	if sub == "derailed_boxcar":
		StructuralDetails.place_hd_freight_boxcar(root, "DerailedBoxcar", Vector3(0.0, 0.14, 0.0), Vector3(0.06, 0.22, -0.14), assets)
	elif sub == "log_truck":
		AssetPlacement.place_gltf("res://assets/models/vehicles/cargo_van.glb", root, "AbandonedLogTruck", Vector3.ZERO, Vector3(0.0, 0.0, 0.04), Vector3.ONE)
		LandmarkCollision.attach_box_col(root, Vector3(0.0, 1.25, 0.0), Vector3(2.1, 2.3, 5.4), Vector3.ZERO)
	elif sub == "patrol_sedan":
		AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "covered_car/covered_car.gltf", root, "AbandonedCoveredCar", Vector3.ZERO, Vector3.ZERO, Vector3.ONE)
		LandmarkCollision.attach_box_col(root, Vector3(0.0, 0.85, 0.0), Vector3(2.0, 1.6, 4.6), Vector3.ZERO)
	elif sub == "forestry_pickup":
		AssetPlacement.place_gltf("res://assets/models/vehicles/cargo_van.glb", root, "AbandonedForestryVan", Vector3.ZERO, Vector3(0.0, PI * 0.5, 0.0), Vector3.ONE)
		LandmarkCollision.attach_box_col(root, Vector3(0.0, 1.25, 0.0), Vector3(2.1, 2.3, 5.4), Vector3.ZERO)
	else:
		AssetPlacement.place_gltf("res://assets/models/vehicles/station_wagon.glb", root, "AbandonedWagon", Vector3.ZERO, Vector3.ZERO, Vector3.ONE)
		LandmarkCollision.attach_box_col(root, Vector3(0.0, 0.85, 0.0), Vector3(2.0, 1.6, 4.6), Vector3.ZERO)

	var loot_pool: Array[String] = ["battery", "medkit", "diesel", "ration", "flare"]
	var chosen: String = loot_pool[sid % loot_pool.size()]
	var label_map: Dictionary = {
		"battery": "Salvage Spare Battery from Wreck",
		"medkit": "Take First-Aid Kit from Vehicle",
		"diesel": "Siphon 5L Diesel from Tank",
		"ration": "Scavenge Rations from Cab",
		"flare": "Take Road Flares from Trunk",
	}
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "plastic_crate_02/plastic_crate_02.gltf", root, "VehSalvageCrate", Vector3(1.5, 0.0, 1.2), Vector3(0.0, 0.4, 0.0), Vector3.ONE)
	LandmarkCollision.tag_interactable(root, Vector3(1.5, 0.25, 1.2), Vector3(0.8, 0.55, 0.8), "pickup", String(label_map[chosen]), {"pickup_id": "veh_loot_%d" % sid, "loot_kind": chosen})
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(-1.9, 0.0, 1.4), "veh_gear_%d" % sid, LandmarkLootTables.pick_gear(LandmarkLootTables.CAMP_GEAR_POOL, sid * 13 + 5), assets, -0.4)

	if sid % 3 == 0:
		var haz := OmniLight3D.new()
		haz.position = Vector3(0.0, 0.9, 2.5)
		haz.light_color = Color(1.0, 0.36, 0.08)
		haz.light_energy = 1.6
		haz.omni_range = 6.5
		haz.shadow_enabled = false
		root.add_child(haz)
		flickers.append({"light": haz, "base": 1.6, "speed": 3.8, "phase": float(sid) * 0.7})
