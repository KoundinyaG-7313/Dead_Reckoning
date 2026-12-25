class_name CascadeWorldBuilder
extends Node3D

@export var world_seed: int = 4041994
@export var spawn_player: bool = true
@export var enable_cold_open: bool = true

var blueprint: WorldBlueprint
var sampler: TerrainSampler
var floating_origin: FloatingOrigin
var chunk_streamer: ChunkStreamer
var player: ThirdPersonPlayer
var last_preload_stats: Dictionary = {}

# Core World, Survival, Clock, Persistence, Audio & Diegetic Systems
var delta_store: ChunkDeltaStore
var inventory: SurvivalInventory
var clock_weather: WorldClockWeather
var diegetic_ui: DiegeticUIOverlays
var cold_open: ColdOpenSequence
var interaction: WorldInteractionController
var pause_menu: PauseMenuOverlay
var dev_harness: DevPlaytestHarness
var world_audio: WorldAudioController
var wildlife_system: WildlifeSystem
var radio_music: RadioMusicSystem
var strain_system: MentalStrainSystem
var threats_system: ThreatsSystem
var weapon_system: WeaponSystem
var surface_impacts: SurfaceImpactSystem
var finale_director: FinaleDirector
var setpiece_director: WorldSetpieceDirector
var sky3d: Node = null
var rain_particles: GPUParticles3D
var snow_particles: GPUParticles3D

var _tracked_nodes: Array = []
var _anim_elapsed: float = 0.0
var session_playtime_sec: float = 0.0
var _heat_check_timer: float = 0.0
var _near_stove_cached: bool = false


func _ready() -> void:
	var launch := SaveSlotManager.pending_launch
	if not launch.is_empty():
		if launch.has("seed"):
			world_seed = int(launch["seed"])
		if launch.has("skip_cold_open"):
			enable_cold_open = not bool(launch["skip_cold_open"])
	build_world()
	if not launch.is_empty():
		var mode: String = String(launch.get("mode", "new"))
		var slot_id: String = String(launch.get("slot_id", ""))
		SaveSlotManager.pending_launch = {}
		if (mode == "load" or mode == "continue") and slot_id != "":
			var spath: String = SaveSlotManager.get_slot_path(slot_id)
			load_world_snapshot(spath)


func build_world() -> Dictionary:
	_clear_children()

	blueprint = WorldBlueprint.new(world_seed)
	sampler = TerrainSampler.new(blueprint)

	_build_atmosphere_and_lighting()

	floating_origin = FloatingOrigin.new()
	floating_origin.name = "FloatingOrigin"
	add_child(floating_origin)

	chunk_streamer = ChunkStreamer.new()
	chunk_streamer.name = "ChunkStreamer"
	add_child(chunk_streamer)

	# Spawn near the Cold Open Crash Site right beside the passenger door on the wet highway shoulder
	var crash_yaw: float = float(blueprint.structures[0].get("yaw", 0.0)) if not blueprint.structures.is_empty() else 0.0
	var crash_off: Vector3 = Basis(Vector3.UP, crash_yaw) * Vector3(3.98, 0.0, -3.02)
	var spawn_world := Vector3(
		blueprint.crash_site_pos.x + crash_off.x,
		0.0,
		blueprint.crash_site_pos.z + crash_off.z
	)
	spawn_world.y = sampler.get_height(spawn_world.x, spawn_world.z) + 0.15

	floating_origin.set_origin_to_world_pos(spawn_world)
	chunk_streamer.setup(sampler, floating_origin, spawn_world)
	var preload_stats: Dictionary = chunk_streamer.preload_initial_chunks(spawn_world)
	last_preload_stats = preload_stats

	if spawn_player:
		_spawn_player_at_world(spawn_world)
		_setup_phase4_systems(spawn_world)

	if not DisplayServer.get_name().contains("headless"):
		print("[CascadeWorld] seed=%d blueprint=%dms preload_chunks=%d landmarks=%d foliage=%d wall=%dms world_spawn=%s" % [
			world_seed,
			blueprint.generation_ms,
			preload_stats.get("chunks_loaded", 0),
			chunk_streamer.get_active_landmark_count(),
			chunk_streamer.get_total_foliage_instances(),
			preload_stats.get("preload_wall_ms", 0),
			str(spawn_world),
		])
	return preload_stats


func get_player_world_position() -> Vector3:
	if player == null or floating_origin == null:
		return Vector3.ZERO
	return floating_origin.local_to_world(player.global_position)


func teleport_player_to_world(world_xz: Vector2) -> Vector3:
	var wy: float = sampler.get_height(world_xz.x, world_xz.y) + 0.25
	var target_world := Vector3(world_xz.x, wy, world_xz.y)
	chunk_streamer.clear_all_chunks()
	floating_origin.set_origin_to_world_pos(target_world)
	chunk_streamer.preload_initial_chunks(target_world)
	if player != null:
		var local_p: Vector3 = floating_origin.world_to_local(target_world)
		player.global_position = local_p
		if player.camera_pivot != null:
			player.camera_pivot.global_position = local_p + Vector3(0.0, 1.32, 0.0)
	return target_world


func save_world_snapshot(path: String = "user://detour_world_delta.json") -> Dictionary:
	if delta_store == null or player == null:
		return {"ok": false, "message": "World state unavailable."}
	var wp: Vector3 = get_player_world_position()
	delta_store.capture_runtime_state(wp, player.rotation.y, inventory, clock_weather, session_playtime_sec)
	var err: Error = delta_store.save_to_disk(path)
	if err == OK:
		return {"ok": true, "message": "Saved field log & state at (%.0f, %.0f)." % [wp.x, wp.z]}
	return {"ok": false, "message": "Save failed (error %d)." % err}


func load_world_snapshot(path: String = "user://detour_world_delta.json") -> Dictionary:
	if delta_store == null or player == null:
		return {"ok": false, "message": "World state unavailable."}
	if not delta_store.load_from_disk(path):
		return {"ok": false, "message": "No compatible saved world state found."}
	if delta_store.world_seed != world_seed:
		world_seed = delta_store.world_seed
		blueprint = WorldBlueprint.new(world_seed)
		sampler = TerrainSampler.new(blueprint)
		if chunk_streamer != null:
			chunk_streamer.clear_all_chunks()
			chunk_streamer.setup(sampler, floating_origin, Vector3.ZERO)
		if diegetic_ui != null:
			diegetic_ui.rebind_world_refs(blueprint, sampler, delta_store)
		if interaction != null:
			interaction._sampler = sampler
		if world_audio != null:
			world_audio._sampler = sampler
		if radio_music != null:
			radio_music._sampler = sampler
		if strain_system != null:
			strain_system._sampler = sampler
		if wildlife_system != null:
			wildlife_system._sampler = sampler
			wildlife_system._blueprint = blueprint
		if threats_system != null:
			threats_system._sampler = sampler
			threats_system._blueprint = blueprint
	session_playtime_sec = delta_store.playtime_sec
	var ps: Dictionary = delta_store.player_state
	if ps.has("world_pos") and (ps["world_pos"] as Array).size() >= 3:
		var pa: Array = ps["world_pos"]
		teleport_player_to_world(Vector2(float(pa[0]), float(pa[2])))
		player.set_initial_heading(float(ps.get("yaw", 0.0)))
	if inventory != null and not ps.is_empty():
		inventory.apply_save_dict(ps)
	if cold_open != null and (delta_store.cold_open_completed or (ps.has("world_pos") and not ps.is_empty())):
		cold_open.force_complete_immediately()
	var cs: Dictionary = delta_store.clock_state
	if clock_weather != null and not cs.is_empty():
		clock_weather.day_index = int(cs.get("day_index", 0))
		clock_weather.time_of_day_sec = float(cs.get("time_of_day_sec", 17.0 * 3600.0 + 42.0 * 60.0))
		clock_weather.weather = int(cs.get("weather", WorldClockWeather.WeatherState.HEAVY_RAIN))
		clock_weather.snow_cover = float(cs.get("snow_cover", 0.0))
		clock_weather.advance(0.0, get_node_or_null("MoonlightKey") as DirectionalLight3D, get_node_or_null("CanopySkyRim") as DirectionalLight3D, get_node_or_null("CascadeAtmosphere") as WorldEnvironment, rain_particles, snow_particles)
	if interaction != null:
		interaction._sync_all_active_landmarks()
		interaction._restore_dropped_bags()
		interaction._restore_dropped_items()
	if strain_system != null:
		strain_system.strain = clampf(float(delta_store.finale_state.get("mental_strain", 6.0)), 0.0, 100.0)
	return {"ok": true, "message": "Loaded saved field state (Schema v%d)." % ChunkDeltaStore.SAVE_SCHEMA_VERSION}


func _process(delta: float) -> void:
	if chunk_streamer == null:
		return
	_anim_elapsed += delta
	session_playtime_sec += delta
	for lm in chunk_streamer.get_active_landmarks():
		for b in lm["beacons"]:
			var pulse: float = pow(maxf(0.0, sin(_anim_elapsed * 1.45 + float(lm["id"]))), 3.0)
			var l: OmniLight3D = b["light"]
			var m: StandardMaterial3D = b["mat"]
			if is_instance_valid(l):
				l.light_energy = lerpf(0.8, float(b["base"]), pulse)
			if m != null:
				m.emission_energy_multiplier = lerpf(1.2, 9.5, pulse)
		for sw in lm["swaying"]:
			var n: Node3D = sw["node"]
			if is_instance_valid(n):
				var ph: float = float(sw["phase"])
				var sp: float = float(sw["speed"])
				var am: float = float(sw["amp"])
				n.rotation.z = sin(_anim_elapsed * sp + ph) * am
				n.rotation.x = cos(_anim_elapsed * sp * 0.73 + ph) * am * 0.55
		for fl in lm["flickers"]:
			var fl_l: OmniLight3D = fl["light"]
			if is_instance_valid(fl_l):
				var sp2: float = float(fl["speed"])
				var ph2: float = float(fl["phase"])
				var noise: float = sin(_anim_elapsed * sp2 + ph2) * 0.14 + sin(_anim_elapsed * sp2 * 2.41 + ph2 * 1.3) * 0.09
				fl_l.light_energy = float(fl["base"]) * (1.0 + noise)


func _physics_process(_delta: float) -> void:
	if player == null or floating_origin == null or chunk_streamer == null:
		return
	# Keep player inside the 64 km Cascade mountain rim so nobody falls off the terrain mesh
	var border_lim: float = WorldBlueprint.HALF_WORLD - 450.0
	var p_abs: Vector3 = floating_origin.local_to_world(player.global_position)
	if absf(p_abs.x) > border_lim or absf(p_abs.z) > border_lim:
		p_abs.x = clampf(p_abs.x, -border_lim, border_lim)
		p_abs.z = clampf(p_abs.z, -border_lim, border_lim)
		p_abs.y = maxf(p_abs.y, sampler.get_height(p_abs.x, p_abs.z) + 0.15)
		player.global_position = floating_origin.world_to_local(p_abs)
		player.velocity = Vector3.ZERO
	floating_origin.check_and_shift(player.global_position, _tracked_nodes)
	chunk_streamer.step_streaming(floating_origin.local_to_world(player.global_position))

	if clock_weather != null and inventory != null:
		var moon := get_node_or_null("MoonlightKey") as DirectionalLight3D
		var rim := get_node_or_null("CanopySkyRim") as DirectionalLight3D
		var env_n := get_node_or_null("CascadeAtmosphere") as WorldEnvironment
		var sim_hrs: float = clock_weather.advance(_delta, moon, rim, env_n, rain_particles, snow_particles)
		_heat_check_timer -= _delta
		if _heat_check_timer <= 0.0:
			_heat_check_timer = 0.25
			_near_stove_cached = _is_player_near_lit_stove(5.8)
		var near_stove: bool = _near_stove_cached
		var is_sheltered_now: bool = world_audio != null and world_audio.is_sheltered()
		var is_rain: bool = (clock_weather.weather == WorldClockWeather.WeatherState.DRIZZLE or clock_weather.weather == WorldClockWeather.WeatherState.HEAVY_RAIN or clock_weather.weather == WorldClockWeather.WeatherState.SLEET)
		var is_snow: bool = (clock_weather.weather == WorldClockWeather.WeatherState.WINTER_BLIZZARD or clock_weather.weather == WorldClockWeather.WeatherState.SLEET)
		inventory.step_simulation(_delta, sim_hrs, player.is_moving_now, player.is_sprinting_now, player.flashlight_enabled, clock_weather.ambient_cold_rate, near_stove, is_rain, is_snow, clock_weather.get_wind_speed(), player.current_slope_deg, is_sheltered_now)
		player.external_speed_mult = inventory.get_move_speed_multiplier()
		player.sprint_locked_by_injury = not inventory.can_sprint()
		player.limp_intensity = inventory.get_limp_intensity()
		var csum: Dictionary = inventory.get_clothing_summary()
		player.gear_traction_mult = float(csum.get("slope_traction", 1.0))
		player.max_climb_angle_deg = float(csum.get("max_climb_angle_deg", 46.0))
		var fl := inventory.get_flashlight_beam_params(_anim_elapsed)
		player.set_flashlight_diegetic(bool(fl["on"]), float(fl["energy"]), fl["color"])
		if inventory.health <= 0.0 and finale_director != null:
			finale_director.trigger_game_over()
		if player.rig != null:
			player.rig.set_bag_visuals(inventory.has_rucksack, inventory.has_duffel)
			player.rig.apply_clothing_visuals(inventory.equipped_gear, inventory.wetness)
		if player._fp_viewmodel != null:
			player._fp_viewmodel.apply_clothing_state(inventory.equipped_gear, inventory.wetness)

	if rain_particles != null and is_instance_valid(rain_particles):
		rain_particles.global_position = player.global_position + Vector3(0.0, 7.5, 0.0)
	if snow_particles != null and is_instance_valid(snow_particles):
		snow_particles.global_position = player.global_position + Vector3(0.0, 6.5, 0.0)


func _spawn_player_at_world(world_pos: Vector3) -> void:
	var player_ps: PackedScene = load("res://scenes/PlayerCharacter.tscn")
	if player_ps == null:
		push_error("[CascadeWorld] Missing res://scenes/PlayerCharacter.tscn")
		return
	player = player_ps.instantiate() as ThirdPersonPlayer
	var local_pos: Vector3 = floating_origin.world_to_local(world_pos)
	player.position = local_pos
	add_child(player)
	if player.camera != null:
		player.camera.far = 900.0
	var look_target: Vector3 = blueprint.crash_site_pos
	var yaw: float = atan2(-(look_target.x - world_pos.x), -(look_target.z - world_pos.z))
	player.set_initial_heading(yaw)
	_tracked_nodes = [player]


func _setup_phase4_systems(spawn_world: Vector3) -> void:
	delta_store = ChunkDeltaStore.new(world_seed, WorldBlueprint.WORLD_SIZE)
	inventory = SurvivalInventory.new()
	clock_weather = WorldClockWeather.new()
	if chunk_streamer != null and chunk_streamer._terrain_material != null:
		clock_weather.bind_terrain_material(chunk_streamer._terrain_material)
	if sky3d != null:
		clock_weather.bind_sky3d(sky3d)

	_build_weather_particles()

	diegetic_ui = DiegeticUIOverlays.new()
	diegetic_ui.name = "DiegeticUIOverlays"
	add_child(diegetic_ui)
	diegetic_ui.setup(player, inventory, clock_weather, delta_store, blueprint, sampler, floating_origin)

	interaction = WorldInteractionController.new()
	interaction.name = "WorldInteractionController"
	add_child(interaction)
	interaction.setup(self, player, inventory, delta_store, clock_weather, diegetic_ui, rain_particles, snow_particles)

	world_audio = WorldAudioController.new()
	world_audio.name = "WorldAudioController"
	add_child(world_audio)
	world_audio.setup(player, sampler, floating_origin, clock_weather, inventory, delta_store)

	wildlife_system = WildlifeSystem.new()
	wildlife_system.name = "WildlifeSystem"
	add_child(wildlife_system)
	wildlife_system.setup(self, sampler, floating_origin, blueprint, world_audio)
	_tracked_nodes.append(wildlife_system)

	radio_music = RadioMusicSystem.new()
	radio_music.name = "RadioMusicSystem"
	add_child(radio_music)
	radio_music.setup(player, inventory, delta_store, clock_weather, sampler, floating_origin, world_audio)

	strain_system = MentalStrainSystem.new()
	strain_system.name = "MentalStrainSystem"
	add_child(strain_system)
	strain_system.setup(player, inventory, delta_store, clock_weather, sampler, floating_origin, world_audio, radio_music)
	radio_music.set_strain_system(strain_system)

	threats_system = ThreatsSystem.new()
	threats_system.name = "ThreatsSystem"
	add_child(threats_system)
	threats_system.setup(player, inventory, delta_store, sampler, floating_origin, strain_system, world_audio, radio_music)
	world_audio.bind_threats_system(threats_system, blueprint)

	weapon_system = WeaponSystem.new()
	weapon_system.name = "WeaponSystem"
	add_child(weapon_system)
	weapon_system.setup(player, inventory, wildlife_system, threats_system, diegetic_ui)
	weapon_system.set_strain_system(strain_system)

	surface_impacts = SurfaceImpactSystem.new()
	surface_impacts.name = "SurfaceImpactSystem"
	add_child(surface_impacts)
	surface_impacts.setup(self, floating_origin, sampler, inventory, strain_system, wildlife_system, threats_system, diegetic_ui)
	_tracked_nodes.append(surface_impacts)
	_tracked_nodes.append(weapon_system)
	weapon_system.set_impact_system(surface_impacts)
	interaction.set_impact_system(surface_impacts)

	finale_director = FinaleDirector.new()
	finale_director.name = "FinaleDirector"
	add_child(finale_director)
	finale_director.setup(self, player, inventory, delta_store, clock_weather, radio_music, strain_system, threats_system, diegetic_ui, get_node_or_null("CascadeAtmosphere") as WorldEnvironment)

	diegetic_ui.bind_late_systems(radio_music, strain_system, threats_system)
	interaction.bind_late_systems(radio_music, strain_system, finale_director)

	setpiece_director = WorldSetpieceDirector.new()
	setpiece_director.name = "WorldSetpieceDirector"
	add_child(setpiece_director)
	setpiece_director.setup(self, player, delta_store, floating_origin, blueprint, world_audio, radio_music, threats_system, wildlife_system, diegetic_ui)

	player.landed_heavy.connect(func(spd: float):
		inventory.apply_fall_damage(spd)
		if world_audio != null:
			world_audio.on_player_landed_heavy(spd)
	)

	var skip_co: bool = (not enable_cold_open) or OS.has_environment("SKIP_COLD_OPEN") or DisplayServer.get_name().contains("headless")
	cold_open = ColdOpenSequence.new()
	cold_open.name = "ColdOpenSequence"
	add_child(cold_open)
	var crash_local: Vector3 = floating_origin.world_to_local(blueprint.crash_site_pos)
	var exit_local: Vector3 = floating_origin.world_to_local(spawn_world)
	cold_open.setup(player, inventory, delta_store, crash_local, exit_local, skip_co, world_audio)
	cold_open.cold_open_finished.connect(func(_sec: float, _hp: float):
		SaveSlotManager.save_to_slot("autosave", self)
	)

	pause_menu = PauseMenuOverlay.new()
	pause_menu.name = "PauseMenuOverlay"
	add_child(pause_menu)
	pause_menu.setup(self)

	if OS.is_debug_build():
		dev_harness = DevPlaytestHarness.new()
		dev_harness.name = "DevPlaytestHarness"
		add_child(dev_harness)
		dev_harness.setup(self)

	# Sync Sky3D, lights, fog, and weather particles immediately on frame 1
	clock_weather.advance(0.0, get_node_or_null("MoonlightKey") as DirectionalLight3D, get_node_or_null("CanopySkyRim") as DirectionalLight3D, get_node_or_null("CascadeAtmosphere") as WorldEnvironment, rain_particles, snow_particles)
	var gs := GameSettingsService.get_service()
	gs.apply_audio_settings()
	gs.apply_graphics_to_world(self)
	if not gs.settings_changed.is_connected(_on_world_settings_changed):
		gs.settings_changed.connect(_on_world_settings_changed)
	if not tree_exiting.is_connected(_on_world_exiting):
		tree_exiting.connect(_on_world_exiting)


func _on_world_settings_changed() -> void:
	GameSettingsService.get_service().apply_graphics_to_world(self)


func _on_world_exiting() -> void:
	var gs := GameSettingsService.get_service()
	if gs.settings_changed.is_connected(_on_world_settings_changed):
		gs.settings_changed.disconnect(_on_world_settings_changed)


func _is_player_near_lit_stove(radius_m: float) -> bool:
	if player == null or chunk_streamer == null:
		return false
	var pp: Vector3 = player.global_position
	var r2: float = radius_m * radius_m
	for lm in chunk_streamer.get_active_landmarks():
		var lnode: Variant = lm.get("node", null)
		if lnode == null or not is_instance_valid(lnode):
			continue
		var lnode3 := lnode as Node3D
		if lnode3 == null or lnode3.global_position.distance_squared_to(pp) > (radius_m + 22.0) * (radius_m + 22.0):
			continue
		var stack: Array[Node] = [lnode3]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is Node3D and cur.has_meta("interact_type") and String(cur.get_meta("interact_type")) == "stove":
				if (cur as Node3D).global_position.distance_squared_to(pp) <= r2:
					return true
			for ch in cur.get_children():
				stack.append(ch)
	return false


func _build_weather_particles() -> void:
	rain_particles = GPUParticles3D.new()
	rain_particles.name = "RainParticles"
	rain_particles.amount = 750
	rain_particles.lifetime = 0.85
	var pmat_r := ParticleProcessMaterial.new()
	pmat_r.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat_r.emission_box_extents = Vector3(13.0, 2.0, 13.0)
	pmat_r.direction = Vector3(0.08, -1.0, 0.04)
	pmat_r.initial_velocity_min = 13.0
	pmat_r.initial_velocity_max = 17.0
	pmat_r.gravity = Vector3(0.5, -11.0, 0.3)
	rain_particles.process_material = pmat_r
	var r_mesh := BoxMesh.new(); r_mesh.size = Vector3(0.004, 0.24, 0.004)
	var r_mat := StandardMaterial3D.new()
	r_mat.albedo_color = Color(0.58, 0.68, 0.80, 0.14)
	r_mat.roughness = 0.22
	r_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	r_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	r_mesh.material = r_mat
	rain_particles.draw_pass_1 = r_mesh
	rain_particles.emitting = true
	add_child(rain_particles)

	snow_particles = GPUParticles3D.new()
	snow_particles.name = "SnowParticles"
	snow_particles.amount = 640
	snow_particles.lifetime = 3.2
	var pmat_s := ParticleProcessMaterial.new()
	pmat_s.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat_s.emission_box_extents = Vector3(15.0, 2.0, 15.0)
	pmat_s.direction = Vector3(0.24, -1.0, 0.14)
	pmat_s.initial_velocity_min = 1.6
	pmat_s.initial_velocity_max = 2.9
	pmat_s.gravity = Vector3(0.5, -1.3, 0.3)
	snow_particles.process_material = pmat_s
	var s_mesh := BoxMesh.new(); s_mesh.size = Vector3(0.025, 0.025, 0.025)
	var s_mat := StandardMaterial3D.new()
	s_mat.albedo_color = Color(0.84, 0.88, 0.94, 0.52)
	s_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s_mat.roughness = 0.75
	s_mesh.material = s_mat
	snow_particles.draw_pass_1 = s_mesh
	snow_particles.emitting = false
	add_child(snow_particles)


func _clear_children() -> void:
	_tracked_nodes.clear()
	sky3d = null
	for c in get_children():
		remove_child(c)
		c.queue_free()


func _build_atmosphere_and_lighting() -> void:
	var env: Environment = null
	var sky3d_script: Script = ResourceLoader.load("res://addons/sky_3d/src/Sky3D.gd") as Script
	if sky3d_script != null:
		var s3d := sky3d_script.new() as WorldEnvironment
		if s3d != null:
			s3d.name = "CascadeAtmosphere"
			add_child(s3d)
			sky3d = s3d
			env = s3d.environment

	if env == null:
		# Fallback if Sky3D addon is missing or disabled
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.016, 0.026, 0.050)
		sky_mat.sky_horizon_color = Color(0.058, 0.088, 0.132)
		var sky := Sky.new()
		sky.sky_material = sky_mat
		env = Environment.new()
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_color = Color(0.14, 0.20, 0.29)
		env.ambient_light_energy = 0.72
		var we := WorldEnvironment.new()
		we.name = "CascadeAtmosphere"
		we.environment = env
		add_child(we)

		var moon := DirectionalLight3D.new()
		moon.name = "MoonlightKey"
		moon.rotation_degrees = Vector3(-34.0, 128.0, 0.0)
		moon.light_color = Color(0.56, 0.70, 0.96)
		moon.light_energy = 0.98
		moon.shadow_enabled = true
		moon.shadow_bias = 0.05
		moon.shadow_normal_bias = 1.5
		moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		moon.directional_shadow_blend_splits = true
		moon.directional_shadow_max_distance = 120.0
		add_child(moon)

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.15
	env.tonemap_white = 4.6

	env.ssao_enabled = true
	env.ssao_radius = 1.25
	env.ssao_intensity = 1.65
	env.ssao_power = 1.55

	env.ssil_enabled = true
	env.ssil_radius = 5.0
	env.ssil_intensity = 1.25
	env.ssil_sharpness = 0.88

	env.ssr_enabled = true
	env.ssr_max_steps = 56
	env.ssr_fade_in = 0.12
	env.ssr_fade_out = 2.2
	env.ssr_depth_tolerance = 0.25

	env.sdfgi_enabled = false
	env.sdfgi_use_occlusion = false
	env.sdfgi_read_sky_light = true
	env.sdfgi_bounce_feedback = 0.45
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.85
	env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT

	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_intensity = 0.28
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.25

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0042
	env.fog_light_color = Color(0.105, 0.160, 0.235)
	env.fog_light_energy = 0.92
	env.fog_sky_affect = 0.42
	env.fog_height = 8.5
	env.fog_height_density = 0.032

	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.018
	env.volumetric_fog_albedo = Color(0.26, 0.37, 0.50)
	env.volumetric_fog_emission = Color(0.012, 0.022, 0.036)
	env.volumetric_fog_anisotropy = 0.68
	env.volumetric_fog_length = 125.0
	env.volumetric_fog_detail_spread = 2.2

	var rim := DirectionalLight3D.new()
	rim.name = "CanopySkyRim"
	rim.rotation_degrees = Vector3(-48.0, -44.0, 0.0)
	rim.light_color = Color(0.26, 0.36, 0.52)
	rim.light_energy = 0.32
	rim.shadow_enabled = false
	add_child(rim)
