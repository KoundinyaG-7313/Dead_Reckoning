class_name LandmarkPrimitives
extends RefCounted

# Shared low-level geometry, collision, interactable tagging, and scene-cache helpers
# used by CascadeLandmarks and LandmarkVignettes.

static var _scene_cache: Dictionary = {}


static func load_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	var ps: PackedScene = ResourceLoader.load(path) as PackedScene
	if ps != null:
		_scene_cache[path] = ps
	return ps


static func tag_interactable(parent: Node3D, pos: Vector3, size: Vector3, itype: String, ilabel: String, extra: Dictionary = {}) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.set_meta("interact_type", itype)
	sb.set_meta("interact_label", ilabel)
	for k in extra.keys():
		sb.set_meta(k, extra[k])
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


static func make_box(size: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	return mi


static func make_cyl(radius: float, height: float, mat: Material) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 8
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	return mi


static func add_box_col(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := make_box(size, mat)
	mi.position = pos
	parent.add_child(mi)
	attach_box_col(parent, pos, size, Vector3.ZERO)


static func attach_box_col(parent: Node3D, pos: Vector3, size: Vector3, rot: Vector3) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	cs.rotation = rot
	sb.add_child(cs)
	parent.add_child(sb)


static func add_strut(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	var diff: Vector3 = b - a
	var length: float = diff.length()
	if length < 0.001:
		return
	var mi := make_cyl(radius, length, mat)
	mi.position = (a + b) * 0.5
	var up: Vector3 = diff / length
	var ref: Vector3 = Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT
	var right: Vector3 = ref.cross(up).normalized()
	var fwd: Vector3 = right.cross(up).normalized()
	mi.transform.basis = Basis(right, up, fwd)
	parent.add_child(mi)


static func add_catenary(parent: Node3D, a: Vector3, b: Vector3, sag: float, segments: int, mat: Material) -> void:
	var prev: Vector3 = a
	for i in range(1, segments + 1):
		var t: float = float(i) / float(segments)
		var p: Vector3 = a.lerp(b, t)
		p.y -= 4.0 * sag * t * (1.0 - t)
		add_strut(parent, prev, p, 0.016, mat)
		prev = p


static func local_ground_y(site: Dictionary, anchor_world: Vector3, sampler: TerrainSampler, local_xz: Vector2) -> float:
	var yaw: float = float(site.get("yaw", 0.0))
	var w_off: Vector3 = Basis(Vector3.UP, yaw) * Vector3(local_xz.x, 0.0, local_xz.y)
	var wx: float = float(site["pos"].x) + w_off.x
	var wz: float = float(site["pos"].z) + w_off.z
	return sampler.get_height(wx, wz) - anchor_world.y


static func find_direct_child_containing(root: Node3D, grand_name: String) -> Node3D:
	for ch in root.get_children():
		if ch is Node3D and ch.get_node_or_null(grand_name) != null:
			return ch as Node3D
	return null
