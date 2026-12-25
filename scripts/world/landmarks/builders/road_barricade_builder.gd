class_name RoadBarricadeBuilder
extends RefCounted

# Builds highway/trail road barricades, fallen trees, smashed gates, and warning lights.


static func _ground_offset(sampler: TerrainSampler, anchor_world: Vector3, yaw: float, local_xz: Vector2, half_span: float, obj_rot_y: float, embed: float = 0.04) -> float:
	if sampler == null:
		return -embed
	var root_b := Basis(Vector3.UP, yaw)
	var p0: Vector3 = anchor_world + root_b * Vector3(local_xz.x, 0.0, local_xz.y)
	var min_y: float = sampler.get_height(p0.x, p0.z)
	if half_span > 0.05:
		var dir := root_b * (Basis(Vector3.UP, obj_rot_y) * Vector3(half_span, 0.0, 0.0))
		min_y = minf(min_y, sampler.get_height(p0.x + dir.x, p0.z + dir.z))
		min_y = minf(min_y, sampler.get_height(p0.x - dir.x, p0.z - dir.z))
	return (min_y - anchor_world.y) - embed


static func build(root: Node3D, site: Dictionary, sampler: TerrainSampler, anchor_world: Vector3, assets: CascadeAssetBank, flickers: Array) -> void:
	var sid: int = int(site["id"])
	var yaw: float = float(site.get("yaw", 0.0))
	var sub: String = String(site.get("subtype", "jersey_chicane"))

	if sub == "fallen_pole":
		var ty: float = _ground_offset(sampler, anchor_world, yaw, Vector2(0.0, 0.0), 1.4, 1.45, 0.04)
		AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "dead_tree_trunk/dead_tree_trunk.gltf", root, "BarricadeFallenTree", Vector3(0.0, ty + 0.12, 0.0), Vector3(0.05, 1.45, 0.06), Vector3.ONE * 1.45)
		var dy: float = _ground_offset(sampler, anchor_world, yaw, Vector2(2.4, 1.2), 0.3, 0.0, 0.03)
		AssetPlacement.place_gltf(AssetPlacement.PROPS_BASE + "Barrel_01/Barrel_01.gltf", root, "BarricadeDrum", Vector3(2.4, dy, 1.2), Vector3.ZERO, Vector3.ONE * 1.1)
	elif sub == "smashed_gate":
		var ya: float = _ground_offset(sampler, anchor_world, yaw, Vector2(-1.8, 0.0), 0.80, 0.25, 0.05)
		var yb: float = _ground_offset(sampler, anchor_world, yaw, Vector2(2.1, 0.6), 0.80, -0.45, 0.05)
		var ys: float = _ground_offset(sampler, anchor_world, yaw, Vector2(3.4, 1.4), 0.55, -0.4, 0.05)
		AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "concrete_road_barrier/concrete_road_barrier.gltf", root, "SmashedBarrierA", Vector3(-1.8, ya, 0.0), Vector3(0.08, 0.25, -0.12), Vector3.ONE)
		AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "concrete_road_barrier_02/concrete_road_barrier_02.gltf", root, "SmashedBarrierB", Vector3(2.1, yb, 0.6), Vector3(-0.06, -0.45, 0.15), Vector3.ONE)
		StructuralDetails.place_hd_trail_sign(root, "BarricadeSign", Vector3(3.4, ys, 1.4), -0.4, assets)
	else:
		var yl: float = _ground_offset(sampler, anchor_world, yaw, Vector2(-1.8, -0.8), 0.80, 0.22, 0.05)
		var yr: float = _ground_offset(sampler, anchor_world, yaw, Vector2(1.8, 0.9), 0.80, -0.28, 0.05)
		var ys: float = _ground_offset(sampler, anchor_world, yaw, Vector2(3.2, 1.6), 0.55, -0.35, 0.05)
		AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "concrete_road_barrier/concrete_road_barrier.gltf", root, "BarJerseyL", Vector3(-1.8, yl, -0.8), Vector3(0.0, 0.22, 0.0), Vector3.ONE)
		AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "concrete_road_barrier_02/concrete_road_barrier_02.gltf", root, "BarJerseyR", Vector3(1.8, yr, 0.9), Vector3(0.0, -0.28, 0.0), Vector3.ONE)
		StructuralDetails.place_hd_trail_sign(root, "BarDetourSign", Vector3(3.2, ys, 1.6), -0.35, assets)

	var warn := OmniLight3D.new()
	warn.position = Vector3(0.0, _ground_offset(sampler, anchor_world, yaw, Vector2.ZERO, 0.0, 0.0, 0.0) + 0.55, 0.0)
	warn.light_color = Color(1.0, 0.22, 0.08) if (sid % 2 == 0) else Color(1.0, 0.56, 0.12)
	warn.light_energy = 1.9
	warn.omni_range = 8.0
	warn.shadow_enabled = false
	root.add_child(warn)
	flickers.append({"light": warn, "base": 1.9, "speed": 5.2, "phase": float(sid)})
	var bar_kinds: Array[String] = ["flare", "battery", "ration"]
	var bar_pick: String = bar_kinds[sid % bar_kinds.size()]
	var yc: float = _ground_offset(sampler, anchor_world, yaw, Vector2(2.2, -1.3), 0.35, 0.45, 0.03)
	var yg: float = _ground_offset(sampler, anchor_world, yaw, Vector2(-2.4, 1.5), 0.35, 0.0, 0.03)
	AssetPlacement.place_gltf(AssetPlacement.PROPS_HD_BASE + "plastic_crate_02/plastic_crate_02.gltf", root, "BarricadeSupply", Vector3(2.2, yc, -1.3), Vector3(0.0, 0.45, 0.0), Vector3.ONE * 0.9, 0)
	LandmarkCollision.tag_interactable(root, Vector3(2.2, yc + 0.22, -1.3), Vector3(0.75, 0.50, 0.65), "pickup", "Salvage Barricade Supplies", {"pickup_id": "bar_loot_%d" % sid, "loot_kind": bar_pick})
	ClothingCacheBuilder.spawn_clothing_cache(root, Vector3(-2.4, yg, 1.5), "bar_gear_%d" % sid, LandmarkLootTables.pick_gear(LandmarkLootTables.ALPINE_GEAR_POOL, sid * 8 + 3), assets, 0.9)
