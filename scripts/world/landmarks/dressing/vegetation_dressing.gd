class_name VegetationDressing
extends RefCounted

# Deterministic undergrowth feathering along highway shoulders and clearing perimeters.
# Uses individual pivot-normalized sub-meshes from CascadeAssetBank instead of raw
# multi-specimen glTF showcase rows (grass_medium_01.gltf spans a 5.4 m straight line).

static var _bank_ref: CascadeAssetBank = null


static func _get_flora_pool(keys: Array[String]) -> Array[Mesh]:
	if _bank_ref == null:
		_bank_ref = CascadeAssetBank.new()
		_bank_ref.ensure_loaded()
	var pool: Array[Mesh] = []
	for k in keys:
		for m in _bank_ref.get_variants(k):
			if m != null:
				pool.append(m)
	return pool


static func dress_highway_shoulders(root: Node3D, seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var pool: Array[Mesh] = _get_flora_pool(["fern", "grass", "low_shrub", "moss", "branch"])
	if pool.is_empty():
		return
	for i in range(64):
		var sx: float = -1.0 if (i % 2 == 0) else 1.0
		var px: float = sx * rng.randf_range(6.0, 14.5)
		var pz: float = rng.randf_range(-17.0, 17.0)
		var mi := MeshInstance3D.new()
		mi.name = "HwyFlora_%d" % i
		mi.mesh = pool[rng.randi_range(0, pool.size() - 1)]
		mi.position = Vector3(px, -0.04, pz)
		mi.rotation = Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(0.0, TAU), rng.randf_range(-0.08, 0.08))
		var sc: float = rng.randf_range(0.85, 1.65)
		mi.scale = Vector3.ONE * sc
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


static func dress_clearing_perimeter(root: Node3D, inner_r: float, outer_r: float, count: int, seed_val: int, keep_front_path: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var pool: Array[Mesh] = _get_flora_pool(["fern", "grass", "low_shrub", "moss", "branch"])
	if pool.is_empty():
		return
	var placed: int = 0
	var attempts: int = 0
	var target_total: int = count * 3
	while placed < target_total and attempts < target_total * 3:
		attempts += 1
		var ang: float = rng.randf_range(0.0, TAU)
		var ring_t: float = rng.randf()
		var r: float = rng.randf_range(inner_r, outer_r) if ring_t < 0.55 else rng.randf_range(outer_r * 0.75, outer_r + 12.0)
		var px: float = cos(ang) * r
		var pz: float = sin(ang) * r
		if keep_front_path and absf(px) < 2.2 and pz > 1.8 and pz < 10.5:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "PermFlora_%d" % placed
		mi.mesh = pool[rng.randi_range(0, pool.size() - 1)]
		mi.position = Vector3(px, -0.05, pz)
		mi.rotation = Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(0.0, TAU), rng.randf_range(-0.08, 0.08))
		mi.scale = Vector3.ONE * rng.randf_range(0.90, 1.95)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		placed += 1


static var _puddle_mat: StandardMaterial3D = null


static func dress_structure_skirt(root: Node3D, half_extents_xz: Vector2, seed_val: int, puddle_count: int = 2) -> void:
	# Grounds concrete slabs, walls, and posts with hugging moss/fern/branch tufts & rain puddles.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var pool: Array[Mesh] = _get_flora_pool(["fern", "grass", "moss", "branch"])
	if not pool.is_empty():
		var count: int = 64
		for i in range(count):
			var edge: int = i % 4
			var px: float = 0.0
			var pz: float = 0.0
			if edge == 0:
				px = rng.randf_range(-half_extents_xz.x - 0.6, half_extents_xz.x + 0.6); pz = half_extents_xz.y + rng.randf_range(-0.18, 1.95)
			elif edge == 1:
				px = rng.randf_range(-half_extents_xz.x - 0.6, half_extents_xz.x + 0.6); pz = -half_extents_xz.y - rng.randf_range(-0.18, 1.95)
			elif edge == 2:
				px = half_extents_xz.x + rng.randf_range(-0.18, 1.95); pz = rng.randf_range(-half_extents_xz.y - 0.6, half_extents_xz.y + 0.6)
			else:
				px = -half_extents_xz.x - rng.randf_range(-0.18, 1.95); pz = rng.randf_range(-half_extents_xz.y - 0.6, half_extents_xz.y + 0.6)
			var mi := MeshInstance3D.new()
			mi.name = "SkirtFlora_%d" % i
			mi.mesh = pool[rng.randi_range(0, pool.size() - 1)]
			mi.position = Vector3(px, 0.02, pz)
			mi.rotation = Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(0.0, TAU), rng.randf_range(-0.08, 0.08))
			mi.scale = Vector3.ONE * rng.randf_range(1.10, 2.20)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)

	if puddle_count > 0:
		if _puddle_mat == null:
			var pg := Gradient.new()
			pg.offsets = PackedFloat32Array([0.0, 0.58, 0.86, 1.0])
			pg.colors = PackedColorArray([Color(0.06, 0.08, 0.09, 0.54), Color(0.07, 0.09, 0.10, 0.42), Color(0.07, 0.08, 0.08, 0.14), Color(0.07, 0.08, 0.08, 0.0)])
			var pt := GradientTexture2D.new()
			pt.gradient = pg; pt.fill = GradientTexture2D.FILL_RADIAL
			pt.fill_from = Vector2(0.5, 0.5); pt.fill_to = Vector2(1.0, 0.5); pt.width = 64; pt.height = 64
			_puddle_mat = StandardMaterial3D.new()
			_puddle_mat.albedo_texture = pt
			_puddle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_puddle_mat.roughness = 0.035
			_puddle_mat.metallic = 0.18
			_puddle_mat.metallic_specular = 0.92
			_puddle_mat.clearcoat_enabled = true
			_puddle_mat.clearcoat = 1.0
			_puddle_mat.clearcoat_roughness = 0.02
		for pi in range(puddle_count):
			var pmi := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(rng.randf_range(2.2, 4.4), rng.randf_range(1.6, 3.2))
			pmi.mesh = qm
			pmi.material_override = _puddle_mat
			pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pmi.rotation = Vector3(-PI * 0.5, rng.randf_range(0.0, TAU), 0.0)
			pmi.position = Vector3(rng.randf_range(-half_extents_xz.x * 0.72, half_extents_xz.x * 0.72), 0.18, rng.randf_range(-half_extents_xz.y * 0.72, half_extents_xz.y * 0.72))
			root.add_child(pmi)
