class_name WorldInteractionController
extends Node

## Core Interaction & Item Loop Controller.
## - Standardized look/proximity prompts with object name, distance (m), action, and missing requirements
## - Quick-access item hotkeys [1..4] (Ration, Water, Medkit, Battery)
## - Individual dropped-item spawning & recovery (alongside Rucksack [G] and Duffel [H])
## - Wired to WorldAudioController for pickup, use, failure, generator, breaker, flare & blaze SFX

const INTERACT_RANGE: float = 3.6
const RAY_RANGE: float = 5.8

var _player: ThirdPersonPlayer
var _inventory: SurvivalInventory
var _delta_store: ChunkDeltaStore
var _clock: WorldClockWeather
var _ui: DiegeticUIOverlays
var _sampler: TerrainSampler
var _origin: FloatingOrigin
var _streamer: ChunkStreamer
var _world_root: Node3D
var _audio: WorldAudioController
var _radio_music: RadioMusicSystem
var _strain_system: MentalStrainSystem
var _finale_director: FinaleDirector
var _impacts: SurfaceImpactSystem
var _knife_cd: float = 0.0
var _active_projectiles: Array[Dictionary] = []
var _moon: DirectionalLight3D
var _rim: DirectionalLight3D
var _env: WorldEnvironment
var _rain_fx: GPUParticles3D
var _snow_fx: GPUParticles3D

var _dropped_bag_nodes: Dictionary = {} # kind -> Node3D
var _dropped_items_root: Node3D
var _spawned_blaze_keys: Dictionary = {}
var _active_blazes_root: Node3D
var _flares_root: Node3D
var _hovered_target: Node = null
var _hovered_dist_m: float = 0.0


func setup(p_world: CascadeWorldBuilder, p_player: ThirdPersonPlayer, p_inv: SurvivalInventory, p_store: ChunkDeltaStore, p_clock: WorldClockWeather, p_ui: DiegeticUIOverlays, rain: GPUParticles3D, snow: GPUParticles3D) -> void:
	InputRebindService.ensure_actions()
	_world_root = p_world
	_player = p_player
	_inventory = p_inv
	_delta_store = p_store
	_clock = p_clock
	_ui = p_ui
	_sampler = p_world.sampler
	_origin = p_world.floating_origin
	_streamer = p_world.chunk_streamer
	_audio = p_world.get_node_or_null("WorldAudioController") as WorldAudioController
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

	_dropped_items_root = Node3D.new()
	_dropped_items_root.name = "DroppedWorldItems"
	_world_root.add_child(_dropped_items_root)

	if _inventory != null and not _inventory.item_action_sfx.is_connected(_on_item_action_sfx):
		_inventory.item_action_sfx.connect(_on_item_action_sfx)
	if _inventory != null and not _inventory.equipped_changed.is_connected(_on_equipped_changed):
		_inventory.equipped_changed.connect(_on_equipped_changed)
	if _player != null and _inventory != null:
		_player.set_held_item_visual(_inventory.equipped_item_id)

	if _streamer != null:
		if not _streamer.chunk_loaded.is_connected(_on_chunk_loaded):
			_streamer.chunk_loaded.connect(_on_chunk_loaded)
	if _origin != null and not _origin.origin_shifted.is_connected(_on_origin_shifted):
		_origin.origin_shifted.connect(_on_origin_shifted)

	_sync_all_active_landmarks()
	_restore_dropped_bags()
	_restore_dropped_items()


func _on_item_action_sfx(sfx_tag: String, success: bool) -> void:
	if _audio == null:
		_audio = _world_root.get_node_or_null("WorldAudioController") as WorldAudioController
	if _audio == null or sfx_tag == "":
		return
	if success:
		if sfx_tag.begins_with("ui_"):
			_audio.play_ui_sfx(sfx_tag, -4.0)
		else:
			_audio.play_gear_sfx(sfx_tag, -1.5)
	else:
		_audio.play_ui_sfx("ui_error", -4.0)


func set_impact_system(p_impacts: SurfaceImpactSystem) -> void:
	_impacts = p_impacts


func _process(delta: float) -> void:
	_knife_cd = maxf(0.0, _knife_cd - delta)
	_step_projectiles(delta)
	if _player == null or _player.controls_locked:
		if _ui != null:
			_ui.show_interaction_prompt(false)
		return
	if _audio == null and _world_root != null:
		_audio = _world_root.get_node_or_null("WorldAudioController") as WorldAudioController
	_update_focus_raycast()


func _on_equipped_changed(item_id: String, _slot_idx: int) -> void:
	if _player != null:
		_player.set_held_item_visual(item_id)


func use_equipped_item() -> void:
	if _inventory == null or _player == null:
		return
	var iid: String = _inventory.equipped_item_id
	if iid == "":
		return
	_player.pulse_held_item_use()
	match iid:
		"flashlight":
			if _inventory.flashlight_battery <= 0.1 and _inventory.batteries > 0:
				_inventory.swap_battery()
			else:
				_player.flashlight_enabled = not _player.flashlight_enabled
				if _player.flashlight != null:
					_player.flashlight.visible = _player.flashlight_enabled
		"ration":
			_inventory.eat_ration()
			if _inventory.rations <= 0:
				_inventory.equip_item("", -1)
		"water", "canteen":
			_inventory.drink_water()
		"medkit":
			_inventory.use_medkit()
			if _inventory.medkits <= 0:
				_inventory.equip_item("", -1)
		"battery":
			_inventory.swap_battery()
			if _inventory.batteries <= 0:
				_inventory.equip_item("", -1)
		"flare":
			throw_road_flare()
			if _inventory.road_flares <= 0:
				_inventory.equip_item("", -1)
		"knife":
			perform_knife_slash()
		"compass":
			if _ui != null:
				_ui.toggle_compass()
		"radio":
			if _ui != null:
				_ui.open_sheet(DiegeticUIOverlays.ActiveSheet.RADIO_FACE)
		"usgs_map":
			if _ui != null:
				_ui.open_sheet(DiegeticUIOverlays.ActiveSheet.USGS_MAP)
		"tools", "mechanic_tools", "diesel":
			_try_interact_hovered()


func _unhandled_input(event: InputEvent) -> void:
	if _player == null or _player.controls_locked:
		return
	var firearm_equipped: bool = (_inventory != null and _inventory.equipped_item_id in ["pistol", "rifle"])
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if firearm_equipped:
					return
				if _ui == null or _ui.active_sheet == DiegeticUIOverlays.ActiveSheet.NONE:
					use_equipped_item()
					get_viewport().set_input_as_handled()
			elif mb.button_index == MOUSE_BUTTON_RIGHT and not firearm_equipped:
				if _ui == null or _ui.active_sheet == DiegeticUIOverlays.ActiveSheet.NONE:
					if _inventory != null and _inventory.equipped_item_id == "knife":
						carve_tree_blaze()
						get_viewport().set_input_as_handled()
		return
	if event.is_echo() or not event.is_pressed():
		return

	if event.is_action_pressed("toggle_inventory"):
		_ui.open_sheet(DiegeticUIOverlays.ActiveSheet.BAG_INSPECT)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_map"):
		_ui.open_sheet(DiegeticUIOverlays.ActiveSheet.USGS_MAP)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_logbook"):
		_ui.open_sheet(DiegeticUIOverlays.ActiveSheet.LOGBOOK)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_radio"):
		if firearm_equipped and (_ui == null or _ui.active_sheet == DiegeticUIOverlays.ActiveSheet.NONE):
			return
		if _inventory != null and not _inventory.has_radio:
			_ui._show_toast("No VHF transceiver carried.")
		else:
			_ui.open_sheet(DiegeticUIOverlays.ActiveSheet.RADIO_FACE)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_compass"):
		_ui.toggle_compass()
		get_viewport().set_input_as_handled()
	elif _ui == null or _ui.active_sheet == DiegeticUIOverlays.ActiveSheet.NONE:
		if event.is_action_pressed("quick_slot_1"):
			_inventory.use_quick_slot(0)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("quick_slot_2"):
			_inventory.use_quick_slot(1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("quick_slot_3"):
			_inventory.use_quick_slot(2)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("quick_slot_4"):
			_inventory.use_quick_slot(3)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("interact"):
			_try_interact_hovered()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("throw_flare"):
			throw_road_flare()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("throw_item"):
			throw_equipped_or_stone()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("place_item"):
			place_held_item()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("carve_blaze"):
			carve_tree_blaze()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("toggle_rucksack"):
			toggle_drop_bag("rucksack")
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("toggle_duffel"):
			toggle_drop_bag("duffel")
			get_viewport().set_input_as_handled()


func _update_focus_raycast() -> void:
	_hovered_target = null
	_hovered_dist_m = 0.0
	if _player.camera == null:
		return
	var cam := _player.camera
	var space := _player.get_world_3d().direct_space_state
	if space == null:
		return
	var from := cam.global_position
	var to := from + (-cam.global_transform.basis.z * RAY_RANGE)
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [_player.get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		var water_hint := _check_creek_water_proximity()
		_ui.show_interaction_prompt(water_hint != "", water_hint)
		return

	var col: Object = hit["collider"]
	if col is Node:
		var n: Node = col as Node
		while n != null:
			if n.has_meta("interact_type"):
				var dist: float = _player.global_position.distance_to(hit["position"])
				if dist <= INTERACT_RANGE:
					_hovered_target = n
					_hovered_dist_m = dist
					_ui.show_interaction_prompt(true, _format_interact_prompt(n, dist))
					return
				break
			n = n.get_parent()

	var w_hint := _check_creek_water_proximity()
	_ui.show_interaction_prompt(w_hint != "", w_hint)


func _format_interact_prompt(target: Node, dist_m: float) -> String:
	var kind: String = String(target.get_meta("interact_type", ""))
	var base_lbl: String = String(target.get_meta("interact_label", "Interact"))
	var dist_str: String = "%.1fm" % dist_m

	match kind:
		"pickup":
			var lkind: String = String(target.get_meta("loot_kind", "ration"))
			var dname: String = "Diesel Fuel (5L)" if lkind == "diesel" else ItemRegistry.get_display_name(lkind)
			var chk: Dictionary = _inventory.can_accept_pickup(lkind) if _inventory != null else {"ok": true}
			if not bool(chk.get("ok", true)):
				return "%s (%s) · %s" % [dname, dist_str, String(chk.get("reason", "Full"))]
			return "[E] Pick up %s (%s)" % [dname, dist_str]
		"dropped_item":
			var ikind: String = String(target.get_meta("loot_kind", "ration"))
			var iqty: float = float(target.get_meta("loot_qty", 1.0))
			return "[E] Recover %s (%.0f) (%s)" % [ItemRegistry.get_display_name(ikind), iqty, dist_str]
		"generator":
			var sid: int = int(target.get_meta("site_id", -1))
			if _delta_store != null:
				var st: Dictionary = _delta_store.get_site_power_state(sid)
				if bool(st.get("active", false)):
					return "[E] %s (%s · Running)" % [base_lbl, dist_str]
				var reqs: Array[String] = []
				if float(st.get("diesel", 0.0)) < 1.0:
					reqs.append("Needs 2L Diesel" if _inventory.diesel_liters < 1.0 else "Fuel Ready")
				if not bool(st.get("spark_plug", false)):
					reqs.append("Needs Spark Plug" if _inventory.spark_plugs < 1 else "Plug Ready")
				return "[E] %s (%s · %s)" % [base_lbl, dist_str, ", ".join(reqs)]
		"relay_breaker":
			var rsid: int = int(target.get_meta("site_id", -1))
			if _delta_store != null and _delta_store.is_tower_activated(rsid):
				return "Relay Active (%s · Transmitting)" % dist_str
			if _delta_store != null and not _delta_store.is_site_powered(rsid):
				return "[E] %s (%s · No Power: Fuel Generator First)" % [base_lbl, dist_str]
			return "[E] %s (%s · Power Ready)" % [base_lbl, dist_str]
		"stove":
			if _inventory != null and _inventory.raw_water_liters > 0.05:
				return "[E] Warm Up & Boil %.1fL Untreated Water (%s)" % [_inventory.raw_water_liters, dist_str]
			if _inventory != null and _inventory.alpine_meals > 0 and _inventory.clean_water_liters >= 0.35:
				return "[E] Warm Up & Cook Freeze-Dried Alpine Meal (%s)" % dist_str
			return "[E] %s (%s)" % [base_lbl, dist_str]
		"field_note":
			var ckey: String = String(target.get_meta("clue_key", ""))
			var seen: bool = _delta_store != null and _delta_store.discovered_clues.has(ckey)
			return "[E] %s (%s)" % [("Re-read Filed Document" if seen else base_lbl), dist_str]
		"body_inspect":
			var pid_b: String = String(target.get_meta("pickup_id", ""))
			var searched: bool = _delta_store != null and _delta_store.is_pickup_collected(pid_b)
			return "[E] %s (%s)" % [("Inspect Remains (Searched)" if searched else base_lbl), dist_str]
		"carcass_inspect":
			var pid_c: String = String(target.get_meta("pickup_id", ""))
			var exam: bool = _delta_store != null and _delta_store.discovered_clues.has(pid_c)
			return "[E] %s (%s)" % [("Examine Carcass (Logged)" if exam else base_lbl), dist_str]
		_:
			return "[E] %s (%s)" % [base_lbl, dist_str]

	return "[E] %s (%s)" % [base_lbl, dist_str]


func _check_creek_water_proximity() -> String:
	if _sampler == null or _origin == null or _player == null:
		return ""
	var wp := _origin.local_to_world(_player.global_position)
	var sp := _sampler.sample_point(wp.x, wp.z)
	if float(sp["river_dist"]) < float(sp["river_half_width"]) + 1.8:
		return "[E] Fill Canteen (Untreated Creek Water)"
	if _clock != null and _clock.snow_cover >= 0.25 and _inventory != null and (_inventory.clean_water_liters + _inventory.raw_water_liters) < 4.8:
		return "[E] Pack Snow into Canteen (Needs Boiling / Purifying)"
	return ""


func bind_late_systems(p_radio: RadioMusicSystem, p_strain: MentalStrainSystem, p_finale: FinaleDirector) -> void:
	_radio_music = p_radio
	_strain_system = p_strain
	_finale_director = p_finale


func _try_interact_hovered() -> void:
	if _hovered_target == null or not is_instance_valid(_hovered_target):
		if _check_creek_water_proximity() != "":
			_inventory.refill_raw_creek_water()
		return
	var kind: String = String(_hovered_target.get_meta("interact_type"))
	var target_pos: Vector3 = (_hovered_target as Node3D).global_position if _hovered_target is Node3D else _player.global_position

	match kind:
		"pickup":
			var pid: String = String(_hovered_target.get_meta("pickup_id", ""))
			var lkind: String = String(_hovered_target.get_meta("loot_kind", "ration"))
			if not _delta_store.is_pickup_collected(pid):
				var msg: String = _inventory.grant_pickup(lkind)
				if msg != "":
					_delta_store.mark_pickup_collected(pid)
					_ui._show_toast(msg)
					_hide_pickup_visual(_hovered_target)
		"dropped_item":
			var ikind: String = String(_hovered_target.get_meta("loot_kind", "ration"))
			var iqty: float = float(_hovered_target.get_meta("loot_qty", 1.0))
			var msg: String = _inventory.grant_pickup(ikind, iqty)
			if msg != "":
				_remove_dropped_item_record(_hovered_target)
				_ui._show_toast(msg)
				_hovered_target.queue_free()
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
			_inventory.vitals_changed.emit()
			var updated: Dictionary = _delta_store.service_site_generator(sid, used_d, used_p)
			if bool(updated["active"]):
				if _audio != null:
					_audio.play_world_sfx_3d("generator_start", target_pos, 3.0)
				_ui._show_toast("Generator roared to life! Sanctuary power & lights restored.")
				_delta_store.add_log_entry(_clock.get_date_string(), _clock.get_time_string(), _clock.get_weather_string(), "POWER RESTORED", "Diesel primed and plug seated at Site #%d. Heater coils and mast bulbs holding steady voltage." % sid)
				_apply_site_power_visuals(sid)
			else:
				if _audio != null:
					if used_d > 0.0 or used_p:
						_audio.play_world_sfx_3d("breaker_throw", target_pos, -1.0)
					else:
						_audio.play_ui_sfx("ui_error", -3.0)
				var need_d: String = "Needs Diesel Can" if float(updated["diesel"]) < 1.0 else ""
				var need_p: String = "Needs Spark Plug" if not bool(updated["spark_plug"]) else ""
				_ui._show_toast("Generator incomplete (%s %s)." % [need_d, need_p])
		"relay_breaker":
			var sid: int = int(_hovered_target.get_meta("site_id", -1))
			if not _delta_store.is_site_powered(sid):
				if _audio != null:
					_audio.play_ui_sfx("ui_error", -3.0)
				_ui._show_toast("No grid voltage — repair and fuel site Generator first.")
				return
			var wp := _origin.local_to_world(target_pos)
			var tname := String(_hovered_target.get_meta("site_name", "Relay Tower"))
			if _delta_store.activate_relay_tower(sid, wp, tname):
				var sp_dir := _world_root.get_node_or_null("WorldSetpieceDirector") as WorldSetpieceDirector if _world_root != null else null
				if sp_dir != null:
					sp_dir.trigger_relay_surge(sid, target_pos, tname)
				elif _audio != null:
					_audio.play_world_sfx_3d("breaker_throw", target_pos, 3.0)
				var freq: float = _delta_store.activated_towers[sid]["freq_mhz"]
				_ui._show_toast("BREAKER LOCKED! %s transmitting at %.2f MHz — valley hum echoing!" % [tname, freq])
				var tier_now: int = _delta_store.relay_escalation_tier
				var relay_obs: String = "%s energized on %.2f MHz. Receiver speaker carried a dry hum in my back teeth for six seconds before settling flat." % [tname, freq]
				if tier_now == 2:
					relay_obs = "%s energized on %.2f MHz (Relay 2/3). Portable radio jumped straight to 148.42 MHz on its own — single dull click, then dead air." % [tname, freq]
				elif tier_now >= 3:
					relay_obs = "%s energized on %.2f MHz (Relay 3/3). Steel lattice vibrates without wind; compass needle spun twice before locking north toward HF-01." % [tname, freq]
				_delta_store.add_log_entry(_clock.get_date_string(), _clock.get_time_string(), _clock.get_weather_string(), "RELAY BREAKER LOCKED (%d/3)" % tier_now, relay_obs)
				if _strain_system != null:
					_strain_system.add_strain(10.0 * float(tier_now))
				_apply_tower_visuals(sid)
				if _world_root is CascadeWorldBuilder:
					SaveSlotManager.save_to_slot("autosave", _world_root as CascadeWorldBuilder)
		"cot":
			_inventory.rest_sleep(7.0)
			if _clock != null:
				_clock.skip_hours(7.0, _moon, _rim, _env, _rain_fx, _snow_fx)
			if _strain_system != null:
				_strain_system.apply_recovery(28.0)
			_delta_store.add_log_entry(_clock.get_date_string(), _clock.get_time_string(), _clock.get_weather_string(), "RESTED ON COT", "Slept seven hours with stove banked and latch dropped. Boots dried stiff beside the hearth.")
		"stove":
			var _stove_site: int = int(_hovered_target.get_meta("site_id", -1))
			_inventory.warmth = 100.0
			_inventory.vitals_changed.emit()
			if _strain_system != null:
				_strain_system.apply_recovery(12.0)
			if _inventory.boil_raw_water():
				pass
			elif _inventory.alpine_meals > 0 and _inventory.clean_water_liters >= 0.35:
				_inventory.cook_alpine_meal(true)
			else:
				if _audio != null:
					_audio.play_gear_sfx("pickup", -6.0)
				_ui._show_toast("Warmed beside lit cabin woodstove (Site #%d)." % _stove_site)
		"dropped_bag":
			var bkind: String = String(_hovered_target.get_meta("bag_kind", "rucksack"))
			if _inventory.pickup_bag(bkind):
				_delta_store.clear_dropped_bag(bkind)
				_hovered_target.queue_free()
				_dropped_bag_nodes.erase(bkind)
		"field_note":
			_handle_field_note_interact(_hovered_target, target_pos)
		"body_inspect":
			_handle_body_inspect(_hovered_target, target_pos)
		"carcass_inspect":
			_handle_carcass_inspect(_hovered_target, target_pos)
		"radio_box":
			var rid: String = String(_hovered_target.get_meta("radio_id", "box_0"))
			var rlbl: String = String(_hovered_target.get_meta("radio_label", "Field Radio Box"))
			if _radio_music != null:
				var now_on: bool = _radio_music.toggle_world_radio_box(rid, _hovered_target as Node3D)
				_ui._show_toast("%s — %s (148.42 MHz carrier hiss)." % [rlbl, "POWERED ON" if now_on else "SWITCHED OFF"])
		"radio_box_take":
			var rid2: String = String(_hovered_target.get_meta("radio_id", "deck_0"))
			if _radio_music != null:
				if _radio_music.pickup_world_radio_box(rid2, _hovered_target as Node3D):
					_ui._show_toast("Picked up Portable Field Radio Box (+reception; deploy from [R]).")
				else:
					_ui._show_toast("Already carrying a portable radio box (deploy it from [R]).")
		"hf_hatch":
			if _finale_director != null:
				_finale_director.inspect_hf01_hatch()
		"hf_console":
			if _finale_director != null:
				_finale_director.trigger_console_interaction()
		"hf_purge":
			if _finale_director != null:
				_finale_director.trigger_purge_ending()
		"mountain_exit_gate":
			if _finale_director != null:
				_finale_director.trigger_mountain_escape_ending()


func _handle_field_note_interact(target: Node, target_pos: Vector3) -> void:
	var ckey: String = String(target.get_meta("clue_key", ""))
	var doc_id: String = String(target.get_meta("doc_id", ""))
	var doc: Dictionary = StoryLoreRegistry.get_document(doc_id)
	if doc.is_empty() or _delta_store == null:
		return
	var wp: Vector3 = _origin.local_to_world(target_pos) if _origin != null else target_pos
	var already: bool = _delta_store.discovered_clues.has(ckey)
	if _audio != null:
		_audio.play_world_sfx_3d("paper_turn", target_pos, -1.0)
	if not already:
		_delta_store.discovered_clues[ckey] = {
			"clue_key": ckey,
			"doc_id": doc_id,
			"title": String(doc.get("title", "")),
			"pin_label": String(doc.get("pin_label", "CLUE")),
			"category": String(doc.get("category", "log")),
			"reveals_hf": bool(doc.get("reveals_hf", false)),
			"world_pos": [wp.x, wp.y, wp.z],
		}
		var doc_body: String = (
			"[color=#5c4b3b][b]MEDIUM:[/b] %s  ·  [b]FILED BY:[/b] %s (%s)[/color]\n\n" % [
				String(doc.get("medium", "FIELD NOTE")),
				String(doc.get("author", "UNKNOWN")),
				String(doc.get("date", "UNDATED")),
			]
			+ String(doc.get("body", ""))
			+ "\n\n[color=#3b4f3a][b]VANCE / HAMMER-1 NOTE:[/b] %s[/color]" % String(doc.get("unit4_obs", ""))
		)
		_delta_store.add_log_entry(_clock.get_date_string(), _clock.get_time_string(), _clock.get_weather_string(), String(doc.get("title", "RECOVERED NOTE")), doc_body)
		_delta_store.state_changed.emit("clue", ckey)
		_ui._show_toast("Archived Document & Marked USGS Map: %s" % String(doc.get("pin_label", "CLUE")))
	if _ui != null:
		_ui.open_latest_logbook_entry()


func _handle_body_inspect(target: Node, target_pos: Vector3) -> void:
	if _delta_store == null:
		return
	var pid: String = String(target.get_meta("pickup_id", ""))
	var lkind: String = String(target.get_meta("loot_kind", "ration"))
	var obs_txt: String = String(target.get_meta("obs_text", "Unresponsive field personnel."))
	var btitle: String = String(target.get_meta("body_title", "REMAINS FOUND"))
	var wp: Vector3 = _origin.local_to_world(target_pos) if _origin != null else target_pos

	if not _delta_store.is_pickup_collected(pid):
		var loot_msg: String = _inventory.grant_pickup(lkind)
		if loot_msg != "":
			_delta_store.mark_pickup_collected(pid)
		_delta_store.discovered_clues[pid] = {
			"clue_key": pid,
			"title": btitle,
			"pin_label": "REMAINS",
			"category": "body",
			"reveals_hf": false,
			"world_pos": [wp.x, wp.y, wp.z],
		}
		_delta_store.add_log_entry(_clock.get_date_string(), _clock.get_time_string(), _clock.get_weather_string(), btitle, obs_txt)
		_delta_store.state_changed.emit("clue", pid)
		_ui._show_toast("%s%s" % [obs_txt.left(68) + ("..." if obs_txt.length() > 68 else ""), (" | " + loot_msg) if loot_msg != "" else ""])
	else:
		_ui._show_toast(obs_txt)


func _handle_carcass_inspect(target: Node, target_pos: Vector3) -> void:
	if _delta_store == null:
		return
	var cid: String = String(target.get_meta("pickup_id", ""))
	var obs_txt: String = String(target.get_meta("obs_text", "Untouched animal carcass."))
	var ctitle: String = String(target.get_meta("carcass_title", "ANIMAL CARCASS"))
	var wp: Vector3 = _origin.local_to_world(target_pos) if _origin != null else target_pos
	if _audio != null:
		_audio.play_gear_sfx("pickup", -8.0)
	if not _delta_store.discovered_clues.has(cid):
		_delta_store.discovered_clues[cid] = {
			"clue_key": cid,
			"title": ctitle,
			"pin_label": "UNTOUCHED KILL",
			"category": "warning",
			"reveals_hf": false,
			"world_pos": [wp.x, wp.y, wp.z],
		}
		_delta_store.add_log_entry(_clock.get_date_string(), _clock.get_time_string(), _clock.get_weather_string(), ctitle, obs_txt)
		_delta_store.state_changed.emit("clue", cid)
	_ui._show_toast(obs_txt)


func drop_inventory_item(item_id: String) -> bool:
	if _inventory == null or _player == null:
		return false
	var dropped: Dictionary = _inventory.drop_item(item_id)
	if dropped.is_empty():
		return false
	var drop_pos: Vector3 = _ground_offset_pos(-Basis(Vector3.UP, _player.rotation.y).z * 0.95 + Vector3(randf_range(-0.2, 0.2), 0.0, randf_range(-0.2, 0.2)))
	var di_id: String = String(dropped["item_id"])
	var di_qty: float = float(dropped["qty"])
	var rec_idx: int = -1
	if _delta_store != null and _origin != null:
		rec_idx = _delta_store.dropped_items.size()
		_delta_store.dropped_items.append({"item_id": di_id, "qty": di_qty, "world_pos": _origin.local_to_world(drop_pos)})
	_spawn_dropped_item_node(di_id, di_qty, drop_pos, rec_idx)
	return true


func perform_knife_slash() -> Dictionary:
	if _inventory == null or not _inventory.has_utility_knife or _player == null or _knife_cd > 0.0:
		return {"hit": false}
	_knife_cd = 0.42
	_player.pulse_held_item_use()
	var cam := _player.camera
	var origin: Vector3 = cam.global_position if cam != null else (_player.global_position + Vector3(0.0, 1.35, 0.0))
	var dir: Vector3 = -cam.global_transform.basis.z.normalized() if cam != null else -Basis(Vector3.UP, _player._yaw).z.normalized()
	var reach: float = 2.8 if (cam == null or _player.is_first_person) else 4.2

	# Check live entities first (wildlife & threats)
	var wl := _world_root.get_node_or_null("WildlifeSystem") as WildlifeSystem if _world_root != null else null
	var th := _world_root.get_node_or_null("ThreatsSystem") as ThreatsSystem if _world_root != null else null
	var w_res: Dictionary = wl.try_hit_ray(origin, dir, reach, 30.0) if wl != null else {"hit": false}
	var t_res: Dictionary = th.try_hit_ray(origin, dir, reach, 28.0) if th != null else {"hit": false}
	if bool(w_res.get("hit", false)) or bool(t_res.get("hit", false)):
		var res := w_res if (bool(w_res.get("hit", false)) and (not bool(t_res.get("hit", false)) or float(w_res["dist"]) <= float(t_res["dist"]))) else t_res
		if _impacts != null:
			_impacts.play_impact_sfx("wood_impact.wav", res["pos"] as Vector3, -1.5, 0.14)
		return res

	var space := _player.get_world_3d().direct_space_state if _player.get_world_3d() != null else null
	if space != null:
		var rq := PhysicsRayQueryParameters3D.create(origin, origin + dir * reach)
		rq.exclude = [_player.get_rid()]
		var hit := space.intersect_ray(rq)
		if not hit.is_empty():
			var hp: Vector3 = hit["position"]
			var hn: Vector3 = hit.get("normal", Vector3.UP)
			var surf := _impacts.register_impact(hp, hn, dir, hit.get("collider", null) as Node, "knife", 30.0) if _impacts != null else "wood"
			return {"hit": true, "surface": surf, "pos": hp}
	if _impacts != null:
		_impacts.play_impact_sfx("knife_slash.wav", origin + dir * 0.9, -4.0, 0.12)
	return {"hit": false}


func place_held_item() -> bool:
	if _inventory == null or _player == null or _player.camera == null:
		return false
	var iid: String = _inventory.equipped_item_id
	if iid == "" or iid in ["pistol", "rifle", "knife", "compass", "usgs_map", "logbook", "radio", "flashlight"]:
		if _ui != null:
			_ui._show_toast("Switch to a consumable, tool, battery, diesel, or flare to place it.")
		return false
	var space := _player.get_world_3d().direct_space_state
	if space == null:
		return false
	var cam := _player.camera
	var from_p := cam.global_position
	var to_p := from_p + (-cam.global_transform.basis.z * 4.4)
	var q := PhysicsRayQueryParameters3D.create(from_p, to_p)
	q.exclude = [_player.get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		if _ui != null:
			_ui._show_toast("Aim at a table, desk, shelf, or ground spot to place this item.")
		return false
	var dropped: Dictionary = _inventory.drop_item(iid)
	if dropped.is_empty():
		return false
	var place_pos: Vector3 = (hit["position"] as Vector3) + (hit.get("normal", Vector3.UP) as Vector3) * 0.015
	var di_id := String(dropped["item_id"])
	var di_qty := float(dropped["qty"])
	var rec_idx: int = -1
	if _delta_store != null and _origin != null:
		rec_idx = _delta_store.dropped_items.size()
		_delta_store.dropped_items.append({"item_id": di_id, "qty": di_qty, "world_pos": _origin.local_to_world(place_pos)})
	_spawn_dropped_item_node(di_id, di_qty, place_pos, rec_idx)
	if _impacts != null:
		_impacts.play_impact_sfx("wood_impact.wav", place_pos, -8.0, 0.12)
	if _ui != null:
		_ui._show_toast("Placed %s." % ItemRegistry.get_display_name(di_id))
	return true


func throw_equipped_or_stone() -> bool:
	if _player == null or _player.camera == null:
		return false
	var iid: String = _inventory.equipped_item_id if _inventory != null else ""
	if iid == "flare":
		return throw_road_flare()
	var can_throw_item: bool = iid in ["ration", "water", "canteen", "medkit", "battery", "diesel", "tools", "mechanic_tools"]
	var is_stone := not can_throw_item
	var thrown_id := "stone" if is_stone else iid
	var thrown_qty := 1.0
	if not is_stone:
		var dropped: Dictionary = _inventory.drop_item(iid)
		if dropped.is_empty():
			return false
		thrown_id = String(dropped["item_id"])
		thrown_qty = float(dropped["qty"])
	_player.pulse_held_item_use()
	var cam := _player.camera
	var aim_dir := (-cam.global_transform.basis.z + Vector3(0.0, 0.24, 0.0)).normalized()
	var spawn_p := cam.global_position + (-cam.global_transform.basis.z * 0.72)
	var proj := _build_item_visual(thrown_id)
	proj.name = "Thrown_" + thrown_id
	proj.position = spawn_p
	_dropped_items_root.add_child(proj)
	if _impacts != null:
		_impacts.play_impact_sfx("knife_slash.wav", spawn_p, -6.0, 0.15)
	_active_projectiles.append({
		"node": proj,
		"vel": aim_dir * (14.5 if is_stone else 11.2),
		"ang": Vector3(randf_range(-8, 8), randf_range(-6, 6), randf_range(-8, 8)),
		"kind": "stone" if is_stone else "item",
		"item_id": thrown_id,
		"qty": thrown_qty,
		"bounces": 0,
		"life": 4.2,
	})
	if _ui != null:
		_ui._show_toast("Threw creek stone." if is_stone else "Threw %s." % ItemRegistry.get_display_name(thrown_id))
	return true


func _build_item_visual(item_id: String) -> Node3D:
	if item_id == "stone":
		var smi := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 0.055; sm.height = 0.095; sm.radial_segments = 8; sm.rings = 5
		smi.mesh = sm
		var smat := StandardMaterial3D.new(); smat.albedo_color = Color(0.38, 0.37, 0.34); smat.roughness = 0.92
		smi.material_override = smat
		return smi
	var real_mesh := CharacterRig.build_held_item_mesh(item_id, false)
	if real_mesh != null:
		return real_mesh
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(0.24, 0.16, 0.24)
	mi.mesh = bm; mi.position = Vector3(0.0, 0.08, 0.0)
	var mat := StandardMaterial3D.new()
	match item_id:
		"medkit": mat.albedo_color = Color(0.80, 0.18, 0.18)
		"diesel": mat.albedo_color = Color(0.75, 0.16, 0.12)
		"battery": mat.albedo_color = Color(0.88, 0.72, 0.16)
		"flare": mat.albedo_color = Color(0.90, 0.22, 0.14)
		_: mat.albedo_color = Color(0.36, 0.42, 0.32)
	mat.roughness = 0.65
	mi.material_override = mat
	return mi


func _step_projectiles(delta: float) -> void:
	if _active_projectiles.is_empty():
		return
	var space := _player.get_world_3d().direct_space_state if (_player != null and _player.get_world_3d() != null) else null
	var keep: Array[Dictionary] = []
	for p in _active_projectiles:
		var node := p["node"] as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var life := float(p["life"]) - delta
		if life <= 0.0:
			_settle_projectile(p)
			continue
		p["life"] = life
		var vel: Vector3 = p["vel"]
		vel.y -= 14.5 * delta
		var cur_p := node.global_position
		var next_p := cur_p + vel * delta
		if space != null and next_p.distance_squared_to(cur_p) > 0.0001:
			var q := PhysicsRayQueryParameters3D.create(cur_p, next_p)
			if _player != null:
				q.exclude = [_player.get_rid()]
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var hp: Vector3 = hit["position"]
				var hn: Vector3 = hit.get("normal", Vector3.UP)
				var col_n := hit.get("collider", null) as Node
				if _impacts != null:
					var surf := _impacts.register_impact(hp, hn, vel.normalized(), col_n, "blunt", 22.0)
					# Throwing through glass continues flying cleanly inside!
					if surf == "glass":
						node.global_position = hp + vel.normalized() * 0.16
						vel *= 0.82
						p["vel"] = vel
						keep.append(p)
						continue
				node.global_position = hp + hn * 0.06
				vel = vel.bounce(hn) * 0.42
				p["bounces"] = int(p["bounces"]) + 1
				# Loud bounce attracts nearby contacts and startles wildlife
				if int(p["bounces"]) == 1 and _world_root != null:
					var wl := _world_root.get_node_or_null("WildlifeSystem") as WildlifeSystem
					var th := _world_root.get_node_or_null("ThreatsSystem") as ThreatsSystem
					if wl != null: wl.alert_gunshot(hp, 26.0)
					if th != null: th.alert_gunshot(hp, 30.0)
				if vel.length() < 1.35 or int(p["bounces"]) >= 3:
					_settle_projectile(p)
					continue
				p["vel"] = vel
				keep.append(p)
				continue
		# Ground safety clamp against streaming gaps
		if _sampler != null and _origin != null:
			var wp := _origin.local_to_world(next_p)
			var gy := _origin.world_to_local(Vector3(wp.x, _sampler.get_height(wp.x, wp.z) + 0.05, wp.z)).y
			if next_p.y < gy:
				next_p.y = gy
				vel.y = absf(vel.y) * 0.35
				vel.x *= 0.55; vel.z *= 0.55
				p["bounces"] = int(p["bounces"]) + 1
				if vel.length() < 1.15 or int(p["bounces"]) >= 3:
					node.global_position = next_p
					_settle_projectile(p)
					continue
		node.global_position = next_p
		node.rotation += (p["ang"] as Vector3) * delta
		p["vel"] = vel
		keep.append(p)
	_active_projectiles = keep


func _settle_projectile(p: Dictionary) -> void:
	var node := p["node"] as Node3D
	if node == null or not is_instance_valid(node):
		return
	var kind := String(p["kind"])
	if kind == "flare":
		node.rotation = Vector3(PI * 0.5, randf_range(0.0, TAU), 0.0)
		return
	if kind == "stone":
		node.queue_free()
		return
	var pos := node.global_position
	var iid := String(p["item_id"])
	var qty := float(p["qty"])
	node.queue_free()
	var rec_idx: int = -1
	if _delta_store != null and _origin != null:
		rec_idx = _delta_store.dropped_items.size()
		_delta_store.dropped_items.append({"item_id": iid, "qty": qty, "world_pos": _origin.local_to_world(pos)})
	_spawn_dropped_item_node(iid, qty, pos, rec_idx)


func _spawn_dropped_item_node(item_id: String, qty: float, local_pos: Vector3, _record_idx: int = -1) -> void:
	if _dropped_items_root == null:
		return
	var holder := StaticBody3D.new()
	holder.name = "DroppedItem_" + item_id
	holder.position = local_pos
	holder.set_meta("interact_type", "dropped_item")
	holder.set_meta("loot_kind", item_id)
	holder.set_meta("loot_qty", qty)
	holder.set_meta("drop_record_pos", _origin.local_to_world(local_pos) if _origin != null else local_pos)
	holder.set_meta("interact_label", "Recover " + ItemRegistry.get_display_name(item_id))

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = Vector3(0.32, 0.24, 0.32)
	col.shape = bs; col.position = Vector3(0.0, 0.12, 0.0)
	holder.add_child(col)

	var vis := _build_item_visual(item_id)
	if vis.name.begins_with("HeldProp_"):
		vis.position = Vector3(0.0, 0.10, 0.0)
	holder.add_child(vis)
	_dropped_items_root.add_child(holder)


func throw_road_flare() -> bool:
	if _inventory == null or not _inventory.consume_road_flare():
		return false
	_player.pulse_held_item_use()
	var flare := Node3D.new()
	flare.name = "LitRoadFlare"
	var cam := _player.camera
	var aim_dir: Vector3 = (-cam.global_transform.basis.z + Vector3(0.0, 0.22, 0.0)).normalized() if cam != null else (-Basis(Vector3.UP, _player.rotation.y).z + Vector3(0.0, 0.22, 0.0)).normalized()
	var spawn_local: Vector3 = (cam.global_position + (-cam.global_transform.basis.z * 0.72)) if cam != null else (_player.global_position + Vector3(0.0, 1.35, 0.0) + aim_dir * 0.8)
	flare.position = spawn_local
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
	_active_projectiles.append({
		"node": flare,
		"vel": aim_dir * 12.2,
		"ang": Vector3(randf_range(-9, 9), randf_range(-5, 5), randf_range(-9, 9)),
		"kind": "flare",
		"item_id": "flare",
		"qty": 1.0,
		"bounces": 0,
		"life": 4.0,
	})
	if _audio != null:
		_audio.play_world_sfx_3d("pickup", spawn_local, 1.5, false)
	_ui._show_toast("Struck & threw magnesium road flare! (%d left)" % _inventory.road_flares)
	return true


func carve_tree_blaze() -> bool:
	if _inventory == null or not _inventory.has_utility_knife or _player == null or _origin == null:
		return false
	var space := _player.get_world_3d().direct_space_state if _player.get_world_3d() != null else null
	if space == null:
		return false
	var aim_fwd: Vector3 = -Basis(Vector3.UP, _player._yaw).z
	var from_p: Vector3 = _player.global_position + Vector3(0.0, 1.25, 0.0)
	var to_p: Vector3 = from_p + aim_fwd * 2.8
	var q := PhysicsRayQueryParameters3D.create(from_p, to_p)
	q.exclude = [_player.get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		if _ui != null:
			_ui._show_toast("Stand closer to a tree trunk or surface to carve a blaze.")
		return false
	var hit_n: Vector3 = hit.get("normal", Vector3.UP)
	if absf(hit_n.y) > 0.72:
		if _ui != null:
			_ui._show_toast("Aim at a vertical tree trunk or post to carve a trail blaze.")
		return false
	var wp: Vector3 = _origin.local_to_world((hit["position"] as Vector3) + hit_n * 0.03)
	var blaze := _delta_store.add_carved_blaze(wp, hit_n)
	_spawn_blaze_node(blaze)
	if _audio != null:
		_audio.play_gear_sfx("pickup", -2.0, 1.18)
	_ui._show_toast("Carved utility-knife trail blaze.")
	return true


func toggle_drop_bag(kind: String) -> bool:
	if kind == "rucksack":
		if _inventory.has_rucksack:
			if _inventory.drop_bag("rucksack"):
				var drop_p: Vector3 = _ground_offset_pos(-Basis(Vector3.UP, _player._yaw).x * 0.85)
				_delta_store.set_dropped_bag("rucksack", _origin.local_to_world(drop_p), _player._yaw)
				_spawn_dropped_bag_node("rucksack", drop_p, _player._yaw)
				return true
		elif _dropped_bag_nodes.has("rucksack") and is_instance_valid(_dropped_bag_nodes["rucksack"]):
			var bn: Node3D = _dropped_bag_nodes["rucksack"]
			if _player.global_position.distance_to(bn.global_position) <= 3.2 and _inventory.pickup_bag("rucksack"):
				_delta_store.clear_dropped_bag("rucksack")
				bn.queue_free()
				_dropped_bag_nodes.erase("rucksack")
				return true
			elif _ui != null:
				_ui._show_toast("Too far from your Rucksack to pick it up.")
	elif kind == "duffel":
		if _inventory.has_duffel:
			if _inventory.drop_bag("duffel"):
				var drop_p: Vector3 = _ground_offset_pos(Basis(Vector3.UP, _player._yaw).x * 0.85)
				_delta_store.set_dropped_bag("duffel", _origin.local_to_world(drop_p), _player._yaw)
				_spawn_dropped_bag_node("duffel", drop_p, _player._yaw)
				return true
		elif _dropped_bag_nodes.has("duffel") and is_instance_valid(_dropped_bag_nodes["duffel"]):
			var bn_d: Node3D = _dropped_bag_nodes["duffel"]
			if _player.global_position.distance_to(bn_d.global_position) <= 3.2 and _inventory.pickup_bag("duffel"):
				_delta_store.clear_dropped_bag("duffel")
				bn_d.queue_free()
				_dropped_bag_nodes.erase("duffel")
				return true
			elif _ui != null:
				_ui._show_toast("Too far from your Duffel Bag to pick it up.")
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
	var nrm: Vector3 = blaze.get("normal", Vector3.FORWARD)
	var key := "%.2f_%.2f_%.2f" % [wp.x, wp.y, wp.z]
	if _spawned_blaze_keys.has(key) and is_instance_valid(_spawned_blaze_keys[key]):
		return
	var n := MeshInstance3D.new()
	var qm := QuadMesh.new(); qm.size = Vector2(0.18, 0.28)
	n.mesh = qm
	n.material_override = ForestMaterials.load_pbr_material("brown_planks_03", Vector2(0.5, 0.5), Color(0.95, 0.84, 0.56), 0.82, 0.0)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var up_r := Vector3.RIGHT if absf(nrm.dot(Vector3.UP)) > 0.94 else Vector3.UP
	var x_a := up_r.cross(nrm).normalized()
	var y_a := nrm.cross(x_a).normalized()
	n.transform = Transform3D(Basis(x_a, y_a, nrm), _origin.world_to_local(wp))
	n.set_meta("world_pos", wp)
	_active_blazes_root.add_child(n)
	_spawned_blaze_keys[key] = n


func _restore_dropped_bags() -> void:
	for k in _delta_store.dropped_bags.keys():
		var bg: Dictionary = _delta_store.dropped_bags[k]
		_spawn_dropped_bag_node(String(k), _origin.world_to_local(bg["world_pos"]), float(bg["yaw"]))


func _restore_dropped_items() -> void:
	if _dropped_items_root == null or _delta_store == null or _origin == null:
		return
	for ch in _dropped_items_root.get_children():
		ch.queue_free()
	for di in _delta_store.dropped_items:
		if di is Dictionary and (di as Dictionary).has("world_pos"):
			_spawn_dropped_item_node(String(di["item_id"]), float(di.get("qty", 1.0)), _origin.world_to_local(di["world_pos"]))


func _remove_dropped_item_record(node: Node) -> void:
	if _delta_store == null:
		return
	var rkind: String = String(node.get_meta("loot_kind", ""))
	var rpos: Vector3 = node.get_meta("drop_record_pos", Vector3.ZERO)
	for i in range(_delta_store.dropped_items.size()):
		var di: Dictionary = _delta_store.dropped_items[i]
		if String(di.get("item_id", "")) == rkind and (di.get("world_pos", Vector3.INF) as Vector3).distance_to(rpos) < 0.75:
			_delta_store.dropped_items.remove_at(i)
			return


func _hide_pickup_visual(hitbox_node: Node) -> void:
	if hitbox_node == null or not is_instance_valid(hitbox_node):
		return
	if hitbox_node is Node3D:
		(hitbox_node as Node3D).visible = false
	if hitbox_node.has_node("CollisionShape3D"):
		(hitbox_node.get_node("CollisionShape3D") as CollisionShape3D).disabled = true
	var parent_n: Node = hitbox_node.get_parent()
	if parent_n == null:
		return
	var linked_name: String = String(hitbox_node.get_meta("linked_visual", ""))
	if linked_name != "":
		var vn: Node = parent_n.get_node_or_null(linked_name)
		if vn is Node3D:
			(vn as Node3D).visible = false
		return
	# Fallback: hide matching non-interactable sibling prop within 0.65m XZ
	if hitbox_node is Node3D:
		var hp := (hitbox_node as Node3D).position
		for sib in parent_n.get_children():
			if sib == hitbox_node or sib.has_meta("interact_type") or not (sib is Node3D):
				continue
			var sn := String(sib.name).to_lower()
			if sn.contains("floor") or sn.contains("wall") or sn.contains("roof") or sn.contains("desk") or sn.contains("table") or sn.contains("slab") or sn.contains("col"):
				continue
			var sp := (sib as Node3D).position
			if Vector2(sp.x - hp.x, sp.z - hp.z).length() < 0.45 and absf(sp.y - hp.y) < 0.55:
				(sib as Node3D).visible = false
				break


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
	for ch in _dropped_items_root.get_children():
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
		for child in _collect_all_nodes(lnode):
			if child.has_meta("pickup_id") and _delta_store.is_pickup_collected(String(child.get_meta("pickup_id"))):
				_hide_pickup_visual(child)


func _apply_site_power_visuals(sid: int) -> void:
	if _streamer == null:
		return
	for lm in _streamer.get_active_landmarks():
		if int(lm["id"]) == sid and is_instance_valid(lm["node"]):
			for ch in _collect_all_nodes(lm["node"]):
				if ch is Light3D and ch.has_meta("sanctuary_light"):
					(ch as Light3D).visible = true
					(ch as Light3D).light_energy = float(ch.get_meta("powered_energy", 5.5))
			if _audio != null:
				_audio.sync_generator_hum(sid, lm["node"] as Node3D)


func _apply_tower_visuals(sid: int) -> void:
	if _streamer == null:
		return
	for lm in _streamer.get_active_landmarks():
		if int(lm["id"]) == sid:
			for b in lm["beacons"]:
				b["base"] = 18.0
				var l: OmniLight3D = b["light"]
				if is_instance_valid(l):
					l.light_color = Color(0.25, 1.0, 0.55)
				var bm = b.get("mat", null)
				if bm is StandardMaterial3D:
					(bm as StandardMaterial3D).albedo_color = Color(0.25, 1.0, 0.55)
					(bm as StandardMaterial3D).emission = Color(0.25, 1.0, 0.55)


func _collect_all_nodes(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		out.append(c)
		for ch in c.get_children():
			stack.append(ch)
	return out

func rest_at_outdoor_camp(hours: float) -> bool:
	if _inventory == null:
		return false
	var cold_rate: float = _clock.ambient_cold_rate if _clock != null else 1.6
	var is_precip: bool = false
	if _clock != null:
		is_precip = _clock.weather in [
			WorldClockWeather.WeatherState.DRIZZLE,
			WorldClockWeather.WeatherState.HEAVY_RAIN,
			WorldClockWeather.WeatherState.SLEET,
			WorldClockWeather.WeatherState.WINTER_BLIZZARD,
		]
	if _inventory.rest_outdoor_camp(hours, cold_rate, is_precip):
		if _clock != null:
			_clock.skip_hours(hours, _moon, _rim, _env, _rain_fx, _snow_fx)
		if _strain_system != null:
			_strain_system.apply_recovery(14.0)
		if _delta_store != null and _clock != null:
			_delta_store.add_log_entry(_clock.get_date_string(), _clock.get_time_string(), _clock.get_weather_string(), "FIELD BIVVY REST", "Shivered through %.0fh inside the bivvy shell. Rain ticked unevenly on nylon before going quiet before dawn." % hours)
		return true
	return false
