class_name WildlifeSystem
extends Node3D

## Biome-Specific Living Wildlife & Blight-Border Animal Carcass System.
## Uses CC0 Quaternius Ultimate Animated Animal Pack models cleanly:
## - Healthy timber & Green Islands: shy Stag, Deer, Fox, and distant Wolf silhouettes
##   that graze/walk and flee when approached, emitting spatial 3D calls.
## - Blighted / Quarantine zones: zero living animals; sparse untouched carcasses
##   consistent with Dr. Lind's necropsy clue & late-game woodland-being mystery.

const WILDLIFE_BASE := "res://assets/models/wildlife/"
const CELL_SIZE_M: float = 260.0
const ACTIVE_RADIUS_M: float = 135.0
const MAX_ACTIVE_LIVE: int = 5
const MAX_ACTIVE_CARCASSES: int = 3

const SPECIES_CONFIG: Dictionary = {
	# Real-world PNW dimensions derived from Quaternius raw GLB AABBs (4.3m-5.5m tall raw!)
	"stag": {"file": "Stag.glb", "scale": 0.41, "radius": 0.45, "speed_walk": 1.25, "speed_run": 6.4, "sfx": "stag_call", "label": "Bull Elk Carcass", "col_size": Vector3(0.85, 0.55, 1.55), "death_y_off": 0.01},
	"deer": {"file": "Deer.glb", "scale": 0.32, "radius": 0.35, "speed_walk": 1.15, "speed_run": 6.8, "sfx": "stag_call", "label": "Blacktail Deer Carcass", "col_size": Vector3(0.65, 0.42, 1.25), "death_y_off": 0.03},
	"fox":  {"file": "Fox.glb",  "scale": 0.17, "radius": 0.22, "speed_walk": 1.10, "speed_run": 5.6, "sfx": "", "label": "Red Fox Carcass", "col_size": Vector3(0.45, 0.28, 0.85), "death_y_off": 0.01},
	"wolf": {"file": "Wolf.glb", "scale": 0.31, "radius": 0.34, "speed_walk": 1.35, "speed_run": 6.5, "sfx": "wolf_howl", "label": "Timber Wolf Carcass", "col_size": Vector3(0.65, 0.40, 1.35), "death_y_off": 0.01},
}

const HEALTHY_BIOMES: Array[int] = [
	BiomeRegistry.Id.HEMLOCK_HOLLOW,
	BiomeRegistry.Id.CEDAR_FOG_BOTTOM,
	BiomeRegistry.Id.ALDER_SLOUGH,
	BiomeRegistry.Id.MOSS_CREEK_BASIN,
	BiomeRegistry.Id.GREEN_ISLAND,
	BiomeRegistry.Id.OLD_GROWTH_CATHEDRAL,
	BiomeRegistry.Id.BEAVER_BACKWATER,
	BiomeRegistry.Id.FERN_RAVINE,
	BiomeRegistry.Id.FROST_MEADOW,
	BiomeRegistry.Id.CLEARCUT_STUMPFIELD,
]

const CARCASS_BIOMES: Array[int] = [
	BiomeRegistry.Id.PALE_BONEWOOD,
	BiomeRegistry.Id.MYCORRHIZAL_SINKHOLE,
	BiomeRegistry.Id.SULFUR_RAVINE,
	BiomeRegistry.Id.FISSURE_SCAR,
	BiomeRegistry.Id.BURN_SCAR,
	BiomeRegistry.Id.PETRIFIED_TIMBER_STAND,
	BiomeRegistry.Id.QUARANTINE_PERIMETER,
]

var _world: CascadeWorldBuilder
var _sampler: TerrainSampler
var _origin: FloatingOrigin
var _audio: WorldAudioController
var _blueprint: WorldBlueprint

var _scene_cache: Dictionary = {}
var _entities: Dictionary = {} # cell_key -> Dictionary
var _eval_timer: float = 0.25


func setup(p_world: CascadeWorldBuilder, p_sampler: TerrainSampler, p_origin: FloatingOrigin, p_blueprint: WorldBlueprint, p_audio: WorldAudioController) -> void:
	_world = p_world
	_sampler = p_sampler
	_origin = p_origin
	_blueprint = p_blueprint
	_audio = p_audio


func apply_origin_shift(shift_vec: Vector3) -> void:
	for ck in _entities.keys():
		var ent: Dictionary = _entities[ck]
		var n := ent.get("node") as Node3D
		if n != null and is_instance_valid(n):
			n.position -= shift_vec


func _physics_process(delta: float) -> void:
	if _world == null or _world.player == null or _sampler == null or _origin == null:
		return
	_eval_timer -= delta
	if _eval_timer <= 0.0:
		_eval_timer = 0.75
		_refresh_cells_around_player()
	_step_live_animals(delta)


func _refresh_cells_around_player() -> void:
	var p_world: Vector3 = _origin.local_to_world(_world.player.global_position)
	var cx_c := floori(p_world.x / CELL_SIZE_M)
	var cz_c := floori(p_world.z / CELL_SIZE_M)

	# Despawn out-of-range cells cleanly
	var to_erase: Array[String] = []
	for ck in _entities.keys():
		var ent: Dictionary = _entities[ck]
		var wp: Vector3 = ent["world_pos"]
		if Vector2(wp.x - p_world.x, wp.z - p_world.z).length() > ACTIVE_RADIUS_M + 35.0:
			var n := ent.get("node") as Node3D
			if n != null and is_instance_valid(n):
				n.queue_free()
			to_erase.append(String(ck))
	for ek in to_erase:
		_entities.erase(ek)

	var live_count: int = 0
	var carc_count: int = 0
	for ek in _entities.keys():
		if bool(_entities[ek]["is_carcass"]):
			carc_count += 1
		else:
			live_count += 1

	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var gx := cx_c + dx
			var gz := cz_c + dz
			var ck := "%d_%d" % [gx, gz]
			if _entities.has(ck):
				continue
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(Vector2i(gx, gz)) ^ int(_world.world_seed)
			if rng.randf() > 0.58:
				continue

			var wx := (float(gx) + rng.randf_range(0.18, 0.82)) * CELL_SIZE_M
			var wz := (float(gz) + rng.randf_range(0.18, 0.82)) * CELL_SIZE_M
			if Vector2(wx - p_world.x, wz - p_world.z).length() > ACTIVE_RADIUS_M:
				continue

			var sp := _sampler.sample_point(wx, wz)
			if bool(sp.get("is_road", false)) or float(sp.get("river_dist", 99.0)) < float(sp.get("river_half_width", 0.0)) + 2.5:
				continue
			if _too_close_to_site(wx, wz, 22.0):
				continue

			var b_id: int = int(sp.get("biome_id", 0))
			var blight: float = float(sp.get("blight", 0.0))
			if (b_id in CARCASS_BIOMES or blight >= 0.45) and carc_count < MAX_ACTIVE_CARCASSES:
				_spawn_carcass(ck, wx, wz, sp, rng)
				carc_count += 1
			elif (b_id in HEALTHY_BIOMES and blight < 0.28) and live_count < MAX_ACTIVE_LIVE:
				# Keep living spawns out of immediate 18m face pop
				if Vector2(wx - p_world.x, wz - p_world.z).length() < 18.0:
					continue
				_spawn_living_animal(ck, wx, wz, sp, b_id, rng)
				live_count += 1


func _too_close_to_site(wx: float, wz: float, pad: float) -> bool:
	if _blueprint == null:
		return false
	for st in _blueprint.structures:
		var p: Vector3 = st["pos"]
		if Vector2(wx - p.x, wz - p.z).length() < float(st.get("clear_radius", 12.0)) + pad:
			return true
	return false


func _load_species_scene(species: String) -> PackedScene:
	if _scene_cache.has(species):
		return _scene_cache[species] as PackedScene
	var cfg: Dictionary = SPECIES_CONFIG.get(species, {})
	if cfg.is_empty():
		return null
	var full_p: String = WILDLIFE_BASE + String(cfg["file"])
	if not ResourceLoader.exists(full_p):
		return null
	var ps := ResourceLoader.load(full_p) as PackedScene
	_scene_cache[species] = ps
	return ps


func _apply_fur_material_tuning(inst: Node3D, is_carcass: bool) -> void:
	for mi_n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		mi.extra_cull_margin = 1.0
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var src := mi.get_active_material(s)
				if src is StandardMaterial3D:
					var m := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
					# Remove Quaternius shiny plastic sheen (default 0.42 roughness) -> realistic matte damp coat
					var base_col := m.albedo_color
					var lum := base_col.r * 0.299 + base_col.g * 0.587 + base_col.b * 0.114
					m.albedo_color = base_col.lerp(Color(lum, lum, lum, base_col.a), 0.24)
					if is_carcass:
						m.albedo_color = m.albedo_color.darkened(0.22)
						m.roughness = 0.78
						m.metallic_specular = 0.22
					else:
						m.albedo_color = m.albedo_color.darkened(0.12)
						m.roughness = 0.90
						m.metallic_specular = 0.14
					m.metallic = 0.0
					mi.set_surface_override_material(s, m)


func _spawn_living_animal(ck: String, wx: float, wz: float, sp: Dictionary, biome_id: int, rng: RandomNumberGenerator) -> void:
	var pool: Array[String] = ["deer", "deer", "stag", "fox"]
	if biome_id in [BiomeRegistry.Id.OLD_GROWTH_CATHEDRAL, BiomeRegistry.Id.FROST_MEADOW, BiomeRegistry.Id.HEMLOCK_HOLLOW]:
		pool.append("wolf")
	var species := pool[rng.randi_range(0, pool.size() - 1)]
	var ps := _load_species_scene(species)
	if ps == null:
		return

	var cfg: Dictionary = SPECIES_CONFIG[species]
	var wy: float = float(sp.get("height", 0.0))
	var world_pos := Vector3(wx, wy, wz)
	var holder := Node3D.new()
	holder.name = "Wildlife_%s_%s" % [species, ck]
	holder.position = _origin.world_to_local(world_pos)
	holder.rotation.y = rng.randf_range(0.0, TAU)
	add_child(holder)

	var inst := ps.instantiate() as Node3D
	inst.scale = Vector3.ONE * float(cfg["scale"])
	holder.add_child(inst)
	_apply_fur_material_tuning(inst, false)

	var ap: AnimationPlayer = null
	var aps := inst.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		ap = aps[0] as AnimationPlayer
		_play_loop_anim(ap, "Eating" if rng.randf() < 0.6 else "Idle")

	_entities[ck] = {
		"species": species,
		"is_carcass": false,
		"node": holder,
		"anim": ap,
		"world_pos": world_pos,
		"state": "idle", # idle | walk | flee
		"state_timer": rng.randf_range(3.0, 9.0),
		"call_timer": rng.randf_range(5.0, 14.0),
		"walk_dir": Vector3.FORWARD.rotated(Vector3.UP, holder.rotation.y),
	}


func _spawn_carcass(ck: String, wx: float, wz: float, sp: Dictionary, rng: RandomNumberGenerator) -> void:
	var pool: Array[String] = ["stag", "deer", "deer", "wolf"]
	var species := pool[rng.randi_range(0, pool.size() - 1)]
	var ps := _load_species_scene(species)
	if ps == null:
		return

	var cfg: Dictionary = SPECIES_CONFIG[species]
	var wy: float = float(sp.get("height", 0.0))
	var world_pos := Vector3(wx, wy, wz)
	var holder := Node3D.new()
	holder.name = "Carcass_%s_%s" % [species, ck]
	holder.position = _origin.world_to_local(world_pos)
	holder.rotation.y = rng.randf_range(0.0, TAU)
	add_child(holder)

	var inst := ps.instantiate() as Node3D
	inst.scale = Vector3.ONE * float(cfg["scale"])
	inst.position.y = float(cfg.get("death_y_off", 0.01))
	holder.add_child(inst)

	# Freeze on final frame of Death animation & mute coat roughness for cold damp carcass look
	var aps := inst.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		var ap := aps[0] as AnimationPlayer
		var death_anim := _find_anim_name(ap, "Death")
		if death_anim != "":
			var d_anim := ap.get_animation(death_anim)
			var d_len := d_anim.length if d_anim != null else 1.0
			ap.play(death_anim)
			ap.seek(maxf(0.0, d_len - 0.02), true)
			ap.stop(true)
			ap.queue_free()
	_apply_fur_material_tuning(inst, true)

	var cid := "carcass_%s_%s" % [species, ck]
	var lbl := String(cfg.get("label", "Animal Carcass"))
	var obs := _carcass_observation(species, int(sp.get("biome_id", 0)))
	var csz: Vector3 = cfg.get("col_size", Vector3(0.70, 0.45, 1.30))
	var sb := StaticBody3D.new()
	sb.position = Vector3(0.0, csz.y * 0.5, 0.0)
	sb.set_meta("interact_type", "carcass_inspect")
	sb.set_meta("interact_label", "Inspect %s" % lbl)
	sb.set_meta("pickup_id", cid)
	sb.set_meta("obs_text", obs)
	sb.set_meta("carcass_title", lbl.to_upper())
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = csz
	cs.shape = bs
	sb.add_child(cs)
	holder.add_child(sb)

	_entities[ck] = {
		"species": species,
		"is_carcass": true,
		"node": holder,
		"world_pos": world_pos,
	}


func _carcass_observation(species: String, biome_id: int) -> String:
	var bname: String = String(BiomeRegistry.get_spec(biome_id).get("name", "Cascade Ridge"))
	match species:
		"stag":
			return "Mature bull elk collapsed along %s margin. Antlers unbroken; brisket and flanks completely untouched by coyotes or crows despite +2C damp air." % bname
		"wolf":
			return "Adult timber wolf curled stiff near %s perimeter. Coat soaked through, jaw clenched, zero scavenger peck marks around the eyes or hide." % bname
		_:
			return "Blacktail deer down near %s border. No gunshot entry, no predator throat tears, and zero carrion flies on open eyes." % bname


func _step_live_animals(delta: float) -> void:
	if _world == null or _world.player == null:
		return
	var p_local: Vector3 = _world.player.global_position
	var p_world: Vector3 = _origin.local_to_world(p_local)

	for ck in _entities.keys():
		var ent: Dictionary = _entities[ck]
		if bool(ent["is_carcass"]):
			continue
		var holder := ent["node"] as Node3D
		if holder == null or not is_instance_valid(holder):
			continue
		var species := String(ent["species"])
		var cfg: Dictionary = SPECIES_CONFIG[species]
		var ap := ent.get("anim") as AnimationPlayer
		var wp: Vector3 = ent["world_pos"]
		var to_animal := Vector2(wp.x - p_world.x, wp.z - p_world.z)
		var dist := to_animal.length()

		# Trigger spatial call occasionally at medium range
		ent["call_timer"] = float(ent["call_timer"]) - delta
		if float(ent["call_timer"]) <= 0.0:
			ent["call_timer"] = randf_range(12.0, 26.0)
			var sfx_tag := String(cfg.get("sfx", ""))
			if sfx_tag != "" and dist < 95.0 and dist > 16.0 and _audio != null:
				_audio.play_world_sfx_3d(sfx_tag, holder.global_position, -4.0)

		var st := String(ent["state"])
		if dist < 18.0 and st != "flee":
			ent["state"] = "flee"
			ent["state_timer"] = 7.0
			var away := Vector3(to_animal.x, 0.0, to_animal.y).normalized()
			if away.length_squared() < 0.01:
				away = Vector3.FORWARD
			ent["walk_dir"] = away
			_play_loop_anim(ap, "Gallop")
			st = "flee"

		ent["state_timer"] = float(ent["state_timer"]) - delta
		if st == "flee":
			var spd := float(cfg["speed_run"])
			var dir: Vector3 = ent["walk_dir"]
			wp.x += dir.x * spd * delta
			wp.z += dir.z * spd * delta
			wp.y = _sampler.get_height(wp.x, wp.z)
			ent["world_pos"] = wp
			holder.position = _origin.world_to_local(wp)
			holder.rotation.y = lerp_angle(holder.rotation.y, atan2(dir.x, dir.z), minf(1.0, 8.0 * delta))
			if float(ent["state_timer"]) <= 0.0 and dist > 48.0:
				ent["state"] = "idle"
				ent["state_timer"] = randf_range(4.0, 8.0)
				_play_loop_anim(ap, "Idle")
		elif st == "walk":
			var spd := float(cfg["speed_walk"])
			var dir: Vector3 = ent["walk_dir"]
			wp.x += dir.x * spd * delta
			wp.z += dir.z * spd * delta
			wp.y = _sampler.get_height(wp.x, wp.z)
			ent["world_pos"] = wp
			holder.position = _origin.world_to_local(wp)
			holder.rotation.y = lerp_angle(holder.rotation.y, atan2(dir.x, dir.z), minf(1.0, 4.0 * delta))
			if float(ent["state_timer"]) <= 0.0:
				ent["state"] = "idle"
				ent["state_timer"] = randf_range(3.5, 8.0)
				_play_loop_anim(ap, "Eating" if randf() < 0.6 else "Idle")
		else:
			if float(ent["state_timer"]) <= 0.0:
				ent["state"] = "walk"
				ent["state_timer"] = randf_range(3.0, 7.0)
				var ang := randf_range(0.0, TAU)
				ent["walk_dir"] = Vector3(sin(ang), 0.0, cos(ang))
				_play_loop_anim(ap, "Walk")


func _find_anim_name(ap: AnimationPlayer, suffix: String) -> String:
	if ap == null:
		return ""
	for aname in ap.get_animation_list():
		if String(aname).ends_with("|" + suffix) or String(aname) == suffix:
			return String(aname)
	return ""


func _play_loop_anim(ap: AnimationPlayer, suffix: String) -> void:
	if ap == null:
		return
	var exact := _find_anim_name(ap, suffix)
	if exact == "":
		exact = _find_anim_name(ap, "Idle")
	if exact != "" and ap.current_animation != exact:
		var anim := ap.get_animation(exact)
		if anim != null:
			anim.loop_mode = Animation.LOOP_LINEAR
		ap.play(exact, 0.25)


## Helper used by automated verification scripts to spawn/verify wildlife & carcass directly
func get_active_counts() -> Dictionary:
	var live: int = 0
	var carcasses: int = 0
	for k in _entities.keys():
		if bool(_entities[k]["is_carcass"]):
			carcasses += 1
		else:
			live += 1
	return {"live": live, "carcasses": carcasses}
