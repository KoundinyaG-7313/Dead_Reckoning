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


static func paint_military_transport(n: Node) -> void:
	for c in n.get_children():
		paint_military_transport(c)
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			if mi.mesh == null:
				continue
			for s in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(s)
				if mat is StandardMaterial3D:
					var m2 := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					var mn := String(m2.resource_name).to_lower()
					if mn == "paint" or mn == "stripe1" or mn == "stripe2":
						m2.albedo_texture = null
						m2.albedo_color = Color(0.14, 0.18, 0.12, 1.0)
						m2.roughness = 0.66
						m2.metallic = 0.16
						m2.clearcoat = 0.24
						m2.clearcoat_roughness = 0.28
					elif mn == "chrome" or mn == "wheelcap" or mn == "steel":
						m2.albedo_color = Color(0.11, 0.12, 0.11, 1.0)
						m2.roughness = 0.54
						m2.metallic = 0.42
					elif mn == "interior" or mn == "seat" or mn == "liner" or mn == "skirt":
						m2.albedo_color = Color(0.10, 0.11, 0.09, 1.0)
						m2.roughness = 0.84
						m2.metallic = 0.04
					elif mn == "plate":
						m2.albedo_color = Color(0.16, 0.18, 0.14, 1.0)
						m2.roughness = 0.65
					elif mn == "glass":
						m2.albedo_color = Color(0.65, 0.72, 0.74, 0.22)
						m2.roughness = 0.12
						m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					elif mn == "rubber":
						m2.albedo_color = Color(0.06, 0.06, 0.06, 1.0)
						m2.roughness = 0.82
					mi.set_surface_override_material(s, m2)
