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
