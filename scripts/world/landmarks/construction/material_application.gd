class_name MaterialApplication
extends RefCounted

# Shared subtree material darkening and mapped/fallback material overrides for landmark props.


static func darken_subtree(n: Node, factor: float) -> void:
	for c in n.get_children():
		darken_subtree(c, factor)
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var src: Material = mi.get_active_material(s)
				if src != null:
					mi.set_surface_override_material(s, ForestMaterials.darken_material_for_night(src, factor, false))


static func apply_mapped_mat(n: Node, mat_map: Dictionary) -> void:
	for c in n.get_children():
		apply_mapped_mat(c, mat_map)
		if c is MeshInstance3D:
			var mi: MeshInstance3D = c as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var sname: String = mi.mesh.surface_get_name(s)
					if mat_map.has(sname):
						mi.set_surface_override_material(s, mat_map[sname])


static func apply_fallback_mat(n: Node, mat: Material) -> void:
	for c in n.get_children():
		apply_fallback_mat(c, mat)
		if c is MeshInstance3D:
			var mi: MeshInstance3D = c as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					mi.set_surface_override_material(s, mat)
