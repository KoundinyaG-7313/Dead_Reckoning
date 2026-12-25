class_name WildlifeSystem
extends Node3D

## Biome-Specific Living Wildlife & Blight-Border Animal Carcass System.
## Uses CC0 photoreal rigged 2K-PBR Grab3D wildlife (Wolf_HD, Bear_HD, Stag_HD) + Quaternius Deer/Fox:
## - Healthy timber & Green Islands: shy Stag, Deer, Fox, Wolf, and territorial Grizzly Bear silhouettes
## that graze/walk and roar or flee when approached, emitting spatial 3D calls.
## - Blighted / Quarantine zones: zero living animals; sparse untouched carcasses
## consistent with Dr. Sato's necropsy clue & late-game Stage-3 mystery.

const WILDLIFE_BASE := "res://assets/models/wildlife/"
const CELL_SIZE_M: float = 260.0
const ACTIVE_RADIUS_M: float = 135.0
const MAX_ACTIVE_LIVE: int = 5
const MAX_ACTIVE_CARCASSES: int = 3

const SPECIES_CONFIG: Dictionary = {
	# Real-world PNW dimensions derived from raw GLB AABBs (Wolf_HD/Bear_HD/Stag_HD = 2K PBR rigged CC0)
	"stag": {"file": "Stag_HD.glb", "scale": 0.88, "radius": 0.65, "hp": 110.0, "speed_walk": 1.35, "speed_run": 6.4, "sfx": "stag_call", "label": "Bull Elk Carcass", "col_size": Vector3(0.95, 0.58, 1.85), "death_y_off": 0.42, "carcass_roll": 1.48},
	"deer": {"file": "Deer.glb", "scale": 0.32, "radius": 0.52, "hp": 60.0, "speed_walk": 1.15, "speed_run": 6.8, "sfx": "stag_call", "label": "Blacktail Deer Carcass", "col_size": Vector3(0.65, 0.42, 1.25), "death_y_off": 0.03, "carcass_roll": 0.0},
	"fox":  {"file": "Fox.glb",  "scale": 0.17, "radius": 0.38, "hp": 35.0, "speed_walk": 1.10, "speed_run": 5.6, "sfx": "", "label": "Red Fox Carcass", "col_size": Vector3(0.45, 0.28, 0.85), "death_y_off": 0.01, "carcass_roll": 0.0},
	"wolf": {"file": "Wolf_HD.glb", "scale": 0.69, "radius": 0.55, "hp": 85.0, "speed_walk": 1.40, "speed_run": 6.6, "sfx": "wolf_howl", "label": "Timber Wolf Carcass", "col_size": Vector3(0.70, 0.42, 1.32), "death_y_off": 0.02, "carcass_roll": 0.0},
	"bear": {"file": "Bear_HD.glb", "scale": 0.95, "radius": 0.95, "hp": 190.0, "speed_walk": 1.45, "speed_run": 6.2, "sfx": "", "label": "Grizzly Bear Carcass", "col_size": Vector3(1.15, 0.72, 2.15), "death_y_off": 0.02, "carcass_roll": 0.0},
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
					if m.albedo_texture != null:
						# Preserve 2K photoreal fur maps; adapt saturation/value for dark overcast PNW
						m.albedo_color = Color(0.68, 0.65, 0.63) if is_carcass else Color(0.86, 0.84, 0.81)
						m.roughness = 0.78 if is_carcass else 0.90
						m.metallic_specular = 0.18 if is_carcass else 0.10
						m.normal_scale = 1.05
					else:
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
					m.clearcoat_enabled = false
					mi.set_surface_override_material(s, m)


func _spawn_living_animal(ck: String, wx: float, wz: float, sp: Dictionary, biome_id: int, rng: RandomNumberGenerator) -> void:
	var pool: Array[String] = ["deer", "stag", "stag", "fox"]
	if biome_id in [BiomeRegistry.Id.OLD_GROWTH_CATHEDRAL, BiomeRegistry.Id.FROST_MEADOW, BiomeRegistry.Id.HEMLOCK_HOLLOW]:
		pool.append("wolf")
	if biome_id in [BiomeRegistry.Id.OLD_GROWTH_CATHEDRAL, BiomeRegistry.Id.HEMLOCK_HOLLOW, BiomeRegistry.Id.FERN_RAVINE, BiomeRegistry.Id.FROST_MEADOW]:
		pool.append("bear")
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
		"hp": float(cfg.get("hp", 80.0)),
		"max_hp": float(cfg.get("hp", 80.0)),
		"node": holder,
		"model": inst,
		"anim": ap,
		"world_pos": world_pos,
		"state": "idle", # idle | walk | warn | charge | flee
		"state_timer": rng.randf_range(3.0, 9.0),
		"call_timer": rng.randf_range(5.0, 14.0),
		"attack_cd": 0.0,
		"walk_dir": Vector3.FORWARD.rotated(Vector3.UP, holder.rotation.y),
	}


func _spawn_carcass(ck: String, wx: float, wz: float, sp: Dictionary, rng: RandomNumberGenerator) -> void:
	var pool: Array[String] = ["stag", "deer", "wolf", "bear"]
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

	# Freeze on final frame of death/lie-down animation (or gently rest side-down if no clip exists)
	var posed_clip: bool = false
	var aps := inst.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		var ap := aps[0] as AnimationPlayer
		var death_anim := _find_anim_name(ap, "Death")
		if death_anim == "":
			death_anim = _find_anim_name(ap, "death")
		if death_anim == "":
			death_anim = _find_anim_name(ap, "lie-down")
		if death_anim != "":
			var d_anim := ap.get_animation(death_anim)
			var d_len := d_anim.length if d_anim != null else 1.0
			ap.play(death_anim)
			ap.seek(maxf(0.0, d_len - 0.02), true)
			ap.stop(true)
			ap.queue_free()
			posed_clip = true
	if not posed_clip:
		inst.rotation.z = float(cfg.get("carcass_roll", 1.48))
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
		"bear":
			return "Mature grizzly bear down near %s ridge line. Claws intact, thick coat damp with cold fog, zero bite wounds or scavenger disruption across the ribs." % bname
		_:
			return "Blacktail deer down near %s border. No gunshot entry, no predator throat tears, and zero carrion flies on open eyes." % bname


func _nearest_flare_dir_xz(local_pos: Vector3, max_range: float) -> Dictionary:
	if _world == null:
		return {"found": false, "away": Vector3.FORWARD}
	var flares_root := _world.get_node_or_null("ActiveRoadFlares")
	if flares_root == null:
		return {"found": false, "away": Vector3.FORWARD}
	var best_d := max_range
	var away_best := Vector3.FORWARD
	var found := false
	for ch in flares_root.get_children():
		if ch is Node3D and is_instance_valid(ch):
			var fp := (ch as Node3D).global_position
			var diff := Vector2(local_pos.x - fp.x, local_pos.z - fp.z)
			var d := diff.length()
			if d < best_d:
				best_d = d
				away_best = Vector3(diff.x, 0.0, diff.y).normalized() if d > 0.01 else Vector3.FORWARD
				found = true
	return {"found": found, "away": away_best}


func _trigger_herd_panic(origin_wp: Vector3, escape_dir: Vector3, exclude_key: String) -> void:
	for ok in _entities.keys():
		if String(ok) == exclude_key:
			continue
		var oent: Dictionary = _entities[ok]
		if bool(oent["is_carcass"]):
			continue
		var osp := String(oent["species"])
		if osp in ["stag", "deer", "fox"]:
			var owp: Vector3 = oent["world_pos"]
			if Vector2(owp.x - origin_wp.x, owp.z - origin_wp.z).length() < 28.0 and String(oent["state"]) != "flee":
				oent["state"] = "flee"
				oent["state_timer"] = 8.5
				oent["walk_dir"] = (escape_dir + Vector3(randf_range(-0.22, 0.22), 0.0, randf_range(-0.22, 0.22))).normalized()
				_play_loop_anim(oent.get("anim") as AnimationPlayer, "Gallop")


func _get_wolf_pack_role(ck: String, wp: Vector3) -> int:
	# Returns 0 = alpha (frontal pressure), +1 / -1 = flanker circling left/right
	var rank: int = 0
	for ok in _entities.keys():
		if String(ok) == ck:
			continue
		var oent: Dictionary = _entities[ok]
		if bool(oent["is_carcass"]) or String(oent["species"]) != "wolf":
			continue
		if Vector2(oent["world_pos"].x - wp.x, oent["world_pos"].z - wp.z).length() < 45.0:
			if String(ok) < ck:
				rank += 1
	if rank == 0:
		return 0
	return 1 if (rank % 2 == 1) else -1


func _avoid_steep_slope(wp: Vector3, dir: Vector3) -> Vector3:
	if _sampler == null:
		return dir
	var ahead := wp + dir * 2.2
	var dh := _sampler.get_height(ahead.x, ahead.z) - wp.y
	if dh > 1.8:
		var side := Vector3(-dir.z, 0.0, dir.x)
		var l_h := _sampler.get_height(wp.x + side.x * 2.2, wp.z + side.z * 2.2) - wp.y
		var r_h := _sampler.get_height(wp.x - side.x * 2.2, wp.z - side.z * 2.2) - wp.y
		return (dir * 0.4 + side * (0.85 if l_h <= r_h else -0.85)).normalized()
	return dir


func alert_gunshot(shot_local: Vector3, radius_m: float) -> void:
	if _origin == null:
		return
	var shot_world := _origin.local_to_world(shot_local)
	for ck in _entities.keys():
		var ent: Dictionary = _entities[ck]
		if bool(ent["is_carcass"]):
			continue
		var species := String(ent["species"])
		var wp: Vector3 = ent["world_pos"]
		var diff := Vector2(wp.x - shot_world.x, wp.z - shot_world.z)
		if diff.length() <= radius_m:
			if species == "bear":
				if String(ent["state"]) != "flee" and diff.length() <= radius_m * 0.50:
					ent["state"] = "warn"
					ent["state_timer"] = 2.6
			elif species == "wolf":
				if diff.length() <= radius_m * 0.38 and float(ent.get("hp", 80.0)) > float(ent.get("max_hp", 80.0)) * 0.4:
					ent["state"] = "flank"
					ent["state_timer"] = 7.5
				else:
					ent["state"] = "flee"
					ent["state_timer"] = 9.0
					ent["walk_dir"] = Vector3(diff.x, 0.0, diff.y).normalized() if diff.length() > 0.05 else Vector3.FORWARD
					_play_loop_anim(ent.get("anim") as AnimationPlayer, "Gallop")
			else:
				var esc := Vector3(diff.x, 0.0, diff.y).normalized() if diff.length() > 0.05 else Vector3.FORWARD
				ent["state"] = "flee"
				ent["state_timer"] = 10.0
				ent["walk_dir"] = esc
				_play_loop_anim(ent.get("anim") as AnimationPlayer, "Gallop")
				_trigger_herd_panic(wp, esc, String(ck))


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
		var fl_chk := _nearest_flare_dir_xz(holder.global_position, 12.0)
		if bool(fl_chk["found"]) and st != "flee":
			ent["state"] = "flee"
			ent["state_timer"] = 10.0
			ent["walk_dir"] = fl_chk["away"] as Vector3
			_play_loop_anim(ap, "Gallop")
			st = "flee"
		if species == "bear" and dist < 26.0 and st != "flee" and st != "warn" and st != "charge":
			ent["state"] = "warn"
			ent["state_timer"] = 2.8
			_play_loop_anim(ap, "roar")
			if _audio != null:
				_audio.play_world_sfx_3d("wolf_howl", holder.global_position, -1.5)
			st = "warn"
		elif species == "wolf" and dist < 30.0 and dist > 10.0 and st != "flee" and st != "flank" and st != "charge":
			ent["state"] = "flank"
			ent["state_timer"] = 8.5
			st = "flank"
		elif st == "warn":
			var face_p := Vector3(-to_animal.x, 0.0, -to_animal.y).normalized()
			if face_p.length_squared() > 0.01:
				holder.rotation.y = lerp_angle(holder.rotation.y, atan2(face_p.x, face_p.z), minf(1.0, 5.0 * delta))
			ent["state_timer"] = float(ent["state_timer"]) - delta
			if dist > 32.0:
				ent["state"] = "idle"
				ent["state_timer"] = 4.0
				_play_loop_anim(ap, "Idle")
			elif dist < 14.0:
				# Intrusion inside bear's defense bubble turns bluff into a real charge
				ent["state"] = "charge"
				ent["state_timer"] = 9.0
				_play_loop_anim(ap, "Gallop")
			elif float(ent["state_timer"]) <= 0.0:
				ent["state"] = "flee"
				ent["state_timer"] = 8.0
				var away_b := Vector3(to_animal.x, 0.0, to_animal.y).normalized()
				ent["walk_dir"] = away_b if away_b.length_squared() > 0.01 else Vector3.FORWARD
				_play_loop_anim(ap, "Gallop")
			continue
		elif st == "flank" and species == "wolf":
			var role := _get_wolf_pack_role(String(ck), wp)
			var to_p := Vector3(-to_animal.x, 0.0, -to_animal.y).normalized()
			var flank_dir := to_p
			if role != 0 and dist > 9.0:
				var tang := Vector3(-to_p.z, 0.0, to_p.x) * float(role)
				flank_dir = (to_p * 0.45 + tang * 0.88).normalized()
			flank_dir = _avoid_steep_slope(wp, flank_dir)
			var f_spd := float(cfg["speed_run"]) * 0.72
			wp.x += flank_dir.x * f_spd * delta
			wp.z += flank_dir.z * f_spd * delta
			wp.y = _sampler.get_height(wp.x, wp.z)
			ent["world_pos"] = wp
			holder.position = _origin.world_to_local(wp)
			holder.rotation.y = lerp_angle(holder.rotation.y, atan2(flank_dir.x, flank_dir.z), minf(1.0, 7.0 * delta))
			_play_loop_anim(ap, "Gallop")
			ent["state_timer"] = float(ent["state_timer"]) - delta
			if dist < 11.5:
				ent["state"] = "charge"
				ent["state_timer"] = 8.0
			elif float(ent["state_timer"]) <= 0.0 or dist > 48.0:
				ent["state"] = "idle"
				_play_loop_anim(ap, "Idle")
			continue
		if dist < 18.0 and st != "flee" and st != "charge" and st != "flank" and st != "warn":
			ent["state"] = "flee"
			ent["state_timer"] = 7.0
			var away := Vector3(to_animal.x, 0.0, to_animal.y).normalized()
			if away.length_squared() < 0.01:
				away = Vector3.FORWARD
			ent["walk_dir"] = away
			_play_loop_anim(ap, "Gallop")
			_trigger_herd_panic(wp, away, String(ck))
			st = "flee"

		ent["attack_cd"] = maxf(0.0, float(ent.get("attack_cd", 0.0)) - delta)
		if st == "charge":
			var to_p_dir := Vector3(-to_animal.x, 0.0, -to_animal.y).normalized()
			if to_p_dir.length_squared() > 0.01:
				var spd_c := float(cfg["speed_run"]) * 1.05
				wp.x += to_p_dir.x * spd_c * delta
				wp.z += to_p_dir.z * spd_c * delta
				wp.y = _sampler.get_height(wp.x, wp.z)
				ent["world_pos"] = wp
				holder.position = _origin.world_to_local(wp)
				holder.rotation.y = lerp_angle(holder.rotation.y, atan2(to_p_dir.x, to_p_dir.z), minf(1.0, 9.0 * delta))
			_play_loop_anim(ap, "Gallop")
			if dist < 2.55 and float(ent.get("attack_cd", 0.0)) <= 0.0:
				ent["attack_cd"] = 2.2
				if _world != null and _world.inventory != null:
					_world.inventory.apply_hazard_damage(22.0 if species == "bear" else 14.0, 18.0, 0.0, "%s Attack" % species.capitalize())
			if dist > 48.0:
				ent["state"] = "idle"
			continue
		ent["state_timer"] = float(ent["state_timer"]) - delta
		if st == "flee":
			var spd := float(cfg["speed_run"])
			var dir: Vector3 = _avoid_steep_slope(wp, ent["walk_dir"] as Vector3)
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
	var low := suffix.to_lower()
	for aname in ap.get_animation_list():
		var s := String(aname)
		if s.ends_with("|" + suffix) or s == suffix or s.to_lower() == low:
			return s
	# Fallback aliases for Grab3D CC0 rigged animals (idle/walk/run/look-around/roar/death/lie-down)
	var aliases: Array[String] = []
	match low:
		"eating":
			aliases = ["look-around", "sniff", "idle"]
		"gallop":
			aliases = ["run", "walk"]
		"walk":
			aliases = ["walk"]
		"idle":
			aliases = ["idle"]
		"roar":
			aliases = ["roar", "howl", "idle"]
		"death":
			aliases = ["death", "lie-down"]
	for al in aliases:
		for aname in ap.get_animation_list():
			if String(aname).to_lower() == al or String(aname).to_lower().ends_with("|" + al):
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


## Hitscan ballistic damage routing for WildlifeSystem. Returns hit metadata dict.
func try_hit_ray(ray_origin_local: Vector3, ray_dir: Vector3, max_dist: float, dmg: float) -> Dictionary:
	var best_ck: String = ""
	var best_t: float = max_dist
	var best_hit_p: Vector3 = Vector3.ZERO
	for ck in _entities.keys():
		var ent: Dictionary = _entities[ck]
		if bool(ent["is_carcass"]):
			continue
		var holder := ent.get("node") as Node3D
		if holder == null or not is_instance_valid(holder):
			continue
		var species := String(ent["species"])
		var cfg: Dictionary = SPECIES_CONFIG.get(species, {})
		var rad: float = float(cfg.get("radius", 0.55)) * 1.15
		var center := holder.global_position + Vector3(0.0, rad * 0.85, 0.0)
		var oc := center - ray_origin_local
		var t := oc.dot(ray_dir)
		if t < 0.0 or t > best_t:
			continue
		var perp_sq := oc.length_squared() - t * t
		if perp_sq <= rad * rad:
			best_t = t
			best_ck = String(ck)
			best_hit_p = ray_origin_local + ray_dir * t
	if best_ck == "":
		return {"hit": false}
	var ent: Dictionary = _entities[best_ck]
	var hp := float(ent.get("hp", 80.0)) - dmg
	ent["hp"] = hp
	var species := String(ent["species"])
	if hp <= 0.0:
		_kill_animal_to_carcass(best_ck, ent)
		return {"hit": true, "killed": true, "dist": best_t, "pos": best_hit_p, "target": species.capitalize()}
	# Wounded reaction: critically injured wolves break off and flee; healthy/mid-HP predators press or charge
	if species == "wolf" and hp < float(ent.get("max_hp", 85.0)) * 0.35:
		ent["state"] = "flee"
		ent["state_timer"] = 12.0
		ent["walk_dir"] = Vector3(ray_dir.x, 0.0, ray_dir.z).normalized()
		_play_loop_anim(ent.get("anim") as AnimationPlayer, "Gallop")
	elif species == "bear" or species == "wolf":
		ent["state"] = "charge"
		ent["state_timer"] = 12.0
		if _audio != null:
			var holder_n := ent.get("node") as Node3D
			if holder_n != null:
				_audio.play_world_sfx_3d("wolf_howl", holder_n.global_position, 0.0)
	else:
		ent["state"] = "flee"
		ent["state_timer"] = 9.0
		ent["walk_dir"] = Vector3(ray_dir.x, 0.0, ray_dir.z).normalized()
		_play_loop_anim(ent.get("anim") as AnimationPlayer, "Gallop")
	return {"hit": true, "killed": false, "dist": best_t, "pos": best_hit_p, "target": species.capitalize()}


func _kill_animal_to_carcass(ck: String, ent: Dictionary) -> void:
	ent["is_carcass"] = true
	var species := String(ent["species"])
	var cfg: Dictionary = SPECIES_CONFIG.get(species, {})
	var holder := ent.get("node") as Node3D
	var inst := ent.get("model") as Node3D
	var ap := ent.get("anim") as AnimationPlayer
	var posed_clip := false
	if ap != null:
		var death_anim := _find_anim_name(ap, "Death")
		if death_anim == "": death_anim = _find_anim_name(ap, "death")
		if death_anim == "": death_anim = _find_anim_name(ap, "lie-down")
		if death_anim != "":
			var da := ap.get_animation(death_anim)
			ap.play(death_anim)
			ap.seek(maxf(0.0, (da.length if da != null else 1.0) - 0.02), true)
			ap.stop(true)
			ap.queue_free()
			posed_clip = true
		ent["anim"] = null
	if inst != null:
		if not posed_clip:
			inst.rotation.z = float(cfg.get("carcass_roll", 1.48))
		inst.position.y = float(cfg.get("death_y_off", 0.02))
		_apply_fur_material_tuning(inst, true)
	if holder != null:
		var csz: Vector3 = cfg.get("col_size", Vector3(0.7, 0.45, 1.3))
		var sb := StaticBody3D.new()
		sb.position = Vector3(0.0, csz.y * 0.5, 0.0)
		sb.set_meta("interact_type", "carcass_inspect")
		sb.set_meta("interact_label", "Inspect %s" % String(cfg.get("label", "Carcass")))
		sb.set_meta("pickup_id", "killed_%s_%s" % [species, ck])
		sb.set_meta("obs_text", "Downed by gunfire. Thick coat steaming in the cold Cascade rain.")
		sb.set_meta("carcass_title", String(cfg.get("label", "CARCASS")).to_upper())
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new(); bs.size = csz
		cs.shape = bs; sb.add_child(cs); holder.add_child(sb)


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
