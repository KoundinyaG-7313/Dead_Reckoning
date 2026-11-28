class_name WorldInteractionController
extends Node

const INTERACT_RANGE: float = 2.8

var _player: ThirdPersonPlayer
var _inventory: SurvivalInventory
var _delta_store: ChunkDeltaStore
var _clock: WorldClockWeather
var _ui: DiegeticUIOverlays
var _sampler: TerrainSampler
var _origin: FloatingOrigin
var _streamer: ChunkStreamer
var _world_root: Node3D
var _moon: DirectionalLight3D
var _rim: DirectionalLight3D
var _env: WorldEnvironment
var _rain_fx: GPUParticles3D
var _snow_fx: GPUParticles3D

var _dropped_bag_nodes: Dictionary = {} # kind -> Node3D
var _spawned_blaze_keys: Dictionary = {}
var _active_blazes_root: Node3D
var _flares_root: Node3D
var _hovered_target: Node = null
var _barrier_node: Node3D = null  # Phase 5: checkpoint_barrier gantry arm for tween raise


func setup(p_world: CascadeWorldBuilder, p_player: ThirdPersonPlayer, p_inv: SurvivalInventory, p_store: ChunkDeltaStore, p_clock: WorldClockWeather, p_ui: DiegeticUIOverlays, rain: GPUParticles3D, snow: GPUParticles3D) -> void:
	_world_root = p_world
	_player = p_player
	_inventory = p_inv
	_delta_store = p_store
	_clock = p_clock
	_ui = p_ui
	_sampler = p_world.sampler
	_origin = p_world.floating_origin
	_streamer = p_world.chunk_streamer
	_rain_fx = rain
	_snow_fx = snow
	_moon = p_world.get_node_or_null("MoonlightKey") as DirectionalLight3D
	_rim = p_world.get_node_or_null("CanopySkyRim") as DirectionalLight3D
	_env = p_world.get_node_or_null("CascadeAtmosphere") as WorldEnvironment

	_active_blazes_root = Node3D.new()
	_active_blazes_root.name = "PersistentBlazes"
	_world_root.add_child(_active_blazes_root)

	_flares_root = Node3D.new()
	_flares_root.name = "ActiveRoadFlares"
	_world_root.add_child(_flares_root)

	if _streamer != null:
		if not _streamer.chunk_loaded.is_connected(_on_chunk_loaded):
			_streamer.chunk_loaded.connect(_on_chunk_loaded)
	if _origin != null and not _origin.origin_shifted.is_connected(_on_origin_shifted):
		_origin.origin_shifted.connect(_on_origin_shifted)

	_sync_all_active_landmarks()
	_restore_dropped_bags()


func _process(_delta: float) -> void:
	if _player == null or _player.controls_locked:
		if _ui != null:
			_ui.show_interaction_prompt(false)
		return
	_update_focus_raycast()


func _unhandled_input(event: InputEvent) -> void:
	if _player == null or _player.controls_locked:
		return
	if not (event is InputEventKey):
		return
	var ek: InputEventKey = event as InputEventKey
	if not ek.pressed or ek.echo:
		return

	match ek.keycode:
		KEY_TAB:
			_ui.open_sheet(DiegeticUIOverlays.ActiveSheet.BAG_INSPECT)
			get_viewport().set_input_as_handled()
		KEY_M:
			_ui.open_sheet(DiegeticUIOverlays.ActiveSheet.USGS_MAP)
			get_viewport().set_input_as_handled()
		KEY_J, KEY_L:
			_ui.open_sheet(DiegeticUIOverlays.ActiveSheet.LOGBOOK)
			get_viewport().set_input_as_handled()
		KEY_R:
			_ui.open_sheet(DiegeticUIOverlays.ActiveSheet.RADIO_FACE)
			get_viewport().set_input_as_handled()
		KEY_B:
			_ui.toggle_compass()
			get_viewport().set_input_as_handled()
		KEY_E:
			if _ui != null and _ui.active_sheet != DiegeticUIOverlays.ActiveSheet.NONE:
				return
			_try_interact_hovered()
			get_viewport().set_input_as_handled()
		KEY_Q:
			if _ui != null and _ui.active_sheet != DiegeticUIOverlays.ActiveSheet.NONE:
				return
			throw_road_flare()
			get_viewport().set_input_as_handled()
		KEY_X:
			if _ui != null and _ui.active_sheet != DiegeticUIOverlays.ActiveSheet.NONE:
				return
			carve_tree_blaze()
			get_viewport().set_input_as_handled()
		KEY_G:
			toggle_drop_bag("rucksack")
			get_viewport().set_input_as_handled()
		KEY_H:
			toggle_drop_bag("duffel")
			get_viewport().set_input_as_handled()


func _update_focus_raycast() -> void:
	_hovered_target = null
	if _player.camera == null:
		return
	var cam := _player.camera
	var space := _player.get_world_3d().direct_space_state
	if space == null:
		return
	var from := cam.global_position
	var to := from + (-cam.global_transform.basis.z * 5.6)
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [_player.get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		# Check proximity fallback to nearby interactables / water edge
		var water_hint := _check_creek_water_proximity()
		_ui.show_interaction_prompt(water_hint != "", water_hint)
		return

	var col: Object = hit["collider"]
	if col is Node:
		var n: Node = col as Node
		while n != null:
			if n.has_meta("interact_type"):
				if _player.global_position.distance_to(hit["position"]) <= 3.6:
					_hovered_target = n
					_ui.show_interaction_prompt(true, "[E] " + String(n.get_meta("interact_label", "Interact")))
					return
				break
			n = n.get_parent()

	var w_hint := _check_creek_water_proximity()
	_ui.show_interaction_prompt(w_hint != "", w_hint)


func _check_creek_water_proximity() -> String:
	if _sampler == null or _origin == null or _player == null:
		return ""
	var wp := _origin.local_to_world(_player.global_position)
	var sp := _sampler.sample_point(wp.x, wp.z)
	if float(sp["river_dist"]) < float(sp["river_half_width"]) + 1.8:
		return "[E] Fill Canteen (Untreated River Water)"
	return ""


func _try_interact_hovered() -> void:
	if _hovered_target == null or not is_instance_valid(_hovered_target):
		if _check_creek_water_proximity() != "":
			_inventory.refill_raw_creek_water()
		return
	var kind: String = String(_hovered_target.get_meta("interact_type"))
	match kind:
		"pickup":
			var pid: String = String(_hovered_target.get_meta("pickup_id", ""))
			var lkind: String = String(_hovered_target.get_meta("loot_kind", "ration"))
			if not _delta_store.is_pickup_collected(pid):
				_delta_store.mark_pickup_collected(pid)
				var msg: String = _inventory.grant_pickup(lkind)
				if msg != "":
					_ui._show_toast(msg)
				_hovered_target.visible = false
				if _hovered_target.has_node("CollisionShape3D"):
					(_hovered_target.get_node("CollisionShape3D") as CollisionShape3D).disabled = true
		"generator":
			var sid: int = int(_hovered_target.get_meta("site_id", -1))
			var st: Dictionary = _delta_store.get_site_power_state(sid)
			if bool(st["active"]):
				_ui._show_toast("Generator humming steadily — sanctuary powered.")
				return
			var used_d: float = 0.0
			var used_p: bool = false
			if float(st["diesel"]) < 1.0 and _inventory.diesel_liters >= 1.0:
				_inventory.diesel_liters = maxf(0.0, _inventory.diesel_liters - 2.0)
				used_d = 2.0
			if not bool(st["spark_plug"]) and _inventory.spark_plugs >= 1:
				_inventory.spark_plugs -= 1
				used_p = true
			var updated: Dictionary = _delta_store.service_site_generator(sid, used_d, used_p)
			if bool(updated["active"]):
				_ui._show_toast("Generator roared to life! Sanctuary power & lights restored.")
				_delta_store.add_log_entry(_clock.get_date_string(), _clock.get_time_string(), _clock.get_weather_string(), "POWER RESTORED", "Repaired diesel generator at Site #%d." % sid)
				_apply_site_power_visuals(sid)
			else:
				var need_d: String = "Needs Diesel Can" if float(updated["diesel"]) < 1.0 else ""
				var need_p: String = "Needs Spark Plug" if not bool(updated["spark_plug"]) else ""
				_ui._show_toast("Generator incomplete (%s %s). Use Mechanic's Tools once stocked." % [need_d, need_p])
		"relay_breaker":
			var sid: int = int(_hovered_target.get_meta("site_id", -1))
			if not _delta_store.is_site_powered(sid):
				_ui._show_toast("No grid voltage — repair and fuel site Generator first.")
				return
			var wp := _origin.local_to_world((_hovered_target as Node3D).global_position)
			var tname := String(_hovered_target.get_meta("site_name", "Relay Tower"))
			if _delta_store.activate_relay_tower(sid, wp, tname):
				var freq: float = _delta_store.activated_towers[sid]["freq_mhz"]
				_ui._show_toast("BREAKER LOCKED! %s transmitting at %.2f MHz — valley hum echoing!" % [tname, freq])
				_delta_store.add_log_entry(_clock.get_date_string(), _clock.get_time_string(), _clock.get_weather_string(), "RELAY BREAKER THROWN", "%s active on %.2f MHz. Triangulate on USGS Map!" % [tname, freq])
				_apply_tower_visuals(sid)
		"cot":
			_inventory.rest_sleep(7.0)
			if _clock != null:
				_clock.skip_hours(7.0, _moon, _rim, _env, _rain_fx, _snow_fx)
			_delta_store.add_log_entry(_clock.get_date_string(), _clock.get_time_string(), _clock.get_weather_string(), "RESTED ON COT", "Woke rested at cabin shelter.")
		"stove":
			var _stove_site: int = int(_hovered_target.get_meta("site_id", -1))
			_inventory.warmth = 100.0
			if not _inventory.boil_raw_water():
				_ui._show_toast("Warmed beside lit cabin woodstove (Site #%d)." % _stove_site)
		"dropped_bag":
			var bkind: String = String(_hovered_target.get_meta("bag_kind", "rucksack"))
			if _inventory.pickup_bag(bkind):
				_delta_store.clear_dropped_bag(bkind)
				_hovered_target.queue_free()
				_dropped_bag_nodes.erase(bkind)
		"raise_barrier":
			# Phase 5: quarantine gate — requires all 3 RF relay towers online
			if _delta_store.quarantine_gate_open:
				_ui._show_toast("Quarantine barrier already raised — road is clear.")
				return
			var towers_online: int = _delta_store.get_activated_tower_count()
			if towers_online < _delta_store.TOWERS_NEEDED_FOR_FINALE:
				_ui._show_toast(
					"RF relay grid offline (%d / %d active) — barrier control locked." % [towers_online, _delta_store.TOWERS_NEEDED_FOR_FINALE]
				)
				return
			# Raise the barrier arm via tween on the gantry node
			_delta_store.quarantine_gate_open = true
			_delta_store.state_changed.emit("quarantine_gate_open", "")
			_delta_store.add_log_entry(
				_clock.get_date_string(), _clock.get_time_string(), _clock.get_weather_string(),
				"QUARANTINE BARRIER RAISED",
				"All %d relay towers active — emergency override accepted. Road north is open." % _delta_store.TOWERS_NEEDED_FOR_FINALE
			)
			_ui._show_toast("BARRIER RAISED — Quarantine override accepted. Head north.")
			# Find gantry & tween-rotate arm ~90 deg up
			var gantry: Node3D = null
			for lm in _streamer.get_active_landmarks():
				var lnode: Node3D = lm["node"]
				if is_instance_valid(lnode):
					var g: Node = lnode.find_child("CheckpointGantry", true, false)
					if g is Node3D:
						gantry = g as Node3D
						break
			if gantry != null:
				_barrier_node = gantry
				var arm: Node3D = gantry.find_child("CheckpointBarrierModel", true, false) as Node3D
				if arm != null:
					var tw := arm.create_tween()
					tw.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
					tw.tween_property(arm, "rotation:x", -PI * 0.46, 2.4)
		"activate_hf":
			# Phase 5: HF transceiver — triggers finale sequence
			if _delta_store.finale_triggered:
				_ui._show_toast("HF signal already transmitted — await rescue.")
				return
			if not _delta_store.quarantine_gate_open:
				_ui._show_toast("Gate still locked — activate all relay towers first.")
				return
			_delta_store.finale_triggered = true
			_delta_store.state_changed.emit("finale_triggered", "")
			_delta_store.add_log_entry(
				_clock.get_date_string(), _clock.get_time_string(), _clock.get_weather_string(),
				"HF SIGNAL TRANSMITTED",
				"Emergency beacon on 156.80 MHz — Forestry District dispatch responding. Coordinates locked. Hold position."
			)
			if _player != null:
				_player.controls_locked = true
			if _ui != null:
				_ui.play_finale_sequence()


func throw_road_flare() -> bool:
	if _inventory == null or not _inventory.consume_road_flare():
		_ui._show_toast("No Emergency Road Flares remaining!")
		return false
	var flare := Node3D.new()
	flare.name = "LitRoadFlare"
	var forward: Vector3 = -Basis(Vector3.UP, _player.rotation.y).z
	var drop_local: Vector3 = _player.global_position + forward * 1.4
	if _sampler != null and _origin != null:
		var wp := _origin.local_to_world(drop_local)
		drop_local.y = _origin.world_to_local(Vector3(wp.x, _sampler.get_height(wp.x, wp.z) + 0.04, wp.z)).y
	flare.position = drop_local
	_flares_root.add_child(flare)

	var body := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.025; cm.bottom_radius = 0.025; cm.height = 0.28
	body.mesh = cm
	body.rotation = Vector3(PI * 0.5, randf_range(0.0, TAU), 0.0)
	body.material_override = ForestMaterials.build_emissive_material(Color(1.0, 0.14, 0.08), 8.5)
	flare.add_child(body)

	var lt := OmniLight3D.new()
	lt.position = Vector3(0.0, 0.25, 0.0)
	lt.light_color = Color(1.0, 0.18, 0.10)
	lt.light_energy = 7.2
	lt.omni_range = 24.0
	lt.shadow_enabled = false
	flare.add_child(lt)
	_ui._show_toast("Struck emergency magnesium road flare! (%d left)" % _inventory.road_flares)
	return true


func carve_tree_blaze() -> bool:
	if _inventory == null or not _inventory.has_utility_knife or _player == null or _origin == null:
		return false
	var wp: Vector3 = _origin.local_to_world(_player.global_position + Vector3(0, 1.15, 0) - Basis(Vector3.UP, _player.rotation.y).z * 0.85)
	var blaze := _delta_store.add_carved_blaze(wp, Basis(Vector3.UP, _player.rotation.y).z)
	_spawn_blaze_node(blaze)
	_ui._show_toast("Carved utility-knife trail blaze.")
	return true


func toggle_drop_bag(kind: String) -> bool:
	if kind == "rucksack":
		if _inventory.has_rucksack:
			if _inventory.drop_bag("rucksack"):
				var drop_p: Vector3 = _ground_offset_pos(-Basis(Vector3.UP, _player.rotation.y).x * 0.85)
				_delta_store.set_dropped_bag("rucksack", _origin.local_to_world(drop_p), _player.rotation.y)
				_spawn_dropped_bag_node("rucksack", drop_p, _player.rotation.y)
				return true
		elif _dropped_bag_nodes.has("rucksack") and is_instance_valid(_dropped_bag_nodes["rucksack"]):
			var bn: Node3D = _dropped_bag_nodes["rucksack"]
			if _player.global_position.distance_to(bn.global_position) <= 3.2 and _inventory.pickup_bag("rucksack"):
				_delta_store.clear_dropped_bag("rucksack")
				bn.queue_free()
				_dropped_bag_nodes.erase("rucksack")
				return true
	elif kind == "duffel":
		if _inventory.has_duffel:
			if _inventory.drop_bag("duffel"):
				var drop_p: Vector3 = _ground_offset_pos(Basis(Vector3.UP, _player.rotation.y).x * 0.85)
				_delta_store.set_dropped_bag("duffel", _origin.local_to_world(drop_p), _player.rotation.y)
				_spawn_dropped_bag_node("duffel", drop_p, _player.rotation.y)
				return true
		elif _dropped_bag_nodes.has("duffel") and is_instance_valid(_dropped_bag_nodes["duffel"]):
			var bn_d: Node3D = _dropped_bag_nodes["duffel"]
			if _player.global_position.distance_to(bn_d.global_position) <= 3.2 and _inventory.pickup_bag("duffel"):
				_delta_store.clear_dropped_bag("duffel")
				bn_d.queue_free()
				_dropped_bag_nodes.erase("duffel")
				return true
	return false


func _ground_offset_pos(rel_offset: Vector3) -> Vector3:
	var p: Vector3 = _player.global_position + rel_offset
	if _sampler != null and _origin != null:
		var wp := _origin.local_to_world(p)
		p.y = _origin.world_to_local(Vector3(wp.x, _sampler.get_height(wp.x, wp.z), wp.z)).y
	return p


func _spawn_dropped_bag_node(kind: String, local_pos: Vector3, yaw: float) -> void:
	if _dropped_bag_nodes.has(kind) and is_instance_valid(_dropped_bag_nodes[kind]):
		_dropped_bag_nodes[kind].queue_free()
	var holder := StaticBody3D.new()
	holder.name = "Dropped_" + kind
	holder.position = local_pos
	holder.rotation.y = yaw
	holder.set_meta("interact_type", "dropped_bag")
	holder.set_meta("bag_kind", kind)
	holder.set_meta("interact_label", "Pick Up Large Rucksack" if kind == "rucksack" else "Pick Up Duffel Bag")
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = Vector3(0.55, 0.45, 0.55)
	col.shape = bs; col.position = Vector3(0.0, 0.22, 0.0)
	holder.add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.46, 0.52, 0.30) if kind == "rucksack" else Vector3(0.62, 0.34, 0.32)
	mi.mesh = bm
	mi.position = Vector3(0.0, bm.size.y * 0.5, 0.0)
	mi.material_override = ForestMaterials.build_canvas_material(Color(0.18, 0.24, 0.16) if kind == "rucksack" else Color(0.24, 0.21, 0.17))
	holder.add_child(mi)
	_world_root.add_child(holder)
	_dropped_bag_nodes[kind] = holder


func _spawn_blaze_node(blaze: Dictionary) -> void:
	var wp: Vector3 = blaze["world_pos"]
	var key := "%.2f_%.2f_%.2f" % [wp.x, wp.y, wp.z]
	if _spawned_blaze_keys.has(key) and is_instance_valid(_spawned_blaze_keys[key]):
		return
	var n := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(0.18, 0.24, 0.06)
	n.mesh = bm
	n.material_override = ForestMaterials.load_pbr_material("brown_planks_03", Vector2(0.5, 0.5), Color(0.95, 0.86, 0.64), 0.72, 0.0)
	n.position = _origin.world_to_local(wp)
	n.set_meta("world_pos", wp)
	_active_blazes_root.add_child(n)
	_spawned_blaze_keys[key] = n


func _restore_dropped_bags() -> void:
	for k in _delta_store.dropped_bags.keys():
		var bg: Dictionary = _delta_store.dropped_bags[k]
		_spawn_dropped_bag_node(String(k), _origin.world_to_local(bg["world_pos"]), float(bg["yaw"]))


func _on_chunk_loaded(coord: Vector2i, _lod: int, _meta: Dictionary) -> void:
	_sync_all_active_landmarks()
	for b in _delta_store.get_blazes_in_chunk(coord):
		_spawn_blaze_node(b)


func _on_origin_shifted(shift_delta: Vector3, _new_chunk: Vector2i) -> void:
	for k in _dropped_bag_nodes.keys():
		var bn: Node3D = _dropped_bag_nodes[k]
		if is_instance_valid(bn):
			bn.position -= shift_delta
	for ch in _active_blazes_root.get_children():
		if ch is Node3D:
			(ch as Node3D).position -= shift_delta
	for ch in _flares_root.get_children():
		if ch is Node3D:
			(ch as Node3D).position -= shift_delta


func _sync_all_active_landmarks() -> void:
	if _streamer == null or _delta_store == null:
		return
	for lm in _streamer.get_active_landmarks():
		var sid: int = int(lm["id"])
		var lnode: Node3D = lm["node"]
		if not is_instance_valid(lnode):
			continue
		if _delta_store.is_site_powered(sid):
			_apply_site_power_visuals(sid)
		if _delta_store.is_tower_activated(sid):
			_apply_tower_visuals(sid)
		# Disable already-collected pickups
		for child in _collect_all_nodes(lnode):
			if child.has_meta("pickup_id") and _delta_store.is_pickup_collected(String(child.get_meta("pickup_id"))):
				if child is Node3D:
					(child as Node3D).visible = false
				if child.has_node("CollisionShape3D"):
					(child.get_node("CollisionShape3D") as CollisionShape3D).disabled = true


func _apply_site_power_visuals(sid: int) -> void:
	if _streamer == null:
		return
	for lm in _streamer.get_active_landmarks():
		if int(lm["id"]) == sid and is_instance_valid(lm["node"]):
			for ch in _collect_all_nodes(lm["node"]):
				if ch is Light3D and ch.has_meta("sanctuary_light"):
					(ch as Light3D).visible = true
					(ch as Light3D).light_energy = float(ch.get_meta("powered_energy", 5.5))


func _apply_tower_visuals(sid: int) -> void:
	if _streamer == null:
		return
	for lm in _streamer.get_active_landmarks():
		if int(lm["id"]) == sid:
			for b in lm["beacons"]:
				b["base"] = 18.0
				var l: OmniLight3D = b["light"]
				if is_instance_valid(l):
					l.light_color = Color(0.25, 1.0, 0.55) # Shifts crimson standby to active lock beacon!


func _collect_all_nodes(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		out.append(c)
		for ch in c.get_children():
			stack.append(ch)
	return out
