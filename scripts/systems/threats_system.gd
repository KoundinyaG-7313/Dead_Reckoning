class_name ThreatsSystem
extends Node3D

## Blight Threats & Woodland Beings Controller.
## Strictly keeps the two horrors separate — zero self-generated geometry or audio:
## - BLIGHT TENDRILS (dry infected biomes only): CC0 root_cluster_01 / single_root / dry_branches_medium_01
##   darkened with sulfur-ochre tint. Clear 1.1s shudder/hiss telegraph, paused by warmth/torch/Green Islands.
## - WOODLAND BEINGS (independent, ambiguous): CC0 base_body_anim.glb scaled tall & narrow (2.5m sapling
##   silhouette), matte wet-bark charcoal. Tier 0–1 passive treeline sightings; Tier 2 stalking; Tier 3 pursuit.

signal threat_caption(speaker: String, text: String)

const ROOT_CLUSTER_PATH: String = "res://assets/models/forest/root_cluster_01/root_cluster_01.gltf"
const SINGLE_ROOT_PATH: String = "res://assets/models/forest/single_root/single_root.gltf"
const DRY_BRANCH_PATH: String = "res://assets/models/forest/dry_branches_medium_01/dry_branches_medium_01.gltf"
const BEING_BODY_PATH: String = "res://assets/characters/base_body_anim.glb"
const CLICK_SFX_PATH: String = "res://assets/audio/sfx/compass_click.ogg"
const HISS_SFX_PATH: String = "res://assets/audio/sfx/radio_squelch/Electromagnetic_Car_Dashboard_Loop_Mono_Elektrousi_03.wav"
const DRONE_SFX_PATH: String = "res://assets/audio/sfx/van_warning/Vehicle_Car_Warning_Interior_Loop_Mono_02.wav"

const BLIGHT_BIOMES: Array[int] = [
	BiomeRegistry.Id.PALE_BONEWOOD,
	BiomeRegistry.Id.MYCORRHIZAL_SINKHOLE,
	BiomeRegistry.Id.SULFUR_RAVINE,
	BiomeRegistry.Id.BURN_SCAR,
	BiomeRegistry.Id.FISSURE_SCAR,
	BiomeRegistry.Id.PETRIFIED_TIMBER_STAND,
]

var active_tendrils: Array[Dictionary] = []
var active_beings: Array[Dictionary] = []
var finale_ring_active: bool = false

var _player: ThirdPersonPlayer
var _inventory: SurvivalInventory
var _delta_store: ChunkDeltaStore
var _sampler: TerrainSampler
var _origin: FloatingOrigin
var _strain: MentalStrainSystem
var _world_audio: WorldAudioController
var _radio_music: RadioMusicSystem

var _root_ps: PackedScene = null
var _branch_ps: PackedScene = null
var _being_ps: PackedScene = null
var _click_clip: AudioStream = null
var _hiss_clip: AudioStream = null
var _drone_clip: AudioStream = null

var _tendril_spawn_timer: float = 4.0
var _being_spawn_timer: float = 18.0
var _being_attack_cooldown: float = 0.0
var _mat_blight_dark: StandardMaterial3D
var _mat_being_bark: StandardMaterial3D


func setup(
	p_player: ThirdPersonPlayer,
	p_inventory: SurvivalInventory,
	p_delta_store: ChunkDeltaStore,
	p_sampler: TerrainSampler,
	p_origin: FloatingOrigin,
	p_strain: MentalStrainSystem,
	p_world_audio: WorldAudioController,
	p_radio_music: RadioMusicSystem
) -> void:
	_player = p_player
	_inventory = p_inventory
	_delta_store = p_delta_store
	_sampler = p_sampler
	_origin = p_origin
	_strain = p_strain
	_world_audio = p_world_audio
	_radio_music = p_radio_music

	_root_ps = ResourceLoader.load(SINGLE_ROOT_PATH) as PackedScene
	if _root_ps == null:
		_root_ps = ResourceLoader.load(ROOT_CLUSTER_PATH) as PackedScene
	_branch_ps = ResourceLoader.load(DRY_BRANCH_PATH) as PackedScene
	_being_ps = ResourceLoader.load(BEING_BODY_PATH) as PackedScene
	_click_clip = ResourceLoader.load(CLICK_SFX_PATH) as AudioStream
	_hiss_clip = ResourceLoader.load(HISS_SFX_PATH) as AudioStream
	_drone_clip = ResourceLoader.load(DRONE_SFX_PATH) as AudioStream

	_mat_blight_dark = StandardMaterial3D.new()
	_mat_blight_dark.albedo_color = Color(0.24, 0.21, 0.12)
	_mat_blight_dark.roughness = 0.88
	_mat_blight_dark.emission_enabled = true
	_mat_blight_dark.emission = Color(0.26, 0.20, 0.04)
	_mat_blight_dark.emission_energy_multiplier = 0.18

	_mat_being_bark = StandardMaterial3D.new()
	_mat_being_bark.albedo_color = Color(0.055, 0.058, 0.062)
	_mat_being_bark.roughness = 0.96
	_mat_being_bark.metallic = 0.0

	if _strain != null and not _strain.hallucination_glimpse_requested.is_connected(_on_hallucination_glimpse):
		_strain.hallucination_glimpse_requested.connect(_on_hallucination_glimpse)


func _on_hallucination_glimpse(world_pos: Vector3) -> void:
	if active_beings.size() >= 2:
		return
	spawn_woodland_being(world_pos, true)


func spawn_blight_tendril(world_pos: Vector3) -> Node3D:
	if _origin == null or _root_ps == null:
		return null
	var local_p: Vector3 = _origin.world_to_local(world_pos)
	var holder := Node3D.new()
	holder.name = "BlightTendril_%d" % Time.get_ticks_msec()
	holder.position = local_p
	add_child(holder)

	var inst := _root_ps.instantiate() as Node3D
	inst.scale = Vector3(1.15, 0.65, 1.15)
	holder.add_child(inst)
	if _branch_ps != null:
		var br := _branch_ps.instantiate() as Node3D
		br.position = Vector3(0.0, 0.15, 0.0)
		br.rotation = Vector3(0.42, randf_range(0.0, TAU), 0.18)
		br.scale = Vector3(0.75, 1.25, 0.75)
		holder.add_child(br)
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh != null:
			for s in range(m.mesh.get_surface_count()):
				m.set_surface_override_material(s, _mat_blight_dark)

	var sfx := AudioStreamPlayer3D.new()
	sfx.bus = &"Threats" if AudioServer.get_bus_index("Threats") >= 0 else &"Master"
	sfx.unit_size = 7.0
	sfx.max_distance = 24.0
	sfx.volume_db = -8.0
	if _hiss_clip != null:
		sfx.stream = _hiss_clip
	holder.add_child(sfx)

	var rec := {
		"node": holder,
		"world_pos": world_pos,
		"state": "coiled", # coiled -> warning -> lash -> recover
		"timer": 0.0,
		"base_yaw": randf_range(0.0, TAU),
		"sfx": sfx,
	}
	active_tendrils.append(rec)
	return holder


func spawn_woodland_being(world_pos: Vector3, is_glimpse: bool = false, force_ring_mode: bool = false) -> Node3D:
	if _origin == null or _being_ps == null:
		return null
	var local_p: Vector3 = _origin.world_to_local(world_pos)
	var holder := Node3D.new()
	holder.name = "WoodlandBeing_%d" % Time.get_ticks_msec()
	holder.position = local_p
	add_child(holder)

	var inst := _being_ps.instantiate() as Node3D
	# Tall, narrow ~2.5m pine-sapling silhouette matching Earl Becker's 1989 ledger
	inst.scale = Vector3(0.84, 1.42, 0.84)
	inst.rotation.y = PI
	holder.add_child(inst)

	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh != null:
			for s in range(m.mesh.get_surface_count()):
				m.set_surface_override_material(s, _mat_being_bark)

	var ap: AnimationPlayer = null
	var aps := inst.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		ap = aps[0] as AnimationPlayer
		if ap.has_animation("idle"):
			ap.play("idle")

	var sfx := AudioStreamPlayer3D.new()
	sfx.bus = &"Threats" if AudioServer.get_bus_index("Threats") >= 0 else &"Master"
	sfx.unit_size = 11.0
	sfx.max_distance = 48.0
	sfx.volume_db = -10.0
	if _drone_clip != null:
		sfx.stream = _drone_clip
	sfx.pitch_scale = 0.36
	holder.add_child(sfx)

	var tier: int = _delta_store.relay_escalation_tier if _delta_store != null else 0
	var mode: String = "ring" if force_ring_mode else ("glimpse" if is_glimpse else ("pursue" if tier >= 3 else ("stalk" if tier == 2 else "observe")))
	var rec := {
		"node": holder,
		"anim": ap,
		"sfx": sfx,
		"world_pos": world_pos,
		"mode": mode,
		"gaze_sec": 0.0,
		"life": 3.2 if is_glimpse else 32.0,
		"hit_done": false,
		"tap_timer": 4.5,
	}
	active_beings.append(rec)
	if not is_glimpse and _delta_store != null:
		_delta_store.finale_state["being_sightings"] = int(_delta_store.finale_state.get("being_sightings", 0)) + 1
	return holder


func spawn_hf01_perimeter_ring(center_world: Vector3, radius_m: float = 16.5, count: int = 4) -> void:
	finale_ring_active = true
	clear_all_beings()
	for i in range(count):
		var ang: float = (TAU / float(count)) * float(i) + 0.35
		var wx: float = center_world.x + cos(ang) * radius_m
		var wz: float = center_world.z + sin(ang) * radius_m
		var wy: float = _sampler.get_height(wx, wz) if _sampler != null else center_world.y
		spawn_woodland_being(Vector3(wx, wy, wz), false, true)


func clear_all_beings() -> void:
	for b in active_beings:
		var n: Node3D = b.get("node", null)
		if n != null and is_instance_valid(n):
			n.queue_free()
	active_beings.clear()


func get_active_counts() -> Dictionary:
	return {"tendrils": active_tendrils.size(), "beings": active_beings.size()}


func _physics_process(delta: float) -> void:
	if _player == null or _sampler == null or _origin == null or _delta_store == null:
		return
	if _being_attack_cooldown > 0.0:
		_being_attack_cooldown -= delta

	var p_world := _origin.local_to_world(_player.global_position)
	var sp := _sampler.sample_point(p_world.x, p_world.z)
	var bid: int = int(sp.get("biome_id", 0))
	var tier: int = _delta_store.relay_escalation_tier

	_step_tendril_spawning(delta, p_world, bid)
	_step_tendrils(delta, p_world)
	_step_being_spawning(delta, p_world, bid, tier)
	_step_beings(delta, p_world, tier)


func _step_tendril_spawning(delta: float, p_world: Vector3, bid: int) -> void:
	if not BLIGHT_BIOMES.has(bid):
		return
	if active_tendrils.size() >= 4:
		return
	_tendril_spawn_timer -= delta
	if _tendril_spawn_timer > 0.0:
		return
	_tendril_spawn_timer = randf_range(7.0, 12.0)
	var ang := randf_range(0.0, TAU)
	var d := randf_range(9.0, 18.0)
	var wx := p_world.x + cos(ang) * d
	var wz := p_world.z + sin(ang) * d
	var tsp := _sampler.sample_point(wx, wz)
	if BLIGHT_BIOMES.has(int(tsp.get("biome_id", -1))):
		spawn_blight_tendril(Vector3(wx, _sampler.get_height(wx, wz), wz))


func _step_tendrils(delta: float, p_world: Vector3) -> void:
	var forward_dir := -Basis(Vector3.UP, _player.rotation.y).z.normalized()
	var safe_warm := (_inventory != null and _inventory.warmth > 95.0)
	var keep: Array[Dictionary] = []

	for t in active_tendrils:
		var node: Node3D = t["node"]
		if node == null or not is_instance_valid(node):
			continue
		var wp: Vector3 = t["world_pos"]
		var local_p := _origin.world_to_local(wp)
		node.position = local_p
		var to_player := p_world - wp
		var dist := Vector2(to_player.x, to_player.z).length()
		if dist > 48.0:
			node.queue_free()
			continue

		var to_tendril_xz := Vector3(-to_player.x, 0.0, -to_player.z).normalized()
		var flashed := _player.flashlight_enabled and dist < 11.0 and forward_dir.dot(to_tendril_xz) > 0.84
		var state := String(t["state"])
		t["timer"] = float(t["timer"]) + delta

		match state:
			"coiled":
				node.scale = node.scale.lerp(Vector3(1.0, 0.85, 1.0), delta * 4.0)
				node.rotation.y = float(t["base_yaw"])
				if dist < 5.2 and not safe_warm and not flashed:
					t["state"] = "warning"
					t["timer"] = 0.0
					var sfx := t["sfx"] as AudioStreamPlayer3D
					if sfx != null and sfx.stream != null:
						sfx.pitch_scale = 0.62
						sfx.play()
					threat_caption.emit("BLIGHT TENDRIL", "Dry sulfur roots hiss and uncoil along the ground")
			"warning":
				if safe_warm or flashed:
					t["state"] = "recover"
					t["timer"] = 0.0
				else:
					var sh := sin(float(t["timer"]) * 34.0) * 0.14
					node.scale = Vector3(1.08, 1.38 + absf(sh), 1.08)
					node.rotation.z = sh
					if float(t["timer"]) >= 1.1:
						t["state"] = "lash"
						t["timer"] = 0.0
			"lash":
				node.scale = Vector3(1.25, 1.75, 1.25)
				if dist < 2.6 and not safe_warm and float(t["timer"]) < 0.25:
					if _inventory != null:
						_inventory.apply_hazard_damage(10.0, 18.0, 0.0, "Blight Tendril Lash")
					if _strain != null:
						_strain.add_strain(8.0)
					if _delta_store != null:
						_delta_store.finale_state["blight_hits"] = int(_delta_store.finale_state.get("blight_hits", 0)) + 1
					t["timer"] = 0.26
				if float(t["timer"]) >= 0.45:
					t["state"] = "recover"
					t["timer"] = 0.0
			"recover":
				node.rotation.z = lerpf(node.rotation.z, 0.0, delta * 5.0)
				node.scale = node.scale.lerp(Vector3(0.9, 0.62, 0.9), delta * 3.0)
				if float(t["timer"]) >= 2.8:
					t["state"] = "coiled"
					t["timer"] = 0.0
		keep.append(t)
	active_tendrils = keep


func _step_being_spawning(delta: float, p_world: Vector3, bid: int, tier: int) -> void:
	if finale_ring_active or bid == BiomeRegistry.Id.GREEN_ISLAND:
		return
	if active_beings.size() >= (2 if tier >= 3 else 1):
		return
	_being_spawn_timer -= delta
	if _being_spawn_timer > 0.0:
		return
	_being_spawn_timer = lerpf(58.0, 22.0, float(tier) / 3.0)
	var dist := randf_range(34.0, 52.0) if tier <= 1 else randf_range(22.0, 34.0)
	var ang := _player.rotation.y + (randf_range(-0.95, 0.95) if tier <= 1 else randf_range(1.6, 4.6))
	var wx := p_world.x - sin(ang) * dist
	var wz := p_world.z - cos(ang) * dist
	spawn_woodland_being(Vector3(wx, _sampler.get_height(wx, wz), wz), false, false)


func _step_beings(delta: float, p_world: Vector3, tier: int) -> void:
	var forward_dir := -Basis(Vector3.UP, _player.rotation.y).z.normalized()
	var radio_mask: float = _radio_music.current_masking_factor if _radio_music != null else 0.0
	var keep: Array[Dictionary] = []

	for b in active_beings:
		var node: Node3D = b["node"]
		if node == null or not is_instance_valid(node):
			continue
		var wp: Vector3 = b["world_pos"]
		var mode := String(b["mode"])
		b["life"] = float(b["life"]) - delta
		var to_b := wp - p_world
		var dist := Vector2(to_b.x, to_b.z).length()
		var dir_to_b := Vector3(to_b.x, 0.0, to_b.z).normalized() if dist > 0.01 else Vector3.FORWARD
		var looked_at := forward_dir.dot(dir_to_b) > 0.85
		var ap: AnimationPlayer = b["anim"]

		# Face player calmly
		if dist > 0.25:
			node.rotation.y = atan2(-(p_world.x - wp.x), -(p_world.z - wp.z))

		if mode == "ring":
			# Slowly step inward during HF-01 climax without attacking
			if dist > 10.5:
				wp -= dir_to_b * (0.45 * delta)
				wp.y = _sampler.get_height(wp.x, wp.z)
				if ap != null and ap.has_animation("walk") and ap.current_animation != "walk":
					ap.play("walk")
			elif ap != null and ap.has_animation("idle") and ap.current_animation != "idle":
				ap.play("idle")
			b["world_pos"] = wp
			node.position = _origin.world_to_local(wp)
			keep.append(b)
			continue

		if float(b["life"]) <= 0.0 or dist > 85.0:
			node.queue_free()
			continue

		if mode == "glimpse":
			if looked_at:
				b["gaze_sec"] = float(b["gaze_sec"]) + delta
			if float(b["gaze_sec"]) > 0.45:
				node.queue_free()
				continue
			node.position = _origin.world_to_local(wp)
			keep.append(b)
			continue

		# Ambient triple guy-wire tap warning
		b["tap_timer"] = float(b["tap_timer"]) - delta
		if float(b["tap_timer"]) <= 0.0:
			b["tap_timer"] = randf_range(9.0, 15.0)
			if _world_audio != null:
				_world_audio.play_world_sfx_3d("compass_click", node.position, -9.0)

		if mode == "observe":
			if looked_at and _player.flashlight_enabled and dist < 44.0:
				b["gaze_sec"] = float(b["gaze_sec"]) + delta
				if float(b["gaze_sec"]) > 0.85:
					node.queue_free()
					continue
			if dist < 12.0:
				node.queue_free()
				continue
		elif mode == "stalk" or mode == "pursue":
			var should_advance: bool = (mode == "pursue") or (not looked_at) or (radio_mask > 0.25)
			var spd: float = (2.65 if tier >= 3 else 1.85) * (1.2 if radio_mask > 0.28 else 1.0)
			if should_advance and dist > 1.8:
				wp -= dir_to_b * (spd * delta)
				wp.y = _sampler.get_height(wp.x, wp.z)
				if ap != null and ap.has_animation("walk") and ap.current_animation != "walk":
					ap.play("walk")
				var sfx := b["sfx"] as AudioStreamPlayer3D
				if sfx != null and sfx.stream != null and not sfx.playing and dist < 24.0:
					sfx.play()
			elif ap != null and ap.has_animation("idle") and ap.current_animation != "idle":
				ap.play("idle")
			if dist < 2.2 and _being_attack_cooldown <= 0.0 and not bool(b["hit_done"]):
				_being_attack_cooldown = 8.0
				b["hit_done"] = (mode == "stalk")
				if _inventory != null:
					_inventory.apply_hazard_damage(16.0, 22.0, 1.5, "Unknown Contact")
				if _strain != null:
					_strain.add_strain(18.0)
				if _delta_store != null:
					_delta_store.finale_state["being_hits"] = int(_delta_store.finale_state.get("being_hits", 0)) + 1
				threat_caption.emit("WOODLAND CONTACT", "Breathless cold pressure behind your shoulder — break line of sight")
				if mode == "stalk":
					node.queue_free()
					continue

		if _strain != null and dist < 28.0:
			_strain.add_strain(delta * (0.45 + float(tier) * 0.28))

		b["world_pos"] = wp
		node.position = _origin.world_to_local(wp)
		keep.append(b)
	active_beings = keep
