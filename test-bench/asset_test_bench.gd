class_name AssetTestBench
extends Node3D

## Interactive Alan Wake / Pacific NW Asset Comparison Test-Bench.
## Left side: Legacy stylized/low-poly (Quaternius / Kenney) baseline assets.
## Right side: Upgraded CC0 Photogrammetry / PBR HD assets (Poly Haven).

var _cam: Camera3D
var _yaw: float = 0.0
var _pitch: float = -0.14
var _speed: float = 8.0


func _ready() -> void:
	_setup_atmosphere()
	_setup_ground()
	_build_comparison_rows()
	_setup_camera()


func _setup_atmosphere() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	smat.sky_top_color = Color(0.025, 0.038, 0.062)
	smat.sky_horizon_color = Color(0.09, 0.12, 0.16)
	smat.ground_bottom_color = Color(0.015, 0.02, 0.025)
	smat.ground_horizon_color = Color(0.05, 0.06, 0.08)
	sky.sky_material = smat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.glow_intensity = 0.55
	env.glow_bloom = 0.22
	env.ssao_enabled = true
	env.ssil_enabled = true
	env.ssr_enabled = true
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.018
	env.volumetric_fog_albedo = Color(0.45, 0.52, 0.62)
	env.volumetric_fog_anisotropy = 0.65
	we.environment = env
	add_child(we)

	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-28.0, 35.0, 0.0)
	moon.light_color = Color(0.62, 0.75, 0.96)
	moon.light_energy = 0.85
	moon.shadow_enabled = true
	add_child(moon)


func _setup_ground() -> void:
	var mat_asphalt := ForestMaterials.load_pbr_material("asphalt_02", Vector2(28.0, 28.0), Color(0.32, 0.34, 0.36), 0.28, 0.0)
	mat_asphalt.roughness = 0.24
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(90.0, 90.0)
	floor_mi.mesh = pm
	floor_mi.material_override = mat_asphalt
	add_child(floor_mi)


func _add_label(pos: Vector3, txt: String, col: Color = Color(0.95, 0.92, 0.82)) -> void:
	var lbl := Label3D.new()
	lbl.text = txt
	lbl.position = pos
	lbl.pixel_size = 0.008
	lbl.font_size = 36
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = col
	add_child(lbl)


func _place_gltf_safe(path: String, pos: Vector3, scale_v: Vector3 = Vector3.ONE, rot_y: float = 0.0) -> Node3D:
	var ps: PackedScene = load(path)
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	inst.position = pos
	inst.scale = scale_v
	inst.rotation.y = rot_y
	add_child(inst)
	return inst


func _place_light(pos: Vector3, col: Color, energy: float, range_m: float = 14.0) -> void:
	var lt := OmniLight3D.new()
	lt.position = pos
	lt.light_color = col
	lt.light_energy = energy
	lt.omni_range = range_m
	lt.light_volumetric_fog_energy = 2.4
	lt.shadow_enabled = true
	add_child(lt)


func _build_comparison_rows() -> void:
	# --- LEFT (X < 0): LEGACY BASIC ASSETS ---
	_add_label(Vector3(-12.0, 6.5, -14.0), "LEGACY BASIC ASSETS (Quaternius / Kenney)", Color(1.0, 0.45, 0.35))
	for i in range(1, 3):
		var ps: PackedScene = load("res://assets/models/trees/PineTree_%d.fbx" % i)
		if ps != null:
			var t := ps.instantiate() as Node3D
			t.position = Vector3(-4.0 - float(i) * 4.2, 0.0, -14.0)
			t.scale = Vector3.ONE * 1.4
			add_child(t)
	var leg_norm: PackedScene = load("res://assets/models/trees/NormalTree_1.fbx")
	if leg_norm != null:
		var tn := leg_norm.instantiate() as Node3D
		tn.position = Vector3(-16.5, 0.0, -14.0); tn.scale = Vector3.ONE * 1.4; add_child(tn)
	var leg_birch: PackedScene = load("res://assets/models/trees/BirchTree_1.fbx")
	if leg_birch != null:
		var tb := leg_birch.instantiate() as Node3D
		tb.position = Vector3(-20.8, 0.0, -14.0); tb.scale = Vector3.ONE * 1.4; add_child(tb)
	_place_gltf_safe("res://assets/models/kenney/tent_smallOpen.glb", Vector3(-5.0, 0.0, -3.0), Vector3.ONE * 3.1, -0.4)
	_place_gltf_safe("res://assets/models/kenney/barrier-strong.glb", Vector3(-9.5, 0.0, -3.0), Vector3(3.4, 2.8, 2.8), 0.0)
	_place_gltf_safe("res://assets/models/kenney/log_stackLarge.glb", Vector3(-14.0, 0.0, -3.0), Vector3.ONE * 2.8, 0.3)
	_place_gltf_safe("res://assets/models/kenney/train-locomotive-c.glb", Vector3(-18.5, 0.0, -3.0), Vector3.ONE * 2.4, 0.4)
	_place_light(Vector3(-12.0, 4.5, -7.5), Color(0.85, 0.90, 1.0), 3.0, 24.0)

	# --- RIGHT (X > 0): ALAN WAKE HD ASSETS (Poly Haven CC0) ---
	_add_label(Vector3(16.0, 9.0, -8.5), "ALAN WAKE HD ASSETS (Poly Haven CC0)", Color(0.45, 0.95, 0.62))
	for i in range(1, 4):
		var m: Mesh = load("res://assets/models/trees_hd/baked/pnw_fir_%02d.res" % i)
		if m != null:
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.position = Vector3(4.5 + float(i) * 4.8, 0.0, -14.0)
			add_child(mi)
			_add_label(Vector3(4.5 + float(i) * 4.8, 2.6, -10.5), "pnw_fir_%02d" % i)
	for bi in range(1, 3):
		var bm: Mesh = load("res://assets/models/trees_hd/baked/pnw_broadleaf_%02d.res" % bi)
		if bm != null:
			var bmi := MeshInstance3D.new()
			bmi.mesh = bm
			bmi.position = Vector3(19.5 + float(bi) * 4.8, 0.0, -14.0)
			add_child(bmi)
			_add_label(Vector3(19.5 + float(bi) * 4.8, 2.6, -10.5), "pnw_broadleaf_%02d" % bi)
	for brm in range(1, 3):
		var bmesh: Mesh = load("res://assets/models/trees_hd/baked/pnw_birch_%02d.res" % brm)
		if bmesh != null:
			var brmi := MeshInstance3D.new()
			brmi.mesh = bmesh
			brmi.position = Vector3(29.5 + float(brm) * 4.6, 0.0, -14.0)
			add_child(brmi)
			_add_label(Vector3(29.5 + float(brm) * 4.6, 2.6, -10.5), "pnw_birch_%02d" % brm)
	var smesh: Mesh = load("res://assets/models/trees_hd/baked/pnw_sapling_01.res")
	if smesh != null:
		var smi := MeshInstance3D.new()
		smi.mesh = smesh
		smi.position = Vector3(7.0, 0.0, -9.2)
		add_child(smi)

	_place_gltf_safe("res://assets/models/forest/dead_tree_trunk_02/dead_tree_trunk_02.gltf", Vector3(3.5, 0.0, -8.5), Vector3.ONE * 1.4, 0.4)
	_place_gltf_safe("res://assets/models/forest/bark_debris_01/bark_debris_01.gltf", Vector3(11.0, 0.0, -8.5), Vector3.ONE * 1.5, 0.2)

	# Props showcase row (Z = -3.0 .. +2.0)
	_place_gltf_safe("res://assets/models/props_hd/street_lamp_01/street_lamp_01.gltf", Vector3(4.5, 0.0, -5.0), Vector3.ONE, 0.0)
	_place_light(Vector3(4.5, 4.6, -4.6), Color(1.0, 0.72, 0.36), 5.5, 18.0)

	_place_gltf_safe("res://assets/models/props_hd/concrete_road_barrier/concrete_road_barrier.gltf", Vector3(8.5, 0.0, -3.5), Vector3.ONE, 0.15)
	_place_gltf_safe("res://assets/models/props_hd/wooden_picnic_table/wooden_picnic_table.gltf", Vector3(13.0, 0.0, -3.5), Vector3.ONE, -0.2)
	_place_gltf_safe("res://assets/models/props_hd/wooden_barrels_01/wooden_barrels_01.gltf", Vector3(17.5, 0.0, -3.5), Vector3.ONE, 0.3)
	_place_gltf_safe("res://assets/models/props_hd/utility_box_02/utility_box_02.gltf", Vector3(21.0, 0.0, -3.5), Vector3.ONE, -0.3)

	# Close-up hero Alan Wake tabletop props at Z = +1.5
	_place_gltf_safe("res://assets/models/props_hd/wooden_bookshelf_worn/wooden_bookshelf_worn.gltf", Vector3(6.0, 0.0, 1.5), Vector3.ONE, 0.2)
	_place_gltf_safe("res://assets/models/props_hd/wooden_crate_02/wooden_crate_02.gltf", Vector3(9.0, 0.0, 1.5), Vector3.ONE * 1.2, 0.3)
	_place_gltf_safe("res://assets/models/props_hd/wooden_lantern_01/wooden_lantern_01.gltf", Vector3(9.0, 0.72, 1.5), Vector3.ONE * 1.3, 0.0)
	_place_light(Vector3(9.0, 1.05, 1.5), Color(1.0, 0.56, 0.20), 2.4, 7.0)

	_place_gltf_safe("res://assets/models/props_hd/vintage_flashlight/vintage_flashlight.gltf", Vector3(11.5, 0.05, 1.5), Vector3.ONE * 2.2, 0.4)
	_place_gltf_safe("res://assets/models/props_hd/binoculars/binoculars.gltf", Vector3(12.8, 0.05, 1.5), Vector3.ONE * 2.2, -0.3)
	_place_gltf_safe("res://assets/models/props_hd/boombox/boombox.gltf", Vector3(14.5, 0.02, 1.5), Vector3.ONE * 1.6, 0.1)
	_place_gltf_safe("res://assets/models/props_hd/bolt_action_rifle_7_62/bolt_action_rifle_7_62.gltf", Vector3(16.8, 0.15, 1.5), Vector3.ONE * 1.5, 0.0)
	_place_gltf_safe("res://assets/models/props_hd/industrial_caged_sconce/industrial_caged_sconce.gltf", Vector3(19.0, 0.6, 1.5), Vector3.ONE * 2.0, 0.0)
	_place_gltf_safe("res://assets/models/props_hd/industrial_pipe_lamp/industrial_pipe_lamp.gltf", Vector3(20.8, 0.6, 1.5), Vector3.ONE * 2.0, 0.0)
	_place_light(Vector3(14.0, 3.0, 3.0), Color(0.85, 0.92, 1.0), 3.0, 18.0)

	# Second showcase row (Z = +6.0): newly added Workshop, Outpost & Forestry CC0 props
	_place_gltf_safe("res://assets/models/props_hd/metal_office_desk/metal_office_desk.gltf", Vector3(6.5, 0.0, 6.0), Vector3.ONE, 0.0)
	_place_gltf_safe("res://assets/models/props_hd/television_02/television_02.gltf", Vector3(6.0, 0.79, 6.0), Vector3.ONE * 1.15, 0.2)
	_place_gltf_safe("res://assets/models/props_hd/service_pistol/service_pistol.gltf", Vector3(6.8, 0.82, 6.1), Vector3.ONE * 1.4, 0.5)
	_place_gltf_safe("res://assets/models/props_hd/long_life_food/long_life_food.gltf", Vector3(7.1, 0.79, 5.9), Vector3.ONE * 1.3, -0.2)
	_place_gltf_safe("res://assets/models/props_hd/modified_thermos/modified_thermos.gltf", Vector3(7.35, 0.79, 6.0), Vector3.ONE * 1.3, 0.0)
	_place_gltf_safe("res://assets/models/props_hd/painted_wooden_bench/painted_wooden_bench.gltf", Vector3(9.8, 0.0, 6.0), Vector3.ONE, 0.15)
	_place_gltf_safe("res://assets/models/props_hd/portable_welding_cart/portable_welding_cart.gltf", Vector3(12.2, 0.0, 6.0), Vector3.ONE, -0.2)
	_place_gltf_safe("res://assets/models/props_hd/old_drill_press/old_drill_press.gltf", Vector3(14.2, 0.0, 6.0), Vector3.ONE * 1.2, 0.1)
	_place_gltf_safe("res://assets/models/props_hd/hand_truck/hand_truck.gltf", Vector3(16.0, 0.0, 6.0), Vector3.ONE, -0.3)
	_place_gltf_safe("res://assets/models/props_hd/fire_hydrant/fire_hydrant.gltf", Vector3(17.8, 0.0, 6.0), Vector3.ONE * 1.2, 0.0)
	_place_gltf_safe("res://assets/models/props_hd/metal_trash_can/metal_trash_can.gltf", Vector3(19.4, 0.0, 6.0), Vector3.ONE, 0.25)
	_place_gltf_safe("res://assets/models/props_hd/propane_tank/propane_tank.gltf", Vector3(20.9, 0.0, 6.0), Vector3.ONE * 1.25, 0.0)
	_place_gltf_safe("res://assets/models/props_hd/sledgehammer_01/sledgehammer_01.gltf", Vector3(22.2, 0.75, 6.0), Vector3.ONE * 1.2, 0.0)
	_place_gltf_safe("res://assets/models/props_hd/rusted_spade_01/rusted_spade_01.gltf", Vector3(23.1, 0.55, 6.0), Vector3.ONE * 1.2, 0.0)
	_place_light(Vector3(14.5, 4.2, 8.2), Color(1.0, 0.84, 0.62), 4.2, 22.0)


func _setup_camera() -> void:
	_cam = Camera3D.new()
	_cam.far = 500.0
	_cam.fov = 58.0
	_cam.position = Vector3(0.0, 4.2, 12.5)
	add_child(_cam)
	_cam.look_at(Vector3(0.0, 2.5, -8.0), Vector3.UP)
	_cam.current = true
	var eul := _cam.rotation
	_yaw = eul.y
	_pitch = eul.x


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		_yaw -= mm.relative.x * 0.0022
		_pitch = clampf(_pitch - mm.relative.y * 0.0022, -1.4, 1.4)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		if not OS.has_environment("NO_MOUSE_CAPTURE"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and (event as InputEventKey).pressed:
		var ek := event as InputEventKey
		if ek.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	if _cam == null:
		return
	_cam.rotation = Vector3(_pitch, _yaw, 0.0)
	var mv := Vector3.ZERO
	if Input.is_key_pressed(KEY_W): mv -= _cam.global_transform.basis.z
	if Input.is_key_pressed(KEY_S): mv += _cam.global_transform.basis.z
	if Input.is_key_pressed(KEY_A): mv -= _cam.global_transform.basis.x
	if Input.is_key_pressed(KEY_D): mv += _cam.global_transform.basis.x
	if Input.is_key_pressed(KEY_E): mv += Vector3.UP
	if Input.is_key_pressed(KEY_Q): mv -= Vector3.UP
	if mv.length_squared() > 0.001:
		var boost := 2.5 if Input.is_key_pressed(KEY_SHIFT) else 1.0
		_cam.global_position += mv.normalized() * _speed * boost * delta
