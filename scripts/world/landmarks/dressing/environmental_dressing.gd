class_name EnvironmentalDressing
extends RefCounted

# Shared facade entrypoints for highway/clearing vegetation, lanterns, and vehicle weathering.


static func dress_highway_shoulders(root: Node3D, seed_val: int) -> void:
	VegetationDressing.dress_highway_shoulders(root, seed_val)


static func dress_clearing_perimeter(root: Node3D, inner_r: float, outer_r: float, count: int, seed_val: int, keep_front_path: bool) -> void:
	VegetationDressing.dress_clearing_perimeter(root, inner_r, outer_r, count, seed_val, keep_front_path)


static func dress_structure_skirt(root: Node3D, half_extents_xz: Vector2, seed_val: int, puddle_count: int = 2) -> void:
	VegetationDressing.dress_structure_skirt(root, half_extents_xz, seed_val, puddle_count)


static func attach_swaying_lantern(parent: Node3D, hook_pos: Vector3, assets: CascadeAssetBank, swaying: Array, flickers: Array, col: Color, energy: float) -> void:
	LanternDressing.attach_swaying_lantern(parent, hook_pos, assets, swaying, flickers, col, energy)


static func weather_vehicle(n: Node, tint: Color, min_rough: float) -> void:
	VehicleWeathering.weather_vehicle(n, tint, min_rough)
