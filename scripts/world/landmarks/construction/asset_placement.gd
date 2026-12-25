class_name AssetPlacement
extends RefCounted

# Cached glTF/Kenney scene instantiation and shared asset root constants for landmark builders.

const PROPS_BASE: String = "res://assets/models/props/"
const PROPS_HD_BASE: String = "res://assets/models/props_hd/"
const KENNEY_BASE: String = "res://assets/models/kenney/"
const FOREST_BASE: String = "res://assets/models/forest/"


static func load_scene(path: String) -> PackedScene:
	return LandmarkPrimitives.load_scene(path)


const SOLID_GLTF_PATTERNS: Array[String] = [
	"cargo_van.glb",
	"station_wagon.glb",
	"covered_car.gltf",
	"concrete_road_barrier",
	"boulder_01.gltf",
	"dead_tree_trunk.gltf",
	"Barrel_01.gltf",
	"barrel_03.gltf",
	"wooden_crate_01",
	"wooden_crate_02",
	"wooden_military_crate",
	"plastic_crate_02",
	"portable_generator",
	"WoodenTable_01",
	"WoodenChair_01",
	"wooden_bookshelf_worn",
	"wooden_picnic_table",
	"painted_wooden_bench",
	"barrel_stove",
	"vintage_day_bed",
	"stone_fire_pit",
	"old_military_compressor",
	"worn_metal_rack",
	"steel_frame_shelves_01",
	"tool_cart",
	"propane_tank",
	"old_tyre",
	"hand_truck",
	"portable_welding_cart",
	"old_drill_press",
	"utility_box_01",
	"utility_box_02",
	"lighting_tower.glb",
	"street_lamp_02",
	"wooden_ladder",
	"metal_tool_chest",
	"checkpoint_barrier.glb",
	"overhead_crane",
	"portable_searchlight",
	"power_box_01",
	"rollershutter_door",
	"rollershutter_window_01",
	"television_02",
	"metal_toolbox",
	"boombox",
	"bench_vice_01",
]


static func _should_auto_collide(path: String) -> bool:
	for pat in SOLID_GLTF_PATTERNS:
		if path.contains(pat):
			return true
	return false


static func place_gltf(path: String, parent: Node3D, node_name: String, pos: Vector3, rot: Vector3, sc: Vector3, add_col: int = -1) -> void:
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
		LanternDressing.glow_oil_lamp(n, ForestMaterials.build_emissive_material(Color(1.0, 0.54, 0.14), 2.2))
	parent.add_child(n)
	if add_col == 1 or (add_col == -1 and _should_auto_collide(path)):
		var sb: StaticBody3D = LandmarkCollision.attach_node_bounds_col(parent, n, path)
		if sb != null:
			_tag_surface_metadata(sb, path, n.name, add_col == -1)
	elif path.contains("vintage_oil_lamp") or path.contains("security_light"):
		var lsb := StaticBody3D.new()
		lsb.name = n.name + "_GlassCol"
		lsb.position = pos + Vector3(0.0, 0.16, 0.0)
		lsb.set_meta("surface_type", "glass")
		lsb.set_meta("destructible_glass", true)
		lsb.set_meta("linked_glass_name", n.name)
		var lcs := CollisionShape3D.new()
		var lbs := BoxShape3D.new(); lbs.size = Vector3(0.24, 0.30, 0.24)
		lcs.shape = lbs
		lsb.add_child(lcs)
		parent.add_child(lsb)


static func _tag_surface_metadata(sb: StaticBody3D, path: String, visual_name: String, allow_destruct: bool) -> void:
	var low := path.to_lower()
	sb.set_meta("linked_visual", visual_name)
	if low.contains("propane_tank"):
		sb.set_meta("surface_type", "steel")
		if allow_destruct:
			sb.set_meta("explosive_propane", true)
	elif low.contains("wooden_crate_01") or low.contains("wooden_crate_02"):
		sb.set_meta("surface_type", "wood")
		if allow_destruct:
			sb.set_meta("destructible_crate", true)
	elif low.contains("barrel_01") or low.contains("barrel_03") or low.contains("cargo_van") or low.contains("station_wagon") or low.contains("covered_car") or low.contains("generator") or low.contains("compressor") or low.contains("power_box") or low.contains("toolbox") or low.contains("tool_chest") or low.contains("tool_cart") or low.contains("rack") or low.contains("shelves") or low.contains("welding") or low.contains("drill") or low.contains("roller") or low.contains("lighting_tower") or low.contains("street_lamp") or low.contains("checkpoint_barrier") or low.contains("overhead_crane") or low.contains("boombox") or low.contains("bench_vice") or low.contains("barrel_stove"):
		sb.set_meta("surface_type", "steel")
	elif low.contains("concrete_road_barrier") or low.contains("boulder_01") or low.contains("stone_fire_pit"):
		sb.set_meta("surface_type", "concrete")
	elif low.contains("wood") or low.contains("dead_tree_trunk") or low.contains("ladder"):
		sb.set_meta("surface_type", "wood")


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
