class_name VegetationDressing
extends RefCounted

# Deterministic undergrowth feathering along highway shoulders and clearing perimeters.


static func dress_highway_shoulders(root: Node3D, seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var flora: Array[String] = [
		AssetPlacement.FOREST_BASE + "fern_02/fern_02.gltf",
		AssetPlacement.FOREST_BASE + "grass_medium_01/grass_medium_01.gltf",
		AssetPlacement.FOREST_BASE + "grass_medium_02/grass_medium_02.gltf",
		AssetPlacement.FOREST_BASE + "shrub_01/shrub_01.gltf",
		AssetPlacement.FOREST_BASE + "shrub_03/shrub_03.gltf",
		AssetPlacement.FOREST_BASE + "bark_debris_01/bark_debris_01.gltf",
		AssetPlacement.FOREST_BASE + "moss_01/moss_01.gltf",
	]
	for i in range(44):
		var sx: float = -1.0 if (i % 2 == 0) else 1.0
		var px: float = sx * rng.randf_range(6.1, 13.5)
		var pz: float = rng.randf_range(-16.0, 16.0)
		var path: String = flora[rng.randi_range(0, flora.size() - 1)]
		var sc: float = rng.randf_range(0.85, 1.55)
		AssetPlacement.place_gltf(path, root, "HwyFlora_%d" % i, Vector3(px, -0.04, pz), Vector3(0.0, rng.randf_range(0.0, TAU), 0.0), Vector3.ONE * sc)


static func dress_clearing_perimeter(root: Node3D, inner_r: float, outer_r: float, count: int, seed_val: int, keep_front_path: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var flora: Array[String] = [
		AssetPlacement.FOREST_BASE + "fern_02/fern_02.gltf",
		AssetPlacement.FOREST_BASE + "grass_medium_01/grass_medium_01.gltf",
		AssetPlacement.FOREST_BASE + "grass_medium_02/grass_medium_02.gltf",
		AssetPlacement.FOREST_BASE + "shrub_01/shrub_01.gltf",
		AssetPlacement.FOREST_BASE + "shrub_03/shrub_03.gltf",
		AssetPlacement.FOREST_BASE + "moss_01/moss_01.gltf",
		AssetPlacement.FOREST_BASE + "bark_debris_01/bark_debris_01.gltf",
	]
	for i in range(count):
		var ang: float = rng.randf_range(0.0, TAU)
		var r: float = rng.randf_range(inner_r, outer_r)
		var px: float = cos(ang) * r
		var pz: float = sin(ang) * r
		if keep_front_path and absf(px) < 2.2 and pz > 1.8 and pz < 9.5:
			continue
		var path: String = flora[rng.randi_range(0, flora.size() - 1)]
		var sc: float = rng.randf_range(0.85, 1.55)
		AssetPlacement.place_gltf(path, root, "PermFlora_%d" % i, Vector3(px, -0.05, pz), Vector3(0.0, rng.randf_range(0.0, TAU), 0.0), Vector3.ONE * sc)
