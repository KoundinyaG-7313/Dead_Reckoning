class_name TunnelPortalBuilder
extends RefCounted

# Builds hillside-anchored subterranean tunnel/culvert portals with rail tracks and emergency gear.


static func build(root: Node3D, site_id: int, assets: CascadeAssetBank, flickers: Array) -> void:
	LandmarkCollision.add_box_col(root, Vector3(0.0, -0.95, 1.2), Vector3(8.4, 2.0, 7.6), assets.mat_concrete)
	LandmarkCollision.add_box_col(root, Vector3(-2.6, 2.2, -1.6), Vector3(1.6, 4.6, 3.8), assets.mat_concrete)
	LandmarkCollision.add_box_col(root, Vector3(2.6, 2.2, -1.6), Vector3(1.6, 4.6, 3.8), assets.mat_concrete)
	LandmarkCollision.add_box_col(root, Vector3(0.0, 4.0, -1.6), Vector3(7.0, 1.1, 3.8), assets.mat_concrete)
	var recess := LandmarkGeometry.make_box(Vector3(3.6, 3.4, 0.4), ForestMaterials.build_dark_metal_material(Color(0.03, 0.03, 0.04), 0.9, 0.2))
	recess.position = Vector3(0.0, 1.7, 0.02)
	root.add_child(recess)
	LandmarkCollision.add_box_col(root, Vector3(0.0, 1.7, 0.18), Vector3(3.2, 3.0, 0.20), assets.mat_rusted_iron)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "rollershutter_door/rollershutter_door.gltf", root, "TunnelBlastShutter", Vector3(-1.1, 0.05, 0.24), Vector3.ZERO, Vector3(1.1, 1.25, 1.0))
	AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "TunnelCliffL1", Vector3(-4.8, -0.38, -1.8), Vector3(0.05, 0.45, 0.0), Vector3.ONE * 2.8)
	AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "TunnelCliffL2", Vector3(-5.6, 1.4, -2.1), Vector3(0.15, 1.75, -0.1), Vector3.ONE * 2.6)
	AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "TunnelCliffR1", Vector3(4.8, -0.38, -1.6), Vector3(-0.04, -2.15, 0.05), Vector3.ONE * 2.8)
	AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "TunnelCliffR2", Vector3(5.6, 1.4, -2.0), Vector3(0.12, 0.65, 0.08), Vector3.ONE * 2.6)
	AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "TunnelCliffTop", Vector3(0.0, 3.8, -2.6), Vector3(-0.20, 1.2, 0.0), Vector3(4.6, 2.8, 3.4))
	# Earth/rock hillside berm behind the headwall so the portal reads as built into a mountain slope
	AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "TunnelBermBackC", Vector3(0.0, 1.6, -5.8), Vector3(0.10, 0.40, 0.0), Vector3(6.2, 4.4, 4.8))
	AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "TunnelBermBackL", Vector3(-7.6, 0.2, -4.6), Vector3(0.08, 1.35, -0.05), Vector3(4.8, 3.2, 4.2))
	AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "TunnelBermBackR", Vector3(7.6, 0.2, -4.6), Vector3(-0.06, -1.15, 0.05), Vector3(4.8, 3.2, 4.2))
	EnvironmentalDressing.dress_clearing_perimeter(root, 7.2, 16.0, 18, site_id * 29 + 3, true)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "security_light/security_light.gltf", root, "TunnelSecLight", Vector3(0.0, 3.55, 0.28), Vector3.ZERO, Vector3.ONE * 1.25)
	StructuralDetails.place_hd_rail_track(root, "TunnelRailTrack", Vector3(0.0, 0.05, 2.2), 5.2, 0.0, assets)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "bolt_cutters_01/bolt_cutters_01.gltf", root, "TunnelBoltCutters", Vector3(-2.6, 0.45, 1.6), Vector3(0.2, 0.8, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "fire_alarm/fire_alarm.gltf", root, "TunnelAlarm", Vector3(-1.95, 1.65, 0.26), Vector3.ZERO, Vector3.ONE * 1.4)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "propane_tank/propane_tank.gltf", root, "TunnelPropane", Vector3(2.4, 0.05, 1.8), Vector3(0.0, 0.4, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "concrete_road_barrier_02/concrete_road_barrier_02.gltf", root, "TunnelBarrier", Vector3(1.5, 0.05, 3.1), Vector3(0.0, -0.25, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "utility_box_01/utility_box_01.gltf", root, "TunnelUtility", Vector3(-3.0, 0.05, 0.8), Vector3.ZERO, Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "water_manhole_cover/water_manhole_cover.gltf", root, "TunnelDrainHatch", Vector3(-0.8, 0.06, 2.6), Vector3.ZERO, Vector3.ONE * 1.4)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "worn_metal_rack/worn_metal_rack.gltf", root, "TunnelGearRack", Vector3(2.9, 0.05, 0.6), Vector3(0.0, -PI * 0.5, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "street_lamp_02/street_lamp_02.gltf", root, "TunnelStreetLamp", Vector3(-3.5, 0.05, 3.4), Vector3(0.0, 0.4, 0.0), Vector3.ONE)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "portable_searchlight/portable_searchlight.gltf", root, "TunnelSearchlight", Vector3(3.1, 0.05, 3.2), Vector3(0.0, 2.55, 0.0), Vector3.ONE * 1.15)

	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.0, 3.2, 0.65)
	lamp.light_color = Color(0.95, 0.48, 0.22)
	lamp.light_energy = 2.1
	lamp.omni_range = 11.5
	lamp.shadow_enabled = false
	root.add_child(lamp)
	flickers.append({"light": lamp, "base": 2.1, "speed": 5.8, "phase": 1.7})
	LandmarkCollision.tag_interactable(root, Vector3(2.9, 0.65, 0.6), Vector3(0.95, 1.1, 0.75), "pickup", "Take Tunnel Emergency Flares", {"pickup_id": "tun_flare_%d" % site_id, "loot_kind": "flare"})
	LandmarkCollision.tag_interactable(root, Vector3(-3.0, 0.55, 0.8), Vector3(0.75, 0.9, 0.75), "pickup", "Salvage Tunnel 6V Battery", {"pickup_id": "tun_batt_%d" % site_id, "loot_kind": "battery"})
