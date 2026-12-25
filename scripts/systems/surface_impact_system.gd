class_name SurfaceImpactSystem
extends Node3D

## World Surface Impact, Destruction, Molded Decal, Shard & Debris System.
## Tracks bullet punctures, molded craters, knife gouges, glass shattering,
## breakable wooden crates, propane detonations, and floating-origin shifts.

const MAX_MARKS: int = 120
const MAX_DEBRIS: int = 160
const SFX_BASE: String = "res://assets/audio/sfx/impacts/"

var _world: CascadeWorldBuilder
var _origin: FloatingOrigin
var _sampler: TerrainSampler
var _inventory: SurvivalInventory
var _strain: MentalStrainSystem
var _wildlife: WildlifeSystem
var _threats: ThreatsSystem
var _ui: DiegeticUIManager

var _marks_root: Node3D
var _debris_root: Node3D
var _mark_queue: Array[Node3D] = []
var _debris_list: Array[Dictionary] = []
var _flash_lights: Array[Dictionary] = []
var _prop_hp: Dictionary = {} # instance_id -> int
var _shattered_ids: Dictionary = {} # instance_id -> bool
var _hissing_tanks: Array[Dictionary] = []

var _decal_mats: Dictionary = {}
var _sfx_cache: Dictionary = {}
var _sfx_pool: Array[AudioStreamPlayer3D] = []
var _sfx_cursor: int = 0

var _shard_glass_mat: StandardMaterial3D
var _shard_wood_mat: StandardMaterial3D
var _shard_steel_mat: StandardMaterial3D
var _shard_stone_mat: StandardMaterial3D
var _shard_asphalt_mat: StandardMaterial3D
var _shard_dirt_mat: StandardMaterial3D
var _spark_mat: StandardMaterial3D
var _smoke_mat: StandardMaterial3D
var _dust_dirt_mat: StandardMaterial3D
var _dust_asphalt_mat: StandardMaterial3D
var _dust_concrete_mat: StandardMaterial3D
var _dust_wood_mat: StandardMaterial3D
var _fire_mat: StandardMaterial3D
var _brass_mat: StandardMaterial3D
var _blood_drop_mat: StandardMaterial3D
var _spore_drop_mat: StandardMaterial3D
var _casing_mesh: CylinderMesh
var _clod_meshes: Array[ArrayMesh] = []
var _splinter_meshes: Array[ArrayMesh] = []
var _spark_mesh: ArrayMesh = null
var _droplet_mesh: SphereMesh = null
var _puff_quad: QuadMesh = null


func setup(
	p_world: CascadeWorldBuilder,
	p_origin: FloatingOrigin,
	p_sampler: TerrainSampler,
	p_inventory: SurvivalInventory,
	p_strain: MentalStrainSystem,
	p_wildlife: WildlifeSystem,
	p_threats: ThreatsSystem,
	p_ui: DiegeticUIManager
) -> void:
	_world = p_world
	_origin = p_origin
	_sampler = p_sampler
	_inventory = p_inventory
	_strain = p_strain
	_wildlife = p_wildlife
	_threats = p_threats
	_ui = p_ui

	_marks_root = Node3D.new()
	_marks_root.name = "SurfaceImpactMarks"
	add_child(_marks_root)
	_debris_root = Node3D.new()
	_debris_root.name = "SurfaceImpactDebris"
	add_child(_debris_root)

	_build_decal_textures()
	_build_debris_materials()
	_load_sfx()
	_build_sfx_pool()


func apply_origin_shift(shift_vec: Vector3) -> void:
	for m in _mark_queue:
		if is_instance_valid(m):
			m.position -= shift_vec
	for d in _debris_list:
		var n := d.get("node") as Node3D
		if n != null and is_instance_valid(n):
			n.position -= shift_vec
	for fl in _flash_lights:
		var l := fl.get("light") as OmniLight3D
		if l != null and is_instance_valid(l):
			l.position -= shift_vec


func _load_sfx() -> void:
	for nm in [
		"glass_shatter.wav", "metal_puncture.wav", "wood_impact.wav",
		"concrete_chip.wav", "dirt_thud.wav", "knife_slash.wav",
		"knife_scrape_metal.wav", "explosion_propane.wav",
		"brass_casing.wav", "ricochet_ping.wav", "flesh_impact.wav",
	]:
		var nm_s: String = String(nm)
		var p: String = SFX_BASE + nm_s
		if ResourceLoader.exists(p):
			_sfx_cache[nm_s] = ResourceLoader.load(p)
		else:
			var ap: String = ProjectSettings.globalize_path(p)
			if FileAccess.file_exists(ap):
				_sfx_cache[nm_s] = AudioStreamWAV.load_from_file(ap)


func _build_sfx_pool() -> void:
	var bus_name: StringName = AudioBankLoader.safe_bus("WorldSFX")
	for i in range(6):
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = bus_name
		p3.unit_size = 7.5
		p3.max_distance = 75.0
		p3.attenuation_filter_cutoff_hz = 12000.0
		add_child(p3)
		_sfx_pool.append(p3)


func play_impact_sfx(file_name: String, local_pos: Vector3, vol_db: float = -2.0, pitch_jit: float = 0.08) -> void:
	var st := _sfx_cache.get(file_name, null) as AudioStream
	if st == null or _sfx_pool.is_empty():
		return
	var p3 := _sfx_pool[_sfx_cursor % _sfx_pool.size()]
	_sfx_cursor += 1
	p3.stop()
	p3.stream = st
	p3.global_position = local_pos
	p3.volume_db = vol_db
	p3.pitch_scale = randf_range(1.0 - pitch_jit, 1.0 + pitch_jit)
	p3.play()


func _build_debris_materials() -> void:
	_shard_glass_mat = StandardMaterial3D.new()
	_shard_glass_mat.albedo_color = Color(0.84, 0.93, 0.98, 0.56)
	_shard_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shard_glass_mat.roughness = 0.04
	_shard_glass_mat.metallic = 0.28
	_shard_glass_mat.emission_enabled = true
	_shard_glass_mat.emission = Color(0.55, 0.68, 0.78)
	_shard_glass_mat.emission_energy_multiplier = 0.24
	_shard_glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shard_glass_mat.rim_enabled = true
	_shard_glass_mat.rim = 0.62
	_shard_glass_mat.rim_tint = 0.22

	_shard_wood_mat = StandardMaterial3D.new()
	_shard_wood_mat.albedo_color = Color(0.38, 0.26, 0.16)
	_shard_wood_mat.roughness = 0.88

	_shard_steel_mat = StandardMaterial3D.new()
	_shard_steel_mat.albedo_color = Color(0.46, 0.48, 0.52)
	_shard_steel_mat.metallic = 0.86
	_shard_steel_mat.roughness = 0.34

	_shard_stone_mat = StandardMaterial3D.new()
	_shard_stone_mat.albedo_color = Color(0.54, 0.52, 0.48)
	_shard_stone_mat.roughness = 0.94

	_shard_asphalt_mat = StandardMaterial3D.new()
	_shard_asphalt_mat.albedo_color = Color(0.16, 0.165, 0.175)
	_shard_asphalt_mat.roughness = 0.92

	_shard_dirt_mat = StandardMaterial3D.new()
	_shard_dirt_mat.albedo_color = Color(0.22, 0.165, 0.115)
	_shard_dirt_mat.roughness = 0.98

	_spark_mat = StandardMaterial3D.new()
	_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_spark_mat.albedo_color = Color(1.0, 0.74, 0.30, 0.95)
	_spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_spark_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var sm_grad := Gradient.new()
	sm_grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	sm_grad.colors = PackedColorArray([Color(0.88, 0.90, 0.92, 0.52), Color(0.76, 0.78, 0.80, 0.24), Color(0.65, 0.65, 0.65, 0.0)])
	var sm_tex := GradientTexture2D.new()
	sm_tex.gradient = sm_grad
	sm_tex.fill = GradientTexture2D.FILL_RADIAL
	sm_tex.fill_from = Vector2(0.5, 0.5)
	sm_tex.fill_to = Vector2(1.0, 0.5)
	sm_tex.width = 64; sm_tex.height = 64
	_smoke_mat = StandardMaterial3D.new()
	_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke_mat.albedo_texture = sm_tex
	_smoke_mat.albedo_color = Color(0.90, 0.92, 0.94, 0.65)
	_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_smoke_mat.billboard_keep_scale = true

	_dust_dirt_mat = _make_dust_puff_mat(sm_tex, Color(0.38, 0.29, 0.20, 0.80))
	_dust_asphalt_mat = _make_dust_puff_mat(sm_tex, Color(0.42, 0.43, 0.45, 0.74))
	_dust_concrete_mat = _make_dust_puff_mat(sm_tex, Color(0.68, 0.66, 0.60, 0.76))
	_dust_wood_mat = _make_dust_puff_mat(sm_tex, Color(0.60, 0.47, 0.31, 0.62))
	_puff_quad = QuadMesh.new()
	_puff_quad.size = Vector2(1.0, 1.0)
	_ensure_organic_debris_meshes()

	var fb_grad := Gradient.new()
	fb_grad.offsets = PackedFloat32Array([0.0, 0.28, 0.62, 1.0])
	fb_grad.colors = PackedColorArray([
		Color(1.0, 0.96, 0.72, 0.96),
		Color(1.0, 0.58, 0.14, 0.85),
		Color(0.85, 0.24, 0.04, 0.42),
		Color(0.30, 0.06, 0.01, 0.0),
	])
	var fb_tex := GradientTexture2D.new()
	fb_tex.gradient = fb_grad
	fb_tex.fill = GradientTexture2D.FILL_RADIAL
	fb_tex.fill_from = Vector2(0.5, 0.5)
	fb_tex.fill_to = Vector2(1.0, 0.5)
	fb_tex.width = 64; fb_tex.height = 64
	_fire_mat = StandardMaterial3D.new()
	_fire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fire_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_fire_mat.albedo_texture = fb_tex
	_fire_mat.albedo_color = Color(1.0, 0.90, 0.72, 0.95)
	_fire_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fire_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_fire_mat.billboard_keep_scale = true
	_fire_mat.no_depth_test = false
	_fire_mat.render_priority = 4

	_brass_mat = StandardMaterial3D.new()
	_brass_mat.albedo_color = Color(0.86, 0.68, 0.28)
	_brass_mat.metallic = 0.94
	_brass_mat.roughness = 0.24
	_casing_mesh = CylinderMesh.new()
	_casing_mesh.top_radius = 0.0055
	_casing_mesh.bottom_radius = 0.0058
	_casing_mesh.height = 0.032
	_casing_mesh.radial_segments = 8

	_blood_drop_mat = StandardMaterial3D.new()
	_blood_drop_mat.albedo_color = Color(0.32, 0.03, 0.03, 0.92)
	_blood_drop_mat.roughness = 0.28

	_spore_drop_mat = StandardMaterial3D.new()
	_spore_drop_mat.albedo_color = Color(0.80, 0.78, 0.62, 0.88)
	_spore_drop_mat.roughness = 0.65


func _make_decal_mat(img: Image, roughness: float = 0.82, metallic: float = 0.0) -> StandardMaterial3D:
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = roughness
	m.metallic = metallic
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = 2
	return m


const DECAL_TEX_BASE: String = "res://assets/textures/impacts/"


func _load_tex_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return ResourceLoader.load(res_path) as Texture2D
	var ap := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(ap):
		var im := Image.load_from_file(ap)
		if im != null and not im.is_empty():
			return ImageTexture.create_from_image(im)
	return null


func _make_pbr_decal_mat(alb_file: String, nor_file: String, roughness: float, metallic: float, normal_scale: float = 1.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var atex := _load_tex_safe(DECAL_TEX_BASE + alb_file)
	if atex != null:
		m.albedo_texture = atex
	if nor_file != "":
		var ntex := _load_tex_safe(DECAL_TEX_BASE + nor_file)
		if ntex != null:
			m.normal_enabled = true
			m.normal_texture = ntex
			m.normal_scale = normal_scale
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = roughness
	m.metallic = metallic
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = 2
	return m


func _build_decal_textures() -> void:
	# High-resolution 256x256 PBR normal-mapped impact, fracture, gouge & splatter decals
	_decal_mats["bullet_concrete"] = _make_pbr_decal_mat("bullet_concrete_alb.png", "bullet_concrete_nor.png", 0.92, 0.0, 1.8)
	var asphalt_m := _make_pbr_decal_mat("bullet_concrete_alb.png", "bullet_concrete_nor.png", 0.94, 0.0, 2.0)
	asphalt_m.albedo_color = Color(0.42, 0.43, 0.45, 1.0)
	_decal_mats["bullet_asphalt"] = asphalt_m
	_decal_mats["bullet_wood"] = _make_pbr_decal_mat("bullet_wood_alb.png", "bullet_wood_nor.png", 0.88, 0.0, 1.6)
	_decal_mats["bullet_steel"] = _make_pbr_decal_mat("bullet_steel_alb.png", "bullet_steel_nor.png", 0.30, 0.84, 2.2)
	_decal_mats["bullet_soil"] = _make_pbr_decal_mat("bullet_soil_alb.png", "bullet_soil_nor.png", 0.96, 0.0, 1.7)
	_decal_mats["bullet_glass_crack"] = _make_pbr_decal_mat("bullet_glass_crack_alb.png", "", 0.08, 0.18)
	_decal_mats["knife_wood"] = _make_pbr_decal_mat("knife_wood_alb.png", "", 0.86, 0.0)
	_decal_mats["knife_steel"] = _make_pbr_decal_mat("knife_steel_alb.png", "", 0.22, 0.94)
	_decal_mats["knife_concrete"] = _make_pbr_decal_mat("knife_concrete_alb.png", "", 0.92, 0.0)
	_decal_mats["blast_scorch"] = _make_pbr_decal_mat("blast_scorch_alb.png", "", 0.96, 0.0)
	_decal_mats["blood_splatter"] = _make_pbr_decal_mat("blood_splatter_alb.png", "", 0.12, 0.05)
	_decal_mats["spore_splatter"] = _make_pbr_decal_mat("spore_splatter_alb.png", "", 0.72, 0.0)


func _make_dust_puff_mat(sm_tex: Texture2D, tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = sm_tex
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = 3
	return m


func _ensure_organic_debris_meshes() -> void:
	if _droplet_mesh == null:
		_droplet_mesh = SphereMesh.new()
		_droplet_mesh.radius = 0.018
		_droplet_mesh.height = 0.044
		_droplet_mesh.radial_segments = 6
		_droplet_mesh.rings = 4

	if _spark_mesh == null:
		var st_s := SurfaceTool.new()
		st_s.begin(Mesh.PRIMITIVE_TRIANGLES)
		var l := 0.14
		var hw := 0.0065
		var p_tip := Vector3(0.0, 0.0, -l * 0.5)
		var p_tail := Vector3(0.0, 0.0, l * 0.5)
		var p_l := Vector3(-hw, 0.0, 0.0)
		var p_r := Vector3(hw, 0.0, 0.0)
		var p_u := Vector3(0.0, hw, 0.0)
		var p_d := Vector3(0.0, -hw, 0.0)
		for tri in [[p_tip, p_r, p_tail], [p_tip, p_tail, p_l], [p_tip, p_u, p_tail], [p_tip, p_tail, p_d]]:
			st_s.add_vertex(tri[0]); st_s.add_vertex(tri[1]); st_s.add_vertex(tri[2])
		st_s.generate_normals()
		_spark_mesh = st_s.commit()

	if _clod_meshes.is_empty():
		var seeds := [101, 207, 319]
		var scales := [Vector3(0.022, 0.015, 0.019), Vector3(0.018, 0.013, 0.025), Vector3(0.024, 0.012, 0.016)]
		for idx in range(seeds.size()):
			var rng := RandomNumberGenerator.new()
			rng.seed = seeds[idx]
			var sp := SphereMesh.new()
			sp.radius = 1.0
			sp.height = 2.0
			sp.radial_segments = 6
			sp.rings = 3
			var arrays := sp.get_mesh_arrays()
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var sc: Vector3 = scales[idx]
			var key_map: Dictionary = {}
			for vi in range(verts.size()):
				var v := verts[vi]
				var qk := Vector3i(int(round(v.x * 100.0)), int(round(v.y * 100.0)), int(round(v.z * 100.0)))
				var fac: float
				if key_map.has(qk):
					fac = float(key_map[qk])
				else:
					fac = rng.randf_range(0.56, 1.38)
					key_map[qk] = fac
				verts[vi] = Vector3(v.x * sc.x * fac, v.y * sc.y * fac, v.z * sc.z * fac)
			arrays[Mesh.ARRAY_VERTEX] = verts
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var st_c := SurfaceTool.new()
			st_c.create_from(am, 0)
			st_c.generate_normals()
			_clod_meshes.append(st_c.commit())

	if _splinter_meshes.is_empty():
		for wi in range(2):
			var st_w := SurfaceTool.new()
			st_w.begin(Mesh.PRIMITIVE_TRIANGLES)
			var hl: float = 0.055 if wi == 0 else 0.072
			var hw2: float = 0.0085 if wi == 0 else 0.0065
			var ht: float = 0.0032
			var tip_a := Vector3(0.0, 0.0, -hl)
			var tip_b := Vector3(0.0, 0.0, hl)
			var ml := Vector3(-hw2, ht, -hl * 0.15)
			var mr := Vector3(hw2, ht, hl * 0.12)
			var mb := Vector3(0.0, -ht, 0.0)
			for tri in [[tip_a, mr, ml], [tip_b, ml, mr], [tip_a, mb, mr], [tip_a, ml, mb], [tip_b, mr, mb], [tip_b, mb, ml]]:
				st_w.add_vertex(tri[0]); st_w.add_vertex(tri[1]); st_w.add_vertex(tri[2])
			st_w.generate_normals()
			_splinter_meshes.append(st_w.commit())


func _gen_crater_img(core: Color, rim: Color, r_core: float, r_rim: float, sd: int) -> Image:
	var rng := RandomNumberGenerator.new(); rng.seed = sd
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var dx := (float(x) - 31.5) / 32.0
			var dy := (float(y) - 31.5) / 32.0
			var ang := atan2(dy, dx)
			var jag := sin(ang * 3.0 + float(sd)) * 0.035 + cos(ang * 7.0 - float(sd) * 0.7) * 0.028 + rng.randf_range(-0.045, 0.045)
			var d := sqrt(dx * dx + dy * dy) + jag
			if d < r_core:
				var a := clampf(0.95 - (d / r_core) * 0.12, 0.0, 1.0)
				img.set_pixel(x, y, Color(core.r, core.g, core.b, a))
			elif d < r_rim:
				var t := (d - r_core) / maxf(0.01, r_rim - r_core)
				var g := rng.randf_range(-0.04, 0.04)
				var col := rim.lerp(core * 1.4, t * 0.5)
				img.set_pixel(x, y, Color(clampf(col.r + g, 0, 1), clampf(col.g + g, 0, 1), clampf(col.b + g, 0, 1), (1.0 - t) * 0.85))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return img


func _gen_steel_puncture_img(sd: int) -> Image:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var dx := (float(x) - 31.5) / 32.0
			var dy := (float(y) - 31.5) / 32.0
			var ang := atan2(dy, dx)
			var flare := absf(sin(ang * 3.0 + float(sd))) * 0.06 + sin(ang * 7.0) * 0.03
			var d := sqrt(dx * dx + dy * dy)
			if d < 0.24 + flare * 0.4:
				img.set_pixel(x, y, Color(0.03, 0.03, 0.04, 0.98))
			elif d < 0.42 + flare:
				# Bright peeled metallic lip catching light
				var t := (d - 0.24) / 0.20
				var v := lerpf(0.92, 0.56, t)
				img.set_pixel(x, y, Color(v, v * 0.99, v * 0.96, 0.92 * (1.0 - t * 0.25)))
			elif d < 0.72:
				var t2 := (d - 0.42) / 0.30
				img.set_pixel(x, y, Color(0.06, 0.05, 0.04, (1.0 - t2) * 0.45))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return img


func _gen_wood_hole_img(sd: int) -> Image:
	var rng := RandomNumberGenerator.new(); rng.seed = sd
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var dx := (float(x) - 31.5) / 32.0
			var dy := (float(y) - 31.5) / 32.0
			var streak := absf(dy) * 0.6 + absf(dx) * 1.45
			var d := sqrt(dx * dx + dy * dy)
			if d < 0.22:
				img.set_pixel(x, y, Color(0.06, 0.04, 0.02, 0.96))
			elif streak < 0.52 and absf(dx) < 0.42:
				var t := clampf(streak / 0.52, 0.0, 1.0)
				var grain := rng.randf_range(-0.07, 0.07)
				img.set_pixel(x, y, Color(clampf(0.72 + grain, 0, 1), clampf(0.56 + grain, 0, 1), clampf(0.35 + grain, 0, 1), (1.0 - t) * 0.88))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return img


func _gen_glass_crack_img(sd: int) -> Image:
	var rng := RandomNumberGenerator.new(); rng.seed = sd
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for ray_i in range(11):
		var ang := float(ray_i) * TAU / 11.0 + rng.randf_range(-0.18, 0.18)
		var rmax := rng.randf_range(18.0, 30.0)
		for st in range(int(rmax)):
			var px := int(32.0 + cos(ang) * float(st))
			var py := int(32.0 + sin(ang) * float(st))
			if px >= 0 and px < 64 and py >= 0 and py < 64:
				img.set_pixel(px, py, Color(0.92, 0.96, 1.0, clampf(1.0 - float(st) / rmax * 0.65, 0.15, 0.92)))
	for ring_r in [7.0, 14.0]:
		for a_i in range(72):
			var a := float(a_i) * TAU / 72.0
			var px := int(32.0 + cos(a) * ring_r)
			var py := int(32.0 + sin(a) * ring_r)
			if px >= 0 and px < 64 and py >= 0 and py < 64:
				img.set_pixel(px, py, Color(0.94, 0.98, 1.0, 0.72))
	return img


func _gen_slash_img(core: Color, edge: Color, sd: int) -> Image:
	var rng := RandomNumberGenerator.new(); rng.seed = sd
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(64):
		for x in range(64):
			var u := (float(x) - 31.5) / 32.0
			var v := (float(y) - 31.5) / 32.0
			# Diagonal cut along u + v
			var along := (u + v) * 0.707
			var perp := (-u + v) * 0.707
			if absf(along) > 0.82:
				continue
			var taper := maxf(0.0, 1.0 - (absf(along) / 0.82) * (absf(along) / 0.82))
			var hw := 0.095 * taper + 0.015
			var ap := absf(perp)
			if ap < hw * 0.45:
				img.set_pixel(x, y, Color(core.r, core.g, core.b, 0.95 * taper))
			elif ap < hw * 1.15:
				var g := rng.randf_range(-0.04, 0.04)
				img.set_pixel(x, y, Color(clampf(edge.r + g, 0, 1), clampf(edge.g + g, 0, 1), clampf(edge.b + g, 0, 1), 0.82 * taper))
	return img


func _gen_splatter_img(core: Color, outer: Color, sd: int) -> Image:
	var rng := RandomNumberGenerator.new(); rng.seed = sd
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for _b in range(18):
		var ang := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(0.0, 20.0)
		var cx := 32.0 + cos(ang) * dist
		var cy := 32.0 + sin(ang) * dist
		var rad := rng.randf_range(3.0, 9.5) * (1.0 - dist / 28.0)
		for y in range(maxi(0, int(cy - rad - 1)), mini(64, int(cy + rad + 2))):
			for x in range(maxi(0, int(cx - rad - 1)), mini(64, int(cx + rad + 2))):
				var d := sqrt((float(x) - cx) * (float(x) - cx) + (float(y) - cy) * (float(y) - cy))
				if d < rad:
					var t := d / maxf(0.5, rad)
					var col := core.lerp(outer, t * 0.65)
					img.set_pixel(x, y, Color(col.r, col.g, col.b, clampf((1.0 - t * 0.35) * 0.96, 0.0, 0.98)))
	return img


func spawn_shell_casing(origin_pos: Vector3, right_vec: Vector3, up_vec: Vector3, fwd_vec: Vector3, is_rifle: bool) -> void:
	if _debris_root == null or _casing_mesh == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _casing_mesh
	mi.material_override = _brass_mat
	mi.scale = Vector3(1.15, 1.55, 1.15) if is_rifle else Vector3.ONE
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_debris_root.add_child(mi)
	mi.global_position = origin_pos + right_vec * 0.24 - up_vec * 0.06 + fwd_vec * 0.30
	mi.rotation = Vector3(randf_range(0, TAU), randf_range(0, TAU), randf_range(0, TAU))
	var vel := right_vec * randf_range(2.1, 3.1) + up_vec * randf_range(1.9, 2.7) - fwd_vec * randf_range(0.3, 0.9)
	_debris_list.append({
		"node": mi,
		"vel": vel,
		"ang": Vector3(randf_range(-16, 16), randf_range(-10, 10), randf_range(-16, 16)),
		"life": 6.0,
		"floor_y": origin_pos.y - 1.55,
		"spark": false,
		"casing": true,
		"bounced": false,
	})
	_trim_debris()


func spawn_ricochet(hit_pos: Vector3, hit_nrm: Vector3, shot_dir: Vector3) -> void:
	var nrm := hit_nrm.normalized() if hit_nrm.length_squared() > 0.01 else Vector3.UP
	_spawn_burst(hit_pos, nrm, shot_dir, "steel", 16)
	play_impact_sfx("ricochet_ping.wav", hit_pos, -1.0, 0.12)


func register_entity_hit(hit_pos: Vector3, shot_dir: Vector3, is_mycelial: bool) -> void:
	_ensure_organic_debris_meshes()
	var d := shot_dir.normalized() if shot_dir.length_squared() > 0.01 else Vector3.FORWARD
	var mat_drop := _spore_drop_mat if is_mycelial else _blood_drop_mat
	for _i in range(10):
		var mi := MeshInstance3D.new()
		mi.mesh = _droplet_mesh
		mi.scale = Vector3.ONE * randf_range(0.65, 1.35)
		mi.material_override = mat_drop
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_debris_root.add_child(mi)
		mi.global_position = hit_pos
		var spread_v := Vector3(randf_range(-0.55, 0.55), randf_range(0.05, 0.55), randf_range(-0.55, 0.55))
		_debris_list.append({
			"node": mi,
			"kind": "solid",
			"vel": (d + spread_v).normalized() * randf_range(2.2, 5.8),
			"ang": Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6)),
			"life": 0.95,
			"max_life": 0.95,
			"floor_y": hit_pos.y - 1.4,
			"spark": false,
		})
	_trim_debris()
	play_impact_sfx("flesh_impact.wav", hit_pos, -1.5, 0.12)
	# Stamp persistent blood / mycelial spore splatter behind target or on ground beneath
	var space := get_world_3d().direct_space_state if get_world_3d() != null else null
	if space != null:
		var q_back := PhysicsRayQueryParameters3D.create(hit_pos, hit_pos + d * 4.2)
		var hit_b := space.intersect_ray(q_back)
		var d_key := "spore_splatter" if is_mycelial else "blood_splatter"
		if not hit_b.is_empty():
			_spawn_impact_mark(hit_b["position"] as Vector3, hit_b.get("normal", Vector3.UP), d_key, randf_range(0.45, 0.78))
		else:
			var q_dn := PhysicsRayQueryParameters3D.create(hit_pos + d * 0.6, hit_pos + d * 0.6 - Vector3(0.0, 3.0, 0.0))
			var hit_dn := space.intersect_ray(q_dn)
			if not hit_dn.is_empty():
				_spawn_impact_mark(hit_dn["position"] as Vector3, hit_dn.get("normal", Vector3.UP), d_key, randf_range(0.55, 0.92))


func _gen_scorch_img(sd: int) -> Image:
	var rng := RandomNumberGenerator.new(); rng.seed = sd
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var dx := (float(x) - 31.5) / 32.0
			var dy := (float(y) - 31.5) / 32.0
			var d := sqrt(dx * dx + dy * dy) + rng.randf_range(-0.06, 0.06)
			if d < 0.95:
				var a := pow(maxf(0.0, 1.0 - d / 0.95), 1.55) * 0.92
				img.set_pixel(x, y, Color(0.04, 0.035, 0.03, a))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return img


func classify_hit(hit: Dictionary, hit_pos: Vector3 = Vector3.INF) -> String:
	var col := hit.get("collider", null) as Node
	if col == null:
		return _classify_terrain_at(hit_pos)
	var cur: Node = col
	for _depth in range(3):
		if cur == null:
			break
		if cur.has_meta("surface_type"):
			return String(cur.get_meta("surface_type"))
		var nm := String(cur.name).to_lower()
		if nm.contains("terrain"):
			return _classify_terrain_at(hit_pos)
		if nm.contains("glass") or nm.contains("glazing") or nm.contains("mirror") or nm.contains("win_pane") or nm.contains("windowpane"):
			return "glass"
		if nm.contains("barrel") or nm.contains("drum") or nm.contains("propane") or nm.contains("tank") or nm.contains("van") or nm.contains("truck") or nm.contains("wagon") or nm.contains("car") or nm.contains("guardrail") or nm.contains("fence") or nm.contains("chainlink") or nm.contains("gate") or nm.contains("mast") or nm.contains("pole") or nm.contains("generator") or nm.contains("compressor") or nm.contains("power_box") or nm.contains("powerbox") or nm.contains("toolbox") or nm.contains("tool_chest") or nm.contains("tool_cart") or nm.contains("rack") or nm.contains("shelves") or nm.contains("welding") or nm.contains("drill") or nm.contains("roller") or nm.contains("placard") or nm.contains("sign") or nm.contains("hatch") or nm.contains("vice"):
			return "steel"
		if nm.contains("crate") or nm.contains("wood") or nm.contains("plank") or nm.contains("table") or nm.contains("chair") or nm.contains("bench") or nm.contains("bookshelf") or nm.contains("picnic") or nm.contains("tree") or nm.contains("trunk") or nm.contains("log") or nm.contains("stump") or nm.contains("booth") or nm.contains("cabin") or nm.contains("door") or nm.contains("floor") or nm.contains("wall") or nm.contains("shack") or nm.contains("ladder"):
			return "wood"
		if nm.contains("asphalt") or nm.contains("road"):
			return "asphalt"
		if nm.contains("barrier") or nm.contains("concrete") or nm.contains("slab") or nm.contains("pad") or nm.contains("bridge") or nm.contains("pier") or nm.contains("tunnel") or nm.contains("rock") or nm.contains("boulder") or nm.contains("stone") or nm.contains("fire_pit"):
			return "concrete"
		cur = cur.get_parent()
	return "concrete"


func _classify_terrain_at(hit_pos: Vector3) -> String:
	if hit_pos.x < 1e8 and _sampler != null and _origin != null:
		var wp := _origin.local_to_world(hit_pos)
		var sp := _sampler.sample_point(wp.x, wp.z)
		if bool(sp.get("is_road", false)):
			var rk := int(sp.get("road_kind", -1))
			if rk == WorldBlueprint.RouteKind.HIGHWAY_PAVED:
				return "asphalt"
			if rk == WorldBlueprint.RouteKind.RAIL_SPUR:
				return "concrete"
	return "dirt"


func register_impact(
	hit_pos: Vector3,
	hit_normal: Vector3,
	shot_dir: Vector3,
	collider: Node = null,
	kind: String = "bullet", # bullet | knife | blunt
	damage: float = 34.0
) -> String:
	var nrm := hit_normal.normalized() if hit_normal.length_squared() > 0.01 else Vector3.UP
	var surf := classify_hit({"collider": collider}, hit_pos)

	# Destructible glass (windows, mirrors, lamps)
	if collider != null and (bool(collider.get_meta("destructible_glass", false)) or surf == "glass"):
		_handle_glass_hit(collider, hit_pos, nrm, shot_dir)
		return "glass"

	# Explosive propane tank (hit #1 hisses vapor leak, hit #2 detonates!)
	if collider != null and bool(collider.get_meta("explosive_propane", false)):
		var id_t := collider.get_instance_id()
		if not _shattered_ids.has(id_t):
			var hp_t := int(_prop_hp.get(id_t, 2)) - (1 if kind == "bullet" else 0)
			_prop_hp[id_t] = hp_t
			_spawn_impact_mark(hit_pos, nrm, "bullet_steel", 0.09)
			_spawn_burst(hit_pos, nrm, shot_dir, "steel", 10)
			play_impact_sfx("metal_puncture.wav", hit_pos, -0.5)
			if kind == "bullet":
				if hp_t == 1:
					_hissing_tanks.append({"node": collider, "pos": hit_pos, "nrm": nrm, "timer": 3.5})
					if _ui != null:
						_ui._show_toast("Propane tank punctured — pressurized gas escaping!")
				elif hp_t <= 0:
					_detonate_propane(collider, hit_pos)
			return "steel"

	# Destructible wooden crates (2 bullets or 2 knife slashes splinter them into planks!)
	if collider != null and bool(collider.get_meta("destructible_crate", false)):
		var id_c := collider.get_instance_id()
		if not _shattered_ids.has(id_c):
			var hp_c := int(_prop_hp.get(id_c, 2)) - (2 if damage >= 85.0 else 1)
			_prop_hp[id_c] = hp_c
			if hp_c <= 0:
				_break_wooden_crate(collider, hit_pos, shot_dir)
				return "wood"

	# Physical nudge on loose dropped items
	if collider != null and String(collider.get_meta("interact_type", "")) == "dropped_item" and collider is Node3D:
		var push_xz := Vector3(shot_dir.x, 0.0, shot_dir.z)
		if push_xz.length_squared() > 0.001:
			(collider as Node3D).global_position += push_xz.normalized() * (0.28 if kind == "bullet" else 0.14)

	# Stamp surface decal matching tool & material
	if kind == "knife":
		var key_k := "knife_steel" if surf == "steel" else ("knife_concrete" if surf == "concrete" else "knife_wood")
		_spawn_impact_mark(hit_pos, nrm, key_k, 0.22 if surf != "steel" else 0.18)
		_spawn_burst(hit_pos, nrm, shot_dir, surf, 5)
		play_impact_sfx("knife_scrape_metal.wav" if surf == "steel" else ("wood_impact.wav" if surf == "wood" else "concrete_chip.wav"), hit_pos, -4.0)
	elif kind == "blunt":
		_spawn_burst(hit_pos, nrm, shot_dir, surf, 4)
		play_impact_sfx("metal_puncture.wav" if surf == "steel" else ("wood_impact.wav" if surf == "wood" else "dirt_thud.wav"), hit_pos, -6.0)
	else:
		var key_b := "bullet_steel" if surf == "steel" else ("bullet_wood" if surf == "wood" else ("bullet_soil" if surf == "dirt" else ("bullet_asphalt" if surf == "asphalt" else "bullet_concrete")))
		var mark_sz := 0.10 if surf == "steel" else (0.14 if surf == "wood" else (0.24 if surf == "dirt" else (0.16 if surf == "asphalt" else 0.15)))
		_spawn_impact_mark(hit_pos, nrm, key_b, mark_sz)
		_spawn_burst(hit_pos, nrm, shot_dir, surf, 12 if surf in ["steel", "dirt", "asphalt"] else 9)
		var sfx_nm := "metal_puncture.wav" if surf == "steel" else ("wood_impact.wav" if surf == "wood" else ("dirt_thud.wav" if surf == "dirt" else "concrete_chip.wav"))
		play_impact_sfx(sfx_nm, hit_pos, -1.5)
	return surf


func _spawn_impact_mark(hit_pos: Vector3, hit_nrm: Vector3, mat_key: String, size_m: float) -> void:
	var mat := _decal_mats.get(mat_key, null) as StandardMaterial3D
	if mat == null or _marks_root == null:
		return
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size_m, size_m)
	mi.mesh = qm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marks_root.add_child(mi)
	var up_ref := Vector3.RIGHT if absf(hit_nrm.dot(Vector3.UP)) > 0.96 else Vector3.UP
	var x_ax := up_ref.cross(hit_nrm).normalized()
	var y_ax := hit_nrm.cross(x_ax).normalized()
	var spin := Basis(hit_nrm, randf_range(0.0, TAU))
	var lift_m: float = 0.045 if mat_key == "blast_scorch" else 0.012
	mi.global_transform = Transform3D(spin * Basis(x_ax, y_ax, hit_nrm), hit_pos + hit_nrm * lift_m)
	_mark_queue.append(mi)
	while _mark_queue.size() > MAX_MARKS:
		var old := _mark_queue.pop_front() as Node3D
		if old != null and is_instance_valid(old):
			old.queue_free()


var _glass_shard_meshes: Array[ArrayMesh] = []


func _ensure_glass_shard_meshes() -> void:
	if not _glass_shard_meshes.is_empty():
		return
	var shapes := [
		[Vector3(-0.042, 0.0, -0.022), Vector3(0.048, 0.0, -0.010), Vector3(-0.008, 0.0, 0.062)],
		[Vector3(-0.048, 0.0, 0.0), Vector3(0.016, 0.0, -0.034), Vector3(0.052, 0.0, 0.014), Vector3(-0.010, 0.0, 0.042)],
		[Vector3(-0.028, 0.0, -0.054), Vector3(0.034, 0.0, -0.016), Vector3(0.005, 0.0, 0.056)],
	]
	for pts in shapes:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var th: float = 0.003
		var n: int = pts.size()
		for k in range(1, n - 1):
			st.add_vertex((pts[0] as Vector3) + Vector3(0.0, th, 0.0))
			st.add_vertex((pts[k] as Vector3) + Vector3(0.0, th, 0.0))
			st.add_vertex((pts[k + 1] as Vector3) + Vector3(0.0, th, 0.0))
			st.add_vertex((pts[0] as Vector3) - Vector3(0.0, th, 0.0))
			st.add_vertex((pts[k + 1] as Vector3) - Vector3(0.0, th, 0.0))
			st.add_vertex((pts[k] as Vector3) - Vector3(0.0, th, 0.0))
		for k in range(n):
			var a := pts[k] as Vector3
			var b := pts[(k + 1) % n] as Vector3
			st.add_vertex(a + Vector3(0.0, th, 0.0)); st.add_vertex(b + Vector3(0.0, th, 0.0)); st.add_vertex(b - Vector3(0.0, th, 0.0))
			st.add_vertex(a + Vector3(0.0, th, 0.0)); st.add_vertex(b - Vector3(0.0, th, 0.0)); st.add_vertex(a - Vector3(0.0, th, 0.0))
		st.generate_normals()
		_glass_shard_meshes.append(st.commit())


func _spawn_dust_plume(hit_pos: Vector3, hit_nrm: Vector3, puff_mat: StandardMaterial3D, count: int, start_s: float, end_s: float, speed_mul: float, life_s: float) -> void:
	if _debris_root == null or _puff_quad == null or puff_mat == null:
		return
	var up_ref := Vector3.RIGHT if absf(hit_nrm.dot(Vector3.UP)) > 0.96 else Vector3.UP
	var tan_x := up_ref.cross(hit_nrm).normalized()
	var tan_z := hit_nrm.cross(tan_x).normalized()
	for i in range(count):
		var mi := MeshInstance3D.new()
		mi.mesh = _puff_quad
		mi.material_override = puff_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.scale = Vector3.ONE * start_s
		mi.transparency = 0.08
		_debris_root.add_child(mi)
		var spread := tan_x * randf_range(-0.55, 0.55) + tan_z * randf_range(-0.55, 0.55)
		var p_vel := (hit_nrm * randf_range(0.85, 1.85) + spread) * speed_mul
		mi.global_position = hit_pos + hit_nrm * (0.06 + float(i) * 0.05) + spread * 0.08
		_debris_list.append({
			"node": mi,
			"kind": "puff",
			"vel": p_vel,
			"ang": Vector3.ZERO,
			"life": life_s * randf_range(0.78, 1.28),
			"max_life": life_s * 1.15,
			"start_scale": start_s * randf_range(0.78, 1.18),
			"end_scale": end_s * randf_range(0.82, 1.25),
			"floor_y": hit_pos.y - 2.0,
			"spark": true,
		})


func _spawn_burst(hit_pos: Vector3, hit_nrm: Vector3, shot_dir: Vector3, surf: String, count: int) -> void:
	_ensure_organic_debris_meshes()
	var reflect_dir := (shot_dir.bounce(hit_nrm) if shot_dir.length_squared() > 0.01 else hit_nrm).lerp(hit_nrm, 0.62).normalized()
	var mat: StandardMaterial3D = _shard_stone_mat
	var spd_min := 2.4; var spd_max := 6.0
	var life := 0.72
	var use_shards := false
	var use_splinters := false
	var use_sparks := false
	var sc_min := 0.55; var sc_max := 1.25
	match surf:
		"steel":
			mat = _spark_mat; spd_min = 5.4; spd_max = 12.2; life = 0.30; use_sparks = true
			_spawn_dust_plume(hit_pos, hit_nrm, _smoke_mat, 1, 0.14, 0.52, 1.0, 0.48)
		"wood":
			mat = _shard_wood_mat; spd_min = 2.0; spd_max = 5.6; life = 1.25; use_splinters = true; sc_min = 0.65; sc_max = 1.35
			_spawn_dust_plume(hit_pos, hit_nrm, _dust_wood_mat, 2, 0.16, 0.64, 0.95, 0.62)
		"glass":
			_ensure_glass_shard_meshes()
			mat = _shard_glass_mat; spd_min = 1.2; spd_max = 3.4; life = 2.6; use_shards = true
		"dirt":
			mat = _shard_dirt_mat; spd_min = 2.2; spd_max = 6.2; life = 0.78; sc_min = 0.48; sc_max = 1.18
			_spawn_dust_plume(hit_pos, hit_nrm, _dust_dirt_mat, 4, 0.20, 0.98, 1.45, 0.92)
		"asphalt":
			mat = _shard_asphalt_mat; spd_min = 2.5; spd_max = 6.4; life = 0.68; sc_min = 0.36; sc_max = 0.92
			_spawn_dust_plume(hit_pos, hit_nrm, _dust_asphalt_mat, 3, 0.16, 0.78, 1.25, 0.78)
		"concrete":
			mat = _shard_stone_mat; spd_min = 2.4; spd_max = 6.2; life = 0.74; sc_min = 0.38; sc_max = 0.96
			_spawn_dust_plume(hit_pos, hit_nrm, _dust_concrete_mat, 3, 0.18, 0.86, 1.22, 0.82)

	for _i in range(count):
		var mi := MeshInstance3D.new()
		var kind_s := "solid"
		if use_shards and not _glass_shard_meshes.is_empty():
			mi.mesh = _glass_shard_meshes[randi() % _glass_shard_meshes.size()]
			var sc_f := randf_range(0.50, 1.15)
			mi.scale = Vector3(sc_f, 1.0, sc_f * randf_range(0.75, 1.25))
		elif use_splinters and not _splinter_meshes.is_empty():
			mi.mesh = _splinter_meshes[randi() % _splinter_meshes.size()]
			mi.scale = Vector3.ONE * randf_range(sc_min, sc_max)
		elif use_sparks and _spark_mesh != null:
			mi.mesh = _spark_mesh
			mi.scale = Vector3(1.0, 1.0, randf_range(0.70, 1.55))
			kind_s = "spark"
		else:
			mi.mesh = _clod_meshes[randi() % _clod_meshes.size()]
			var c_sc := randf_range(sc_min, sc_max)
			mi.scale = Vector3(c_sc * randf_range(0.75, 1.25), c_sc * randf_range(0.65, 1.15), c_sc * randf_range(0.75, 1.25))
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_debris_root.add_child(mi)
		var jitter_r := 0.95 if use_shards else (0.72 if surf in ["dirt", "asphalt", "concrete"] else 0.58)
		var jitter := Vector3(randf_range(-jitter_r, jitter_r), randf_range(-0.18, 0.65), randf_range(-jitter_r, jitter_r))
		var v := (reflect_dir + jitter).normalized() * randf_range(spd_min, spd_max)
		if surf in ["dirt", "asphalt", "concrete"]:
			v.y = maxf(v.y, randf_range(1.4, 3.8))
		mi.global_position = hit_pos + (Vector3(randf_range(-0.18, 0.18), randf_range(-0.18, 0.18), 0.0) if use_shards else hit_nrm * 0.04)
		mi.rotation = Vector3(randf_range(0, TAU), randf_range(0, TAU), randf_range(0, TAU))
		var life_i := life * randf_range(0.72, 1.28)
		_debris_list.append({
			"node": mi,
			"kind": kind_s,
			"vel": v,
			"ang": Vector3.ZERO if use_sparks else (Vector3(randf_range(-14, 14), randf_range(-14, 14), randf_range(-14, 14)) if use_shards else Vector3(randf_range(-10, 10), randf_range(-10, 10), randf_range(-10, 10))),
			"life": life_i,
			"max_life": life_i,
			"base_scale": mi.scale,
			"floor_y": hit_pos.y - (0.04 if surf in ["dirt", "asphalt"] else 1.35),
			"spark": use_sparks,
		})
	# Occasional hot flint chip spark on glancing paved-road hit
	if surf == "asphalt" and shot_dir.length_squared() > 0.01 and absf(shot_dir.normalized().dot(hit_nrm)) < 0.55 and _spark_mesh != null:
		for _si in range(3):
			var smi := MeshInstance3D.new()
			smi.mesh = _spark_mesh
			smi.material_override = _spark_mat
			smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_debris_root.add_child(smi)
			smi.global_position = hit_pos + hit_nrm * 0.03
			var sl := randf_range(0.16, 0.28)
			_debris_list.append({
				"node": smi,
				"kind": "spark",
				"vel": (reflect_dir + Vector3(randf_range(-0.45, 0.45), randf_range(0.1, 0.5), randf_range(-0.45, 0.45))).normalized() * randf_range(5.0, 9.5),
				"ang": Vector3.ZERO,
				"life": sl,
				"max_life": sl,
				"base_scale": Vector3(0.8, 0.8, 1.0),
				"floor_y": hit_pos.y - 0.1,
				"spark": true,
			})
	_trim_debris()


func _trim_debris() -> void:
	while _debris_list.size() > MAX_DEBRIS:
		var old: Dictionary = _debris_list.pop_front()
		var n := old.get("node") as Node3D
		if n != null and is_instance_valid(n):
			n.queue_free()


func _handle_glass_hit(collider: Node, hit_pos: Vector3, hit_nrm: Vector3, shot_dir: Vector3) -> void:
	var cid := collider.get_instance_id()
	if _shattered_ids.has(cid):
		return
	var is_mirror := bool(collider.get_meta("is_mirror", false))
	if is_mirror:
		# Laminated mirror cracks & loses mirror sheen instead of vanishing completely
		_shattered_ids[cid] = true
		_spawn_impact_mark(hit_pos, hit_nrm, "bullet_glass_crack", 0.52)
		var vis_m := collider.get_node_or_null(collider.get_meta("linked_visual", NodePath())) as Node3D
		if vis_m == null and collider.get_parent() != null:
			vis_m = collider.get_parent().get_node_or_null("CabinWallMirror") as Node3D
		if vis_m != null:
			vis_m.visible = false
		_spawn_burst(hit_pos, hit_nrm, shot_dir, "glass", 12)
		play_impact_sfx("glass_shatter.wav", hit_pos, 0.5)
		return

	_shattered_ids[cid] = true
	if collider is StaticBody3D:
		for ch in collider.get_children():
			if ch is CollisionShape3D:
				(ch as CollisionShape3D).disabled = true
	var linked_path := String(collider.get_meta("linked_glass_name", ""))
	if linked_path != "" and collider.get_parent() != null:
		var gp := collider.get_parent().get_node_or_null(linked_path) as Node3D
		if gp != null:
			gp.visible = false
	var linked_light := String(collider.get_meta("linked_light_name", ""))
	if linked_light != "" and collider.get_parent() != null:
		var ln := collider.get_parent().get_node_or_null(linked_light) as Light3D
		if ln != null:
			ln.visible = false
	# Also snuff small nearby lamp OmniLight3D bulbs when shooting oil lamps / security lights
	if collider.get_parent() != null and (linked_path.to_lower().contains("lamp") or linked_path.to_lower().contains("light")):
		for sib in collider.get_parent().get_children():
			if sib is OmniLight3D and (sib as OmniLight3D).omni_range <= 9.0 and (sib as Node3D).global_position.distance_to(hit_pos) < 1.1:
				(sib as Light3D).visible = false
	_spawn_burst(hit_pos, hit_nrm, shot_dir if shot_dir.length_squared() > 0.01 else hit_nrm, "glass", 18)
	play_impact_sfx("glass_shatter.wav", hit_pos, 1.5)


func _break_wooden_crate(collider: Node, hit_pos: Vector3, shot_dir: Vector3) -> void:
	_shattered_ids[collider.get_instance_id()] = true
	if collider is StaticBody3D:
		for ch in collider.get_children():
			if ch is CollisionShape3D:
				(ch as CollisionShape3D).disabled = true
	var linked := String(collider.get_meta("linked_visual", ""))
	if linked != "" and collider.get_parent() != null:
		var vn := collider.get_parent().get_node_or_null(linked) as Node3D
		if vn != null:
			vn.visible = false
	_spawn_burst(hit_pos, Vector3.UP, shot_dir, "wood", 14)
	play_impact_sfx("wood_impact.wav", hit_pos, 1.8)
	# Deterministic modest salvage inside broken non-quest wooden crates
	var roll := posmod(collider.get_instance_id(), 100)
	if roll < 38 and _world != null and _world.interaction != null:
		var loot_pool: Array[String] = ["flare", "battery", "ration", "water"]
		var chosen_loot: String = loot_pool[roll % loot_pool.size()]
		var drop_p := hit_pos
		var space := get_world_3d().direct_space_state if get_world_3d() != null else null
		if space != null:
			var dq := PhysicsRayQueryParameters3D.create(hit_pos + Vector3(0.0, 0.5, 0.0), hit_pos - Vector3(0.0, 2.0, 0.0))
			var dhit := space.intersect_ray(dq)
			if not dhit.is_empty():
				drop_p = (dhit["position"] as Vector3) + Vector3(0.0, 0.02, 0.0)
		_world.interaction._spawn_dropped_item_node(chosen_loot, 1.0, drop_p)
	if _ui != null:
		_ui._show_toast("Smashed wooden crate into splinters.")


func _detonate_propane(collider: Node, hit_pos: Vector3) -> void:
	_shattered_ids[collider.get_instance_id()] = true
	if collider is StaticBody3D:
		for ch in collider.get_children():
			if ch is CollisionShape3D:
				(ch as CollisionShape3D).disabled = true
	var linked := String(collider.get_meta("linked_visual", ""))
	if linked != "" and collider.get_parent() != null:
		var vn := collider.get_parent().get_node_or_null(linked) as Node3D
		if vn != null:
			vn.visible = false
	# Raycast down onto floor/stone slab/terrain so blast scorch renders ON TOP of concrete pads
	var ground_p := hit_pos
	var ground_n := Vector3.UP
	var landed_scorch := false
	var space := get_world_3d().direct_space_state if get_world_3d() != null else null
	if space != null:
		var sq := PhysicsRayQueryParameters3D.create(hit_pos + Vector3(0.0, 0.65, 0.0), hit_pos - Vector3(0.0, 3.2, 0.0))
		if collider is CollisionObject3D:
			sq.exclude = [(collider as CollisionObject3D).get_rid()]
		var shit := space.intersect_ray(sq)
		if not shit.is_empty():
			ground_p = shit["position"] as Vector3
			ground_n = shit.get("normal", Vector3.UP)
			landed_scorch = true
	if not landed_scorch and _sampler != null and _origin != null:
		var wp := _origin.local_to_world(hit_pos)
		ground_p = _origin.world_to_local(Vector3(wp.x, _sampler.get_height(wp.x, wp.z) + 0.03, wp.z))
	_spawn_impact_mark(ground_p, ground_n, "blast_scorch", 3.6)
	_spawn_burst(hit_pos, Vector3.UP, Vector3.UP, "steel", 18)
	_spawn_burst(hit_pos, Vector3.UP, Vector3.UP, "dirt", 14)
	_spawn_dust_plume(hit_pos, Vector3.UP, _smoke_mat, 6, 0.55, 3.2, 1.65, 1.9)
	# Fiery expanding additive fireball puffs
	for _fi in range(7):
		var fmi := MeshInstance3D.new()
		var fqm := QuadMesh.new(); var fsz := randf_range(0.9, 1.85); fqm.size = Vector2(fsz, fsz)
		fmi.mesh = fqm; fmi.material_override = _fire_mat
		_debris_root.add_child(fmi)
		fmi.global_position = hit_pos + Vector3(randf_range(-0.45, 0.45), randf_range(0.15, 0.85), randf_range(-0.45, 0.45))
		var flife := randf_range(0.32, 0.56)
		_debris_list.append({
			"node": fmi,
			"kind": "puff",
			"vel": Vector3(randf_range(-1.6, 1.6), randf_range(2.2, 4.8), randf_range(-1.6, 1.6)),
			"ang": Vector3.ZERO,
			"life": flife,
			"max_life": flife,
			"start_scale": 0.65,
			"end_scale": 1.65,
			"floor_y": hit_pos.y - 3.0,
			"spark": true,
		})
	play_impact_sfx("explosion_propane.wav", hit_pos, 6.0, 0.05)

	var blast_lt := OmniLight3D.new()
	blast_lt.light_color = Color(1.0, 0.56, 0.16)
	blast_lt.light_energy = 26.0
	blast_lt.omni_range = 36.0
	add_child(blast_lt)
	blast_lt.global_position = hit_pos + Vector3(0.0, 0.9, 0.0)
	_flash_lights.append({"light": blast_lt, "t": 0.42, "max_t": 0.42, "base": 26.0})

	if _strain != null:
		_strain.add_strain(16.0)
	if _wildlife != null:
		_wildlife.alert_gunshot(hit_pos, 135.0)
	if _threats != null:
		_threats.alert_gunshot(hit_pos, 120.0)
	if _world != null and _world.player != null and _inventory != null:
		var d_p := _world.player.global_position.distance_to(hit_pos)
		if d_p < 7.5:
			_inventory.apply_hazard_damage(lerpf(42.0, 8.0, d_p / 7.5), 14.0, 0.0, "Propane Tank Blast")
	if _ui != null:
		_ui._show_toast("Propane detonation shook the valley!")


func _process(delta: float) -> void:
	# Animate flying organic debris, velocity-aligned sparks, and expanding dust plumes
	var keep_d: Array[Dictionary] = []
	for d in _debris_list:
		var n := d["node"] as Node3D
		if n == null or not is_instance_valid(n):
			continue
		var life := float(d["life"]) - delta
		if life <= 0.0:
			n.queue_free()
			continue
		d["life"] = life
		var max_life := maxf(0.05, float(d.get("max_life", 0.75)))
		var frac := clampf(1.0 - (life / max_life), 0.0, 1.0)
		var kind_s := String(d.get("kind", "solid"))
		var vel: Vector3 = d["vel"]

		if kind_s == "puff":
			vel *= maxf(0.0, 1.0 - 3.6 * delta)
			vel.y += 0.45 * delta
			n.global_position += vel * delta
			var ss := float(d.get("start_scale", 0.2))
			var es := float(d.get("end_scale", 0.9))
			n.scale = Vector3.ONE * lerpf(ss, es, 1.0 - pow(1.0 - frac, 2.0))
			if n is GeometryInstance3D:
				(n as GeometryInstance3D).transparency = clampf(pow(frac, 1.25), 0.0, 1.0)
			d["vel"] = vel
			keep_d.append(d)
			continue

		vel.y -= 14.0 * delta
		if kind_s == "spark":
			vel *= maxf(0.0, 1.0 - 1.4 * delta)
		n.global_position += vel * delta
		if kind_s == "spark" and vel.length_squared() > 0.25:
			var sp_up := Vector3.RIGHT if absf(vel.normalized().dot(Vector3.UP)) > 0.98 else Vector3.UP
			n.look_at(n.global_position + vel, sp_up)
			n.scale = (d.get("base_scale", Vector3.ONE) as Vector3) * Vector3(1.0, 1.0, clampf(1.0 - frac * 0.65, 0.25, 1.2))
		else:
			n.rotation += (d["ang"] as Vector3) * delta
		var fy := float(d["floor_y"])
		if _sampler != null and _origin != null and not bool(d["spark"]):
			var wp := _origin.local_to_world(n.global_position)
			fy = maxf(fy, _origin.world_to_local(Vector3(wp.x, _sampler.get_height(wp.x, wp.z) + 0.02, wp.z)).y)
		if n.global_position.y < fy:
			n.global_position.y = fy
			if bool(d.get("casing", false)) and not bool(d.get("bounced", false)):
				d["bounced"] = true
				play_impact_sfx("brass_casing.wav", n.global_position, -9.5, 0.14)
			vel.y = absf(vel.y) * (0.36 if bool(d.get("casing", false)) else 0.22)
			vel.x *= 0.54
			vel.z *= 0.54
			d["ang"] = (d["ang"] as Vector3) * 0.42
		d["vel"] = vel
		if life < 0.25 and kind_s != "spark" and n is GeometryInstance3D:
			(n as GeometryInstance3D).transparency = clampf(1.0 - life / 0.25, 0.0, 1.0)
		keep_d.append(d)
	_debris_list = keep_d

	# Fade explosion flash lights
	var keep_f: Array[Dictionary] = []
	for fl in _flash_lights:
		var lt := fl["light"] as OmniLight3D
		if lt == null or not is_instance_valid(lt):
			continue
		var t := float(fl["t"]) - delta
		if t <= 0.0:
			lt.queue_free()
			continue
		fl["t"] = t
		lt.light_energy = float(fl["base"]) * (t / float(fl["max_t"]))
		keep_f.append(fl)
	_flash_lights = keep_f

	# Emit white vapor puffs from punctured leaking propane tanks
	var keep_h: Array[Dictionary] = []
	for h in _hissing_tanks:
		var node := h["node"] as Node
		if node == null or not is_instance_valid(node) or _shattered_ids.has(node.get_instance_id()):
			continue
		var tm := float(h["timer"]) - delta
		if tm <= 0.0:
			continue
		h["timer"] = tm
		if randf() < delta * 14.0:
			var mi := MeshInstance3D.new()
			var qm := QuadMesh.new(); qm.size = Vector2(0.18, 0.18)
			mi.mesh = qm; mi.material_override = _smoke_mat
			_debris_root.add_child(mi)
			mi.global_position = (h["pos"] as Vector3) + (h["nrm"] as Vector3) * 0.08
			_debris_list.append({
				"node": mi,
				"kind": "puff",
				"vel": (h["nrm"] as Vector3) * randf_range(1.6, 3.0) + Vector3(0.0, 0.9, 0.0),
				"ang": Vector3.ZERO,
				"life": 0.45,
				"max_life": 0.45,
				"start_scale": 0.14,
				"end_scale": 0.48,
				"floor_y": (h["pos"] as Vector3).y - 2.0,
				"spark": true,
			})
		keep_h.append(h)
	_hissing_tanks = keep_h


func get_active_counts() -> Dictionary:
	return {"marks": _mark_queue.size(), "debris": _debris_list.size(), "shattered": _shattered_ids.size()}
