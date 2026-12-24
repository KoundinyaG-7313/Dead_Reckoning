class_name VehicleWeathering
extends RefCounted

# Applies subtle wet-clearcoat, minimum roughness, and tint weathering to vehicle glTF hierarchies.


static func weather_vehicle(n: Node, tint: Color, min_rough: float) -> void:
	for c in n.get_children():
		weather_vehicle(c, tint, min_rough)
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			if mi.mesh == null:
				continue
			for s in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(s)
				if mat is StandardMaterial3D:
					var m2 := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					if m2.albedo_color.get_luminance() > 0.35:
						m2.albedo_color = m2.albedo_color * tint
					m2.roughness = maxf(m2.roughness, min_rough)
					m2.metallic = maxf(m2.metallic, 0.10)
					m2.clearcoat = 0.36
					m2.clearcoat_roughness = 0.20
					mi.set_surface_override_material(s, m2)
