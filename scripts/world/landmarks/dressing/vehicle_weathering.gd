class_name VehicleWeathering
extends RefCounted

## Applies wet rain-clearcoat, procedural grime/mud breakup, and weathered military OD-green
## paint so night headlights, red flares, and amber strobes streak realistically across wet steel.

static var _grime_noise_norm: NoiseTexture2D = null
static var _grime_noise_rough: NoiseTexture2D = null


static func _ensure_grime_maps() -> void:
	if _grime_noise_norm != null:
		return
	var fn := FastNoiseLite.new()
	fn.seed = 404
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.065
	fn.fractal_octaves = 4
	_grime_noise_norm = NoiseTexture2D.new()
	_grime_noise_norm.width = 256
	_grime_noise_norm.height = 256
	_grime_noise_norm.seamless = true
	_grime_noise_norm.as_normal_map = true
	_grime_noise_norm.bump_strength = 1.6
	_grime_noise_norm.noise = fn

	var fn2 := FastNoiseLite.new()
	fn2.seed = 909
	fn2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn2.frequency = 0.045
	fn2.fractal_octaves = 3
	_grime_noise_rough = NoiseTexture2D.new()
	_grime_noise_rough.width = 256
	_grime_noise_rough.height = 256
	_grime_noise_rough.seamless = true
	_grime_noise_rough.noise = fn2


static func weather_vehicle(n: Node, tint: Color, min_rough: float) -> void:
	_ensure_grime_maps()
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
					m2.metallic = maxf(m2.metallic, 0.14)
					m2.clearcoat_enabled = true
					m2.clearcoat = 0.72
					m2.clearcoat_roughness = 0.12
					mi.set_surface_override_material(s, m2)


static func paint_military_transport(n: Node) -> void:
	_ensure_grime_maps()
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
						# Readable rain-soaked OD military green with subtle specular breakup & triplanar rain film
						m2.albedo_color = Color(0.28, 0.34, 0.23, 1.0)
						m2.roughness = 0.40
						m2.roughness_texture = _grime_noise_rough
						m2.metallic = 0.28
						m2.normal_enabled = true
						m2.normal_texture = _grime_noise_norm
						m2.normal_scale = 0.22
						m2.uv1_triplanar = true
						m2.uv1_scale = Vector3(1.6, 1.6, 1.6)
						m2.clearcoat_enabled = true
						m2.clearcoat = 0.90
						m2.clearcoat_roughness = 0.09
					elif mn == "chrome" or mn == "wheelcap" or mn == "steel":
						m2.albedo_color = Color(0.28, 0.30, 0.29, 1.0)
						m2.roughness = 0.28
						m2.metallic = 0.78
						m2.clearcoat_enabled = true
						m2.clearcoat = 0.65
						m2.clearcoat_roughness = 0.10
					elif mn == "interior" or mn == "seat" or mn == "liner" or mn == "skirt":
						m2.albedo_color = Color(0.14, 0.15, 0.13, 1.0)
						m2.roughness = 0.78
						m2.metallic = 0.06
					elif mn == "plate":
						m2.albedo_color = Color(0.22, 0.24, 0.19, 1.0)
						m2.roughness = 0.50
						m2.clearcoat_enabled = true
						m2.clearcoat = 0.55
						m2.clearcoat_roughness = 0.14
					elif mn == "glass":
						m2.albedo_color = Color(0.60, 0.68, 0.72, 0.24)
						m2.roughness = 0.06
						m2.metallic = 0.12
						m2.clearcoat_enabled = true
						m2.clearcoat = 1.0
						m2.clearcoat_roughness = 0.04
						m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					elif mn == "rubber":
						m2.albedo_color = Color(0.06, 0.06, 0.06, 1.0)
						m2.roughness = 0.52
						m2.clearcoat_enabled = true
						m2.clearcoat = 0.48
						m2.clearcoat_roughness = 0.20
					mi.set_surface_override_material(s, m2)
