class_name VehicleWeathering
extends RefCounted

## Applies 2K Poly Haven PBR metal/canvas/grime maps, wet rain-clearcoat, emissive lamps,
## weathered HAMMER-1 stencils, and glowing cab instrument clusters to vehicle glTF hierarchies.

static var _grime_noise_norm: NoiseTexture2D = null
static var _grime_noise_rough: NoiseTexture2D = null
static var _metal_diff: Texture2D = null
static var _metal_norm: Texture2D = null
static var _metal_rough: Texture2D = null
static var _metal_ao: Texture2D = null
static var _rust_norm: Texture2D = null
static var _rust_rough: Texture2D = null
static var _linen_diff: Texture2D = null
static var _linen_norm: Texture2D = null
static var _linen_rough: Texture2D = null
static var _maps_loaded: bool = false


static func _ensure_grime_maps() -> void:
	if _maps_loaded:
		return
	_maps_loaded = true
	var fn := FastNoiseLite.new()
	fn.seed = 404; fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.065; fn.fractal_octaves = 4
	_grime_noise_norm = NoiseTexture2D.new()
	_grime_noise_norm.width = 256; _grime_noise_norm.height = 256
	_grime_noise_norm.seamless = true; _grime_noise_norm.as_normal_map = true
	_grime_noise_norm.bump_strength = 1.8; _grime_noise_norm.noise = fn

	var fn2 := FastNoiseLite.new()
	fn2.seed = 909; fn2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn2.frequency = 0.045; fn2.fractal_octaves = 3
	_grime_noise_rough = NoiseTexture2D.new()
	_grime_noise_rough.width = 256; _grime_noise_rough.height = 256
	_grime_noise_rough.seamless = true; _grime_noise_rough.noise = fn2

	_metal_diff = ResourceLoader.load("res://assets/textures/blue_metal_plate/blue_metal_plate_Diffuse.png") as Texture2D
	_metal_norm = ResourceLoader.load("res://assets/textures/blue_metal_plate/blue_metal_plate_nor_gl.png") as Texture2D
	_metal_rough = ResourceLoader.load("res://assets/textures/blue_metal_plate/blue_metal_plate_Rough.png") as Texture2D
	_metal_ao = ResourceLoader.load("res://assets/textures/blue_metal_plate/blue_metal_plate_AO.png") as Texture2D
	_rust_norm = ResourceLoader.load("res://assets/textures/rust_coarse_01/rust_coarse_01_nor_gl.png") as Texture2D
	_rust_rough = ResourceLoader.load("res://assets/textures/rust_coarse_01/rust_coarse_01_Rough.png") as Texture2D
	_linen_diff = ResourceLoader.load("res://assets/textures/rough_linen/rough_linen_Diffuse.png") as Texture2D
	_linen_norm = ResourceLoader.load("res://assets/textures/rough_linen/rough_linen_nor_gl.png") as Texture2D
	_linen_rough = ResourceLoader.load("res://assets/textures/rough_linen/rough_linen_Rough.png") as Texture2D


static func weather_vehicle(n: Node, tint: Color, min_rough: float) -> void:
	_ensure_grime_maps()
	for c in n.get_children():
		weather_vehicle(c, tint, min_rough)
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			if mi.mesh == null: continue
			for s in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(s)
				if mat is StandardMaterial3D:
					var m2 := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					if m2.albedo_color.get_luminance() > 0.35:
						m2.albedo_color = m2.albedo_color * tint
					m2.roughness = maxf(m2.roughness, min_rough)
					m2.metallic = maxf(m2.metallic, 0.14)
					m2.clearcoat_enabled = true; m2.clearcoat = 0.72; m2.clearcoat_roughness = 0.12
					mi.set_surface_override_material(s, m2)


static func paint_military_transport(n: Node) -> void:
	_ensure_grime_maps()
	_paint_recursive(n)
	if n is Node3D:
		apply_military_decals_and_dash(n as Node3D)


static func _paint_recursive(n: Node) -> void:
	for c in n.get_children():
		_paint_recursive(c)
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			if mi.mesh == null: continue
			var node_nm := String(mi.name).to_lower()
			var is_headlamp: bool = ("headlamp projector" in node_nm) or ("swept headlamp lens" in node_nm)
			var is_taillamp: bool = ("vertical tail lamp lens" in node_nm) or ("high-level brake light" in node_nm)
			for s in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(s)
				if mat is StandardMaterial3D:
					var m2 := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					var mn := String(m2.resource_name).to_lower()
					if is_headlamp:
						m2.albedo_color = Color(1.0, 0.95, 0.82, 0.92)
						m2.emission_enabled = true; m2.emission = Color(1.0, 0.92, 0.74)
						m2.emission_energy_multiplier = 9.0; m2.roughness = 0.08
					elif is_taillamp:
						m2.albedo_color = Color(1.0, 0.14, 0.08, 0.95)
						m2.emission_enabled = true; m2.emission = Color(1.0, 0.12, 0.06)
						m2.emission_energy_multiplier = 6.5; m2.roughness = 0.10
					elif mn == "paint" or mn == "stripe1" or mn == "stripe2":
						m2.albedo_color = Color(0.24, 0.29, 0.20, 1.0)
						m2.roughness = 0.42
						m2.roughness_texture = _rust_rough if _rust_rough != null else _grime_noise_rough
						m2.metallic = 0.34
						m2.normal_enabled = true
						m2.normal_texture = _rust_norm if _rust_norm != null else _grime_noise_norm
						m2.normal_scale = 0.28
						m2.uv1_triplanar = true; m2.uv1_scale = Vector3(1.2, 1.2, 1.2)
						m2.clearcoat_enabled = true; m2.clearcoat = 0.90; m2.clearcoat_roughness = 0.10
					elif mn == "chrome" or mn == "wheelcap" or mn == "steel":
						m2.albedo_color = Color(0.32, 0.34, 0.33, 1.0)
						m2.roughness = 0.26; m2.metallic = 0.82
						m2.clearcoat_enabled = true; m2.clearcoat = 0.65; m2.clearcoat_roughness = 0.11
					elif mn == "interior" or mn == "liner" or mn == "skirt":
						# Real 2K PBR brushed gunmetal steel plate (reads scuffed and wet rather than flat cream!)
						m2.albedo_color = Color(0.24, 0.26, 0.24, 1.0)
						m2.albedo_texture = _metal_diff
						if _metal_norm != null:
							m2.normal_enabled = true; m2.normal_texture = _metal_norm; m2.normal_scale = 1.05
						if _metal_ao != null:
							m2.ao_enabled = true; m2.ao_texture = _metal_ao
						m2.roughness = 0.56
						m2.roughness_texture = _metal_rough
						m2.metallic = 0.42
						m2.metallic_specular = 0.36
						m2.clearcoat_enabled = false
						m2.uv1_triplanar = true; m2.uv1_scale = Vector3(1.5, 1.5, 1.5)
					elif mn == "seat":
						# Real 2K PBR woven canvas seat fabric (no flat grey plastic blocks!)
						m2.albedo_color = Color(0.28, 0.30, 0.25, 1.0)
						m2.albedo_texture = _linen_diff
						if _linen_norm != null:
							m2.normal_enabled = true; m2.normal_texture = _linen_norm; m2.normal_scale = 1.15
						m2.roughness = 0.92
						m2.roughness_texture = _linen_rough
						m2.metallic = 0.0
						m2.metallic_specular = 0.14
						m2.clearcoat_enabled = false
						m2.uv1_triplanar = true; m2.uv1_scale = Vector3(3.2, 3.2, 3.2)
					elif mn == "plate":
						m2.albedo_color = Color(0.24, 0.26, 0.20, 1.0)
						m2.roughness = 0.52; m2.clearcoat_enabled = true; m2.clearcoat = 0.45; m2.clearcoat_roughness = 0.16
					elif mn == "glass":
						m2.albedo_color = Color(0.60, 0.68, 0.72, 0.20)
						m2.roughness = 0.06; m2.metallic = 0.16
						m2.clearcoat_enabled = true; m2.clearcoat = 1.0; m2.clearcoat_roughness = 0.03
						m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					elif mn == "rubber":
						m2.albedo_color = Color(0.06, 0.06, 0.06, 1.0)
						m2.roughness = 0.48; m2.clearcoat_enabled = true; m2.clearcoat = 0.48; m2.clearcoat_roughness = 0.20
					mi.set_surface_override_material(s, m2)


static func apply_military_decals_and_dash(van_inst: Node3D) -> void:
	if van_inst.get_node_or_null("MilitaryStencils") != null:
		return
	var grp := Node3D.new()
	grp.name = "MilitaryStencils"
	van_inst.add_child(grp)

	var st_tex := ResourceLoader.load("res://assets/textures/decals/van_military_stencil.png") as Texture2D
	if st_tex != null:
		var smat := StandardMaterial3D.new()
		smat.albedo_texture = st_tex
		smat.albedo_color = Color(1.0, 1.0, 1.0, 0.96)
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.roughness = 0.48
		smat.clearcoat_enabled = true; smat.clearcoat = 0.65; smat.clearcoat_roughness = 0.14
		smat.cull_mode = BaseMaterial3D.CULL_DISABLED
		for side in [-1.0, 1.0]:
			var qm := QuadMesh.new(); qm.size = Vector2(2.80, 0.70)
			var mi := MeshInstance3D.new(); mi.mesh = qm; mi.material_override = smat
			mi.position = Vector3(1.15, 1.62, side * 1.088)
			mi.rotation.y = 0.0 if side > 0.0 else PI
			grp.add_child(mi)

	var dash_tex := ResourceLoader.load("res://assets/textures/decals/cab_dash_cluster.png") as Texture2D
	if dash_tex != null:
		var dmat := StandardMaterial3D.new()
		dmat.albedo_texture = dash_tex
		dmat.emission_enabled = true; dmat.emission_texture = dash_tex
		dmat.emission_energy_multiplier = 2.0; dmat.roughness = 0.30
		dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var dqm := QuadMesh.new(); dqm.size = Vector2(0.30, 0.11)
		var dmi := MeshInstance3D.new(); dmi.mesh = dqm; dmi.material_override = dmat
		dmi.position = Vector3(-1.86, 1.24, 0.46)
		dmi.rotation = Vector3(deg_to_rad(-18.0), PI * 0.5, 0.0)
		grp.add_child(dmi)
