class_name ChunkDeltaStore
extends RefCounted

signal state_changed(kind: String, id: String)

const SAVE_SCHEMA_VERSION: int = 2

## Persistent delta state across all 64km x 64km chunks and landmarks
var world_seed: int = 4041994
var world_size_m: float = WorldBlueprint.WORLD_SIZE
var relay_escalation_tier: int = 0       # 0..3 shared across radio, mental strain & threats
var playtime_sec: float = 0.0
var saved_timestamp_iso: String = ""
var world_radio_states: Dictionary = {}  # radio_id(String) -> {"on": bool, "freq": float, "picked": bool}
var finale_state: Dictionary = {
	"stage": "exploration",
	"hf_cache_triggered": false,
	"ending_id": "",
	"mental_strain": 6.0,
	"radio_calls_answered": 0,
	"blight_hits": 0,
	"being_sightings": 0,
	"being_hits": 0,
	"hf_hatch_inspected": false,
}
var settings_snapshot: Dictionary = {}

var powered_sites: Dictionary = {}       # site_id(int) -> {"diesel": float, "spark_plug": bool, "active": bool}
var activated_towers: Dictionary = {}    # site_id(int) -> {"pos": Vector3, "name": String, "freq_mhz": float}
var collected_pickups: Dictionary = {}   # pickup_id(String) -> bool
var carved_blazes: Array = []            # Array[{"chunk": Vector2i, "world_pos": Vector3, "normal": Vector3}]
var dropped_bags: Dictionary = {}        # bag_kind("rucksack"|"duffel") -> {"world_pos": Vector3, "yaw": float, "placed": bool}
var dropped_items: Array = []            # Array[{"item_id": String, "qty": float, "world_pos": Vector3}]
var map_strokes: Array = []              # Array[{"color_idx": int, "points": Array[Vector2], "stamp": String, "space": "world"|"px"}]
var logbook_entries: Array = []          # Array[{"date": String, "time": String, "weather": String, "title": String, "body": String}]
var cold_open_completed: bool = false
var cold_open_escape_sec: float = 0.0
var discovered_clues: Dictionary = {}    # clue_id(String) -> Dictionary

## Quick-save snapshots for player position/vitals and world clock/weather
var player_state: Dictionary = {}
var clock_state: Dictionary = {}


func _init(p_seed: int = 4041994, p_world_size: float = WorldBlueprint.WORLD_SIZE) -> void:
	world_seed = p_seed
	world_size_m = p_world_size
	logbook_entries.append({
		"date": "SAT, OCT 24, 1998",
		"time": "17:42",
		"weather": "HEAVY RAIN",
		"title": "KM 0 CRASH — BLACKWOOD PERIMETER",
		"body": "Watch shattered at 17:42. Sgt. Miller didn't swerve for a downed tree — something pale and ten feet tall stepped straight into our high beams.\n\nCpl. Reyes, Spc. Chen, and Sgt. Miller are dead inside the wreck. Command sent HAMMER-1 here blind under a 'relay outage' cover order, yet the highway signs have been painted over with quarantine stencils and a wet smell of formaldehyde hangs in the pines.\n\nEmergency radio band 148.42 MHz is looping an automated containment alert from 'Site Blackwood.' Need to salvage the bay, reach the three perimeter relays, and find out what broke loose beneath Station HF-01 — or force my way past the north gate."
	})


func is_pickup_collected(pickup_id: String) -> bool:
	return bool(collected_pickups.get(pickup_id, false))


func mark_pickup_collected(pickup_id: String) -> void:
	if pickup_id == "" or is_pickup_collected(pickup_id):
		return
	collected_pickups[pickup_id] = true
	state_changed.emit("pickup", pickup_id)


func get_site_power_state(site_id: int) -> Dictionary:
	if not powered_sites.has(site_id):
		powered_sites[site_id] = {"diesel": 0.0, "spark_plug": false, "active": false}
	return powered_sites[site_id]


func is_site_powered(site_id: int) -> bool:
	return bool(get_site_power_state(site_id).get("active", false))


func is_tower_activated(site_id: int) -> bool:
	return activated_towers.has(site_id)


func get_activated_tower_count() -> int:
	return activated_towers.size()


func get_relay_escalation_tier() -> int:
	return relay_escalation_tier


func service_site_generator(site_id: int, add_diesel: float, add_plug: bool) -> Dictionary:
	var st: Dictionary = get_site_power_state(site_id)
	st["diesel"] = clampf(float(st["diesel"]) + add_diesel, 0.0, 20.0)
	if add_plug:
		st["spark_plug"] = true
	var became_active: bool = (not bool(st["active"])) and float(st["diesel"]) >= 1.0 and bool(st["spark_plug"])
	if became_active:
		st["active"] = true
		state_changed.emit("generator_active", str(site_id))
	return st


func activate_relay_tower(site_id: int, world_pos: Vector3, tower_name: String) -> bool:
	if is_tower_activated(site_id):
		return false
	# 74 unique 0.05 MHz channels across 148.20..151.85 MHz (no collisions across 28+ relays)
	var freq: float = 148.20 + float(site_id % 74) * 0.05
	activated_towers[site_id] = {
		"pos": world_pos,
		"name": tower_name,
		"freq_mhz": freq,
	}
	var new_tier: int = mini(3, activated_towers.size())
	if new_tier != relay_escalation_tier:
		relay_escalation_tier = new_tier
		state_changed.emit("escalation", str(relay_escalation_tier))
	state_changed.emit("tower_activated", str(site_id))
	return true


func add_carved_blaze(world_pos: Vector3, surface_normal: Vector3) -> Dictionary:
	var chunk_coord := Vector2i(floori(world_pos.x / WorldBlueprint.CHUNK_SIZE), floori(world_pos.z / WorldBlueprint.CHUNK_SIZE))
	var entry := {
		"chunk": chunk_coord,
		"world_pos": world_pos,
		"normal": surface_normal.normalized(),
	}
	carved_blazes.append(entry)
	state_changed.emit("blaze", "%d_%d" % [chunk_coord.x, chunk_coord.y])
	return entry


func get_blazes_in_chunk(chunk_coord: Vector2i) -> Array:
	var out: Array = []
	for b in carved_blazes:
		if b["chunk"] == chunk_coord:
			out.append(b)
	return out


func set_dropped_bag(kind: String, world_pos: Vector3, yaw: float) -> void:
	dropped_bags[kind] = {
		"placed": true,
		"world_pos": world_pos,
		"yaw": yaw,
	}
	state_changed.emit("bag_dropped", kind)


func clear_dropped_bag(kind: String) -> void:
	if dropped_bags.has(kind):
		dropped_bags.erase(kind)
		state_changed.emit("bag_picked", kind)


func get_dropped_bag(kind: String) -> Dictionary:
	return dropped_bags.get(kind, {})


func add_log_entry(date_str: String, time_str: String, weather_str: String, title: String, body: String) -> void:
	logbook_entries.append({
		"date": date_str,
		"time": time_str,
		"weather": weather_str,
		"title": title,
		"body": body,
	})
	state_changed.emit("logbook", title)


func capture_runtime_state(world_pos: Vector3, yaw: float, inv: SurvivalInventory, clock: WorldClockWeather, p_playtime_sec: float = -1.0) -> void:
	player_state = inv.export_save_dict() if inv != null else {}
	player_state["world_pos"] = [world_pos.x, world_pos.y, world_pos.z]
	player_state["yaw"] = yaw
	if p_playtime_sec >= 0.0:
		playtime_sec = p_playtime_sec
	saved_timestamp_iso = Time.get_datetime_string_from_system(false, true)
	settings_snapshot = {
		"game": GameSettingsService.get_service().to_dict(),
		"accessibility": UISettingsState.get_state().to_dict(),
	}
	if clock != null:
		clock_state = {
			"day_index": clock.day_index,
			"time_of_day_sec": clock.time_of_day_sec,
			"weather": clock.weather,
			"snow_cover": clock.snow_cover,
			"date_str": clock.get_date_string(),
			"time_str": clock.get_time_string(),
			"weather_str": clock.get_weather_string(),
		}


func save_to_disk(path: String = "user://detour_world_delta.json") -> Error:
	var ser_towers: Dictionary = {}
	for k in activated_towers.keys():
		var t: Dictionary = activated_towers[k]
		var vp: Vector3 = t["pos"]
		ser_towers[str(k)] = {"pos": [vp.x, vp.y, vp.z], "name": t["name"], "freq_mhz": t["freq_mhz"]}

	var ser_blazes: Array = []
	for b in carved_blazes:
		var wp: Vector3 = b["world_pos"]
		var nrm: Vector3 = b["normal"]
		ser_blazes.append({"chunk": [b["chunk"].x, b["chunk"].y], "world_pos": [wp.x, wp.y, wp.z], "normal": [nrm.x, nrm.y, nrm.z]})

	var ser_bags: Dictionary = {}
	for bk in dropped_bags.keys():
		var bg: Dictionary = dropped_bags[bk]
		var wp: Vector3 = bg["world_pos"]
		ser_bags[bk] = {"placed": true, "world_pos": [wp.x, wp.y, wp.z], "yaw": float(bg["yaw"])}

	var ser_dropped_items: Array = []
	for di in dropped_items:
		var di_wp: Vector3 = di["world_pos"]
		ser_dropped_items.append({"item_id": String(di["item_id"]), "qty": float(di["qty"]), "world_pos": [di_wp.x, di_wp.y, di_wp.z]})

	var ser_strokes: Array = []
	for st in map_strokes:
		var pts_ser: Array = []
		for p in st.get("points", []):
			if p is Vector2:
				pts_ser.append([(p as Vector2).x, (p as Vector2).y])
			elif p is Vector2i:
				pts_ser.append([float((p as Vector2i).x), float((p as Vector2i).y)])
		ser_strokes.append({
			"color_idx": int(st.get("color_idx", 0)),
			"points": pts_ser,
			"stamp": String(st.get("stamp", "")),
			"space": String(st.get("space", "px")),
		})

	var payload := {
		"schema_version": SAVE_SCHEMA_VERSION,
		"world_seed": world_seed,
		"world_size_m": world_size_m,
		"playtime_sec": playtime_sec,
		"saved_timestamp_iso": saved_timestamp_iso,
		"relay_escalation_tier": relay_escalation_tier,
		"finale_state": finale_state,
		"world_radio_states": world_radio_states,
		"settings_snapshot": settings_snapshot,
		"powered_sites": powered_sites,
		"activated_towers": ser_towers,
		"collected_pickups": collected_pickups,
		"carved_blazes": ser_blazes,
		"dropped_bags": ser_bags,
		"dropped_items": ser_dropped_items,
		"map_strokes": ser_strokes,
		"logbook_entries": logbook_entries,
		"cold_open_completed": cold_open_completed,
		"cold_open_escape_sec": cold_open_escape_sec,
		"discovered_clues": discovered_clues,
		"player_state": player_state,
		"clock_state": clock_state,
	}
	var base_dir := path.get_base_dir()
	if base_dir != "" and not DirAccess.dir_exists_absolute(base_dir):
		DirAccess.make_dir_recursive_absolute(base_dir)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(payload, "\t"))
	return OK


func load_from_disk(path: String = "user://detour_world_delta.json") -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = parsed

	var saved_size: float = float(d.get("world_size_m", 32000.0))
	if absf(saved_size - world_size_m) > 1.0:
		push_warning("[ChunkDeltaStore] Save world_size_m (%.0f) mismatches current world (%.0f) — ignoring stale save." % [saved_size, world_size_m])
		return false

	powered_sites.clear()
	for k in d.get("powered_sites", {}).keys():
		powered_sites[int(k)] = d["powered_sites"][k]
	activated_towers.clear()
	for k in d.get("activated_towers", {}).keys():
		var tw: Dictionary = d["activated_towers"][k]
		var pa: Array = tw["pos"]
		activated_towers[int(k)] = {"pos": Vector3(pa[0], pa[1], pa[2]), "name": String(tw["name"]), "freq_mhz": float(tw["freq_mhz"])}
	relay_escalation_tier = int(d.get("relay_escalation_tier", mini(3, activated_towers.size())))
	collected_pickups = d.get("collected_pickups", {})
	carved_blazes.clear()
	for b in d.get("carved_blazes", []):
		var ca: Array = b["chunk"]
		var wp: Array = b["world_pos"]
		var nr: Array = b["normal"]
		carved_blazes.append({"chunk": Vector2i(int(ca[0]), int(ca[1])), "world_pos": Vector3(wp[0], wp[1], wp[2]), "normal": Vector3(nr[0], nr[1], nr[2])})
	dropped_bags.clear()
	for bk in d.get("dropped_bags", {}).keys():
		var bg: Dictionary = d["dropped_bags"][bk]
		var wp: Array = bg["world_pos"]
		dropped_bags[String(bk)] = {"placed": true, "world_pos": Vector3(wp[0], wp[1], wp[2]), "yaw": float(bg["yaw"])}
	dropped_items.clear()
	for di in d.get("dropped_items", []):
		if di is Dictionary and (di as Dictionary).has("world_pos"):
			var dwp: Array = di["world_pos"]
			dropped_items.append({"item_id": String(di["item_id"]), "qty": float(di.get("qty", 1.0)), "world_pos": Vector3(float(dwp[0]), float(dwp[1]), float(dwp[2]))})
	map_strokes.clear()
	for st in d.get("map_strokes", []):
		var space_str: String = String(st.get("space", "px"))
		var pts_out: Array = []
		for p in st.get("points", []):
			if p is Array and (p as Array).size() >= 2:
				if space_str == "world":
					pts_out.append(Vector2(float(p[0]), float(p[1])))
				else:
					pts_out.append(Vector2i(int(p[0]), int(p[1])))
		var entry := {"color_idx": int(st.get("color_idx", 0)), "points": pts_out, "space": space_str}
		var stamp_str := String(st.get("stamp", ""))
		if stamp_str != "":
			entry["stamp"] = stamp_str
		map_strokes.append(entry)
	if d.has("logbook_entries") and not d["logbook_entries"].is_empty():
		logbook_entries = d["logbook_entries"]
	playtime_sec = float(d.get("playtime_sec", 0.0))
	saved_timestamp_iso = String(d.get("saved_timestamp_iso", ""))
	if d.has("finale_state") and d["finale_state"] is Dictionary:
		finale_state = (d["finale_state"] as Dictionary).duplicate(true)
	if not finale_state.has("mental_strain"):
		finale_state["mental_strain"] = 6.0
	if not finale_state.has("radio_calls_answered"):
		finale_state["radio_calls_answered"] = 0
	if not finale_state.has("blight_hits"):
		finale_state["blight_hits"] = 0
	if not finale_state.has("being_sightings"):
		finale_state["being_sightings"] = 0
	if not finale_state.has("being_hits"):
		finale_state["being_hits"] = 0
	if not finale_state.has("hf_hatch_inspected"):
		finale_state["hf_hatch_inspected"] = false
	if d.has("world_radio_states") and d["world_radio_states"] is Dictionary:
		world_radio_states = (d["world_radio_states"] as Dictionary).duplicate(true)
	if d.has("settings_snapshot") and d["settings_snapshot"] is Dictionary:
		settings_snapshot = (d["settings_snapshot"] as Dictionary).duplicate(true)
	cold_open_completed = bool(d.get("cold_open_completed", false))
	cold_open_escape_sec = float(d.get("cold_open_escape_sec", 0.0))
	discovered_clues = d.get("discovered_clues", {})
	player_state = d.get("player_state", {})
	clock_state = d.get("clock_state", {})
	return true