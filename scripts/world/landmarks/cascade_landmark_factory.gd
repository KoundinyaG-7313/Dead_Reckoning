class_name CascadeLandmarkFactory
extends RefCounted

# Dispatches landmark construction requests to independent per-archetype builders
# and attaches StoryLoreRegistry storytelling vignettes.


static func build_landmark(site: Dictionary, sampler: TerrainSampler, assets: CascadeAssetBank) -> Dictionary:
	var root := Node3D.new()
	root.name = String(site["name"])
	var beacons: Array = []
	var swaying: Array = []
	var flickers: Array = []

	var kind: int = int(site["kind"])
	var pos2 := Vector2(float(site["pos"].x), float(site["pos"].z))
	var base_y: float = sampler.get_height(pos2.x, pos2.y)
	var anchor_world := Vector3(pos2.x, base_y, pos2.y)
	root.rotation.y = float(site.get("yaw", 0.0))

	match kind:
		WorldBlueprint.StructureKind.CRASH_SITE:
			CrashSiteBuilder.build(root, assets, flickers)
		WorldBlueprint.StructureKind.BRIDGE:
			anchor_world = RiverBridgeBuilder.build(root, site, sampler, assets, swaying, flickers)
		WorldBlueprint.StructureKind.RELAY_TOWER:
			RelayTowerBuilder.build(root, int(site["id"]), String(site["name"]), assets, beacons, swaying, flickers)
		WorldBlueprint.StructureKind.SAFE_HOUSE:
			var sub_sh: String = String(site.get("subtype", ""))
			SafehouseBuilder.build(root, int(site["id"]), assets, sub_sh == "fire_lookout", swaying, flickers)
		WorldBlueprint.StructureKind.INDUSTRIAL_HUB:
			IndustrialHubBuilder.build(root, site, assets, flickers)
		WorldBlueprint.StructureKind.QUARANTINE_GATE:
			QuarantineGateBuilder.build(root, int(site["id"]), assets, flickers, bool(site.get("is_mountain_exit", false)))
		WorldBlueprint.StructureKind.TUNNEL_PORTAL:
			TunnelPortalBuilder.build(root, int(site["id"]), assets, flickers)
		WorldBlueprint.StructureKind.CAMPSITE_OR_DECOY:
			CampsiteBuilder.build(root, int(site["id"]), assets, beacons, flickers)
		WorldBlueprint.StructureKind.FINALE_CACHE:
			FinaleCacheBuilder.build(root, assets, beacons, flickers)
		WorldBlueprint.StructureKind.RANGER_OUTPOST:
			RangerOutpostBuilder.build(root, site, assets, swaying, flickers)
		WorldBlueprint.StructureKind.FORESTRY_WORKSITE:
			ForestryWorksiteBuilder.build(root, site, assets, flickers)
		WorldBlueprint.StructureKind.ABANDONED_VEHICLE:
			AbandonedVehicleBuilder.build(root, site, assets, flickers)
		WorldBlueprint.StructureKind.ROAD_BARRICADE:
			RoadBarricadeBuilder.build(root, site, sampler, anchor_world, assets, flickers)
		WorldBlueprint.StructureKind.ISOLATED_DISCOVERY:
			IsolatedDiscoveryBuilder.build(root, site, assets, flickers)

	StorytellingVignettes.build_storytelling_vignettes(root, site, anchor_world, sampler)

	return {
		"id": int(site["id"]),
		"node": root,
		"anchor_world": anchor_world,
		"beacons": beacons,
		"swaying": swaying,
		"flickers": flickers,
	}
