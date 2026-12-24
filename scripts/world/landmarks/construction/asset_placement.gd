class_name AssetPlacement
extends RefCounted

# Cached glTF/Kenney scene instantiation and shared asset root constants for landmark builders.

const PROPS_BASE: String = "res://assets/models/props/"
const PROPS_HD_BASE: String = "res://assets/models/props_hd/"
const KENNEY_BASE: String = "res://assets/models/kenney/"
const FOREST_BASE: String = "res://assets/models/forest/"


static func load_scene(path: String) -> PackedScene:
	return LandmarkPrimitives.load_scene(path)


static func place_gltf(path: String, parent: Node3D, node_name: String, pos: Vector3, rot: Vector3, sc: Vector3) -> void:
	var ps: PackedScene = load_scene(path)
	if ps == null:
		return
	var n: Node3D = ps.instantiate() as Node3D
	n.name = node_name
	n.position = pos
	n.rotation = rot
	n.scale = sc
	if path.contains("Barrel_01") or path.contains("barrel_03") or path.contains("Wooden") or path.contains("wooden_bookshelf") or path.contains("wooden_crate") or path.contains("wooden_picnic") or path.contains("wooden_lantern") or path.contains("painted_wooden"):
		MaterialApplication.darken_subtree(n, 0.54)
	if path.contains("vintage_oil_lamp"):
		LanternDressing.glow_oil_lamp(n, ForestMaterials.build_emissive_material(Color(1.0, 0.58, 0.16), 7.5))
	parent.add_child(n)


static func place_kenney(path: String, parent: Node3D, node_name: String, pos: Vector3, rot: Vector3, sc: Vector3, fallback_mat: Material) -> void:
	var ps: PackedScene = load_scene(path)
	if ps == null:
		return
	var n: Node3D = ps.instantiate() as Node3D
	n.name = node_name
	n.position = pos
	n.rotation = rot
	n.scale = sc
	MaterialApplication.apply_fallback_mat(n, fallback_mat)
	parent.add_child(n)


static func place_kenney_mapped(path: String, parent: Node3D, node_name: String, pos: Vector3, rot: Vector3, sc: Vector3, mat_map: Dictionary) -> void:
	var ps: PackedScene = load_scene(path)
	if ps == null:
		return
	var n: Node3D = ps.instantiate() as Node3D
	n.name = node_name
	n.position = pos
	n.rotation = rot
	n.scale = sc
	MaterialApplication.apply_mapped_mat(n, mat_map)
	parent.add_child(n)
