class_name AudioSurfaceDetector
extends RefCounted

# Resolves footstep surface tags from 3D collider hierarchies, road corridors,
# river channels, snowpack, and BiomeRegistry surface metadata.


static func detect_surface_tag(
	player: ThirdPersonPlayer,
	sampler: TerrainSampler,
	origin: FloatingOrigin,
	clock: WorldClockWeather
) -> String:
	if player == null or not is_instance_valid(player):
		return "forest"
	var space := player.get_world_3d().direct_space_state if player.get_world_3d() != null else null
	if space != null:
		var from_p: Vector3 = player.global_position + Vector3(0.0, 0.35, 0.0)
		var to_p: Vector3 = player.global_position + Vector3(0.0, -0.45, 0.0)
		var q := PhysicsRayQueryParameters3D.create(from_p, to_p)
		q.exclude = [player.get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var col_obj: Node = hit.get("collider") as Node
			var tag_from_col: String = infer_from_node_hierarchy(col_obj)
			if not tag_from_col.is_empty():
				return tag_from_col

	if clock != null and clock.snow_cover >= 0.42:
		return "snow"
	if sampler == null or origin == null:
		return "forest"

	var wp: Vector3 = origin.local_to_world(player.global_position)
	var sample := TerrainSampleData.from_dict(sampler.sample_point(wp.x, wp.z))
	if sample.is_on_road():
		return "asphalt" if sample.road_kind == WorldBlueprint.RouteKind.HIGHWAY_PAVED else "gravel"
	if sample.is_in_river():
		return "water"
	return String(BiomeRegistry.get_spec(sample.biome_id).get("surface_tag", "forest"))


static func infer_from_node_hierarchy(n: Node) -> String:
	var cur: Node = n
	var depth: int = 0
	while cur != null and depth < 4:
		var nm: String = cur.name.to_lower()
		if nm.contains("terrain") or nm.contains("chunk"):
			return ""
		if nm.contains("wood") or nm.contains("plank") or nm.contains("cabin") or nm.contains("deck") or nm.contains("bridge") or nm.contains("porch") or nm.contains("shed") or nm.contains("outpost"):
			return "wood"
		if nm.contains("metal") or nm.contains("tower") or nm.contains("van") or nm.contains("wagon") or nm.contains("vehicle") or nm.contains("truck") or nm.contains("rail") or nm.contains("bunker") or nm.contains("roof"):
			return "metal"
		if nm.contains("concrete") or nm.contains("barrier") or nm.contains("asphalt") or nm.contains("slab"):
			return "asphalt"
		cur = cur.get_parent()
		depth += 1
	return ""
