class_name LandmarkPrimitives
extends RefCounted

# Shared low-level geometry, collision, interactable tagging, and scene-cache helpers
# used by CascadeLandmarks and LandmarkVignettes.

static var _scene_cache: Dictionary = {}
static var _aabb_cache: Dictionary = {}


static func load_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	var ps: PackedScene = ResourceLoader.load(path) as PackedScene
	if ps != null:
		_scene_cache[path] = ps
	return ps


static func compute_node_local_aabb(root_node: Node3D) -> AABB:
	var first: bool = true
	var min_v := Vector3.ZERO
	var max_v := Vector3.ZERO
	var stack: Array = [[root_node, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var pair: Array = stack.pop_back()
		var n: Node = pair[0]
		var xf: Transform3D = pair[1]
		if n is Node3D and n != root_node:
			xf = xf * (n as Node3D).transform
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				var bb: AABB = mi.mesh.get_aabb()
				for i in range(8):
					var c: Vector3 = xf * bb.get_endpoint(i)
					if first:
						min_v = c
						max_v = c
						first = false
					else:
						min_v = min_v.min(c)
						max_v = max_v.max(c)
		for ch in n.get_children():
			stack.append([ch, xf])
	if first:
		return AABB()
	return AABB(min_v, max_v - min_v)


static func attach_node_bounds_col(parent: Node3D, target: Node3D, cache_key: String = "", pad: float = 0.0) -> StaticBody3D:
	var bb: AABB
	if cache_key != "" and _aabb_cache.has(cache_key):
		bb = _aabb_cache[cache_key]
	else:
		bb = compute_node_local_aabb(target)
		if cache_key != "":
			_aabb_cache[cache_key] = bb
	if bb.size.x < 0.05 or bb.size.y < 0.05 or bb.size.z < 0.05:
		return null
	var sc_abs: Vector3 = target.scale.abs()
	var sb := StaticBody3D.new()
	sb.name = target.name + "_Col"
	sb.position = target.position
	sb.rotation = target.rotation
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(
		maxf(0.08, bb.size.x * sc_abs.x + pad),
		maxf(0.08, bb.size.y * sc_abs.y + pad),
		maxf(0.08, bb.size.z * sc_abs.z + pad)
	)
	cs.shape = bs
	var ctr: Vector3 = bb.get_center()
	cs.position = Vector3(ctr.x * target.scale.x, ctr.y * target.scale.y, ctr.z * target.scale.z)
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


static func tag_interactable(parent: Node3D, pos: Vector3, size: Vector3, itype: String, ilabel: String, extra: Dictionary = {}) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	# Keep ground pickups, notes, corpses, and carcasses off layer 1 so they never snag player movement or camera spring arms
	if itype == "pickup" or itype == "body_inspect" or itype == "field_note" or itype == "carcass_inspect":
		sb.collision_layer = 4
		sb.collision_mask = 0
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
