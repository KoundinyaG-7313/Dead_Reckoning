class_name LandmarkGeometry
extends RefCounted

# Shared geometry primitives (boxes, cylinders, struts, catenaries) for landmark builders.


static func make_box(size: Vector3, mat: Material) -> MeshInstance3D:
	return LandmarkPrimitives.make_box(size, mat)


static func make_cyl(radius: float, height: float, mat: Material) -> MeshInstance3D:
	return LandmarkPrimitives.make_cyl(radius, height, mat)


static func add_strut(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	LandmarkPrimitives.add_strut(parent, a, b, radius, mat)


static func add_catenary(parent: Node3D, a: Vector3, b: Vector3, sag: float, segments: int, mat: Material) -> void:
	LandmarkPrimitives.add_catenary(parent, a, b, sag, segments, mat)


static func local_ground_y(site: Dictionary, anchor_world: Vector3, sampler: TerrainSampler, local_xz: Vector2) -> float:
	return LandmarkPrimitives.local_ground_y(site, anchor_world, sampler, local_xz)
