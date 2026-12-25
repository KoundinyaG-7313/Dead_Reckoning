class_name WorldSetpieceDirector
extends Node

# Tactile progression moments and proximity set pieces across Highway 9:
# - Relay power-up floodlight surge, breaker punch, tower ping, threat alert & broadcast pulse
# - Quarantine Gate 01 first-approach slam/warning horn
# - Fallen patrol & road flare corridor discovery stingers
# - Station HF-01 sub-level hatch knocks intensifying once all 3 relays are online

var _world: CascadeWorldBuilder
var _player: ThirdPersonPlayer
var _delta_store: ChunkDeltaStore
var _origin: FloatingOrigin
var _blueprint: WorldBlueprint
var _audio: WorldAudioController
var _radio_music: RadioMusicSystem
var _threats: ThreatsSystem
var _wildlife: WildlifeSystem
var _ui: DiegeticUIOverlays

var _active_surges: Array[Dictionary] = []
var _triggered_gates: Dictionary = {}
var _triggered_discoveries: Dictionary = {}
var _hf_knock_cd: float = 5.5
var _eval_cd: float = 0.4


func setup(
	p_world: CascadeWorldBuilder,
	p_player: ThirdPersonPlayer,
	p_delta_store: ChunkDeltaStore,
	p_origin: FloatingOrigin,
	p_blueprint: WorldBlueprint,
	p_audio: WorldAudioController,
	p_radio_music: RadioMusicSystem,
	p_threats: ThreatsSystem,
	p_wildlife: WildlifeSystem,
	p_ui: DiegeticUIOverlays
) -> void:
	_world = p_world
	_player = p_player
	_delta_store = p_delta_store
	_origin = p_origin
	_blueprint = p_blueprint
	_audio = p_audio
	_radio_music = p_radio_music
	_threats = p_threats
	_wildlife = p_wildlife
	_ui = p_ui


func trigger_relay_surge(site_id: int, local_pos: Vector3, site_name: String) -> void:
	# Tactile camera jolt + breaker thunder + 3D tower steel ping
	if _player != null:
		_player.add_camera_impulse(0.65)
	if _audio != null:
		_audio.play_world_sfx_3d("breaker_throw", local_pos, 4.0)
		_audio.play_world_sfx_3d("metal_tap", local_pos + Vector3(0.0, 14.0, 0.0), 1.5)
	if _threats != null:
		_threats.alert_gunshot(local_pos, 145.0)
	if _wildlife != null:
		_wildlife.alert_gunshot(local_pos, 165.0)

	var lights: Array[Dictionary] = []
	if _world != null and _world.chunk_streamer != null:
		for lm in _world.chunk_streamer.get_active_landmarks():
			if int(lm.get("id", -1)) == site_id and is_instance_valid(lm.get("node")):
				var stack: Array[Node] = [lm["node"] as Node]
				while not stack.is_empty():
					var cur: Node = stack.pop_back() as Node
					if cur is Light3D and (bool(cur.get_meta("sanctuary_light", false)) or cur is OmniLight3D):
						var l3 := cur as Light3D
						if bool(l3.get_meta("sanctuary_light", false)) or l3.light_energy >= 2.0:
							lights.append({"light": l3, "target": float(l3.get_meta("powered_energy", l3.light_energy))})
							if bool(l3.get_meta("sanctuary_light", false)):
								l3.visible = true
								l3.light_energy = 0.25
					for ch in cur.get_children():
						stack.append(ch)
	_active_surges.append({
		"site_id": site_id,
		"elapsed": 0.0,
		"lights": lights,
	})

	var tier := _delta_store.relay_escalation_tier if _delta_store != null else 1
	if _radio_music != null:
		if tier == 1:
			_radio_music.register_external_broadcast(148.42, "RELAY NET · 148.42 MHz", "Relay %s online (1/3). Carrier rising over Highway 9 — stay alert." % site_name, 5.8, true, "", "tape_tier0_coldstorage")
		elif tier == 2:
			_radio_music.register_external_broadcast(148.42, "RELAY NET · 148.42 MHz", "Relay %s online (2/3). Off-grid split carrier LOCKED on 148.42 MHz." % site_name, 6.2, true, "", "tape_tier1_ducts")
		elif tier >= 3:
			_radio_music.register_external_broadcast(148.42, "STATION HF-01 · 148.42 MHz", "3/3 relays live — 480V purge grid ARMED. Proceed north to Station HF-01.", 10.1, true, "tier3_purge_armed", "tape_tier3_hatch")


func _process(delta: float) -> void:
	_step_surges(delta)
	if _player == null or _origin == null or _blueprint == null:
		return
	_eval_cd -= delta
	if _eval_cd > 0.0:
		return
	_eval_cd = 0.4
	var wp := _origin.local_to_world(_player.global_position)
	_check_proximity_setpieces(wp)


func _step_surges(delta: float) -> void:
	if _active_surges.is_empty():
		return
	var keep: Array[Dictionary] = []
	for s in _active_surges:
		var t := float(s["elapsed"]) + delta
		s["elapsed"] = t
		var lights: Array = s["lights"]
		for li in range(lights.size()):
			var rec: Dictionary = lights[li]
			var l3 := rec.get("light") as Light3D
			if l3 == null or not is_instance_valid(l3):
				continue
			var tgt := float(rec["target"])
			var delay := float(li) * 0.22
			var lt := t - delay
			if lt < 0.0:
				continue
			elif lt < 0.14:
				l3.light_energy = tgt * 1.45
			elif lt < 0.26:
				l3.light_energy = tgt * 0.22
			elif lt < 0.40:
				l3.light_energy = tgt * 1.18
			else:
				l3.light_energy = tgt
		if t < 2.2:
			keep.append(s)
	_active_surges = keep


func _check_proximity_setpieces(wp: Vector3) -> void:
	var tier := _delta_store.relay_escalation_tier if _delta_store != null else 0
	for st in _blueprint.structures:
		var sid := int(st.get("id", -1))
		var kind := int(st.get("kind", -1))
		var sp: Vector3 = st["pos"]
		var d := Vector2(wp.x - sp.x, wp.z - sp.z).length()

		if kind == WorldBlueprint.StructureKind.QUARANTINE_GATE and d < 62.0 and not _triggered_gates.has(sid):
			_triggered_gates[sid] = true
			var lp := _origin.world_to_local(sp)
			if _audio != null:
				_audio.play_world_sfx_3d("breaker_throw", lp + Vector3(0.0, 2.2, 0.0), 2.5)
				_audio.play_world_sfx_3d("metal_tap", lp + Vector3(0.0, 3.0, 0.0), 1.5)
			if _player != null:
				_player.add_camera_impulse(0.28)
			if _ui != null:
				_ui._show_toast("Gate 01 ahead — perimeter barrier shoved outward from inside.")

		elif kind == WorldBlueprint.StructureKind.ISOLATED_DISCOVERY and d < 12.5 and not _triggered_discoveries.has(sid):
			var sub := String(st.get("subtype", ""))
			if sub == "fallen_patrol" or sub == "road_flare_remnant":
				_triggered_discoveries[sid] = true
				var lp := _origin.world_to_local(sp)
				if _audio != null:
					_audio.play_world_sfx_3d("metal_tap", lp + Vector3(4.5, 0.8, -5.5), -6.5)

		elif kind == WorldBlueprint.StructureKind.FINALE_CACHE and d < 92.0:
			_hf_knock_cd -= 0.4
			if _hf_knock_cd <= 0.0:
				_hf_knock_cd = randf_range(3.8, 7.2) if tier >= 3 else randf_range(8.5, 14.0)
				var hatch_lp := _origin.world_to_local(sp) + Vector3(0.0, -0.4, 0.0)
				if _audio != null:
					_audio.play_world_sfx_3d("metal_tap", hatch_lp, 1.5 if tier >= 3 else -5.0)
				if _player != null and d < 32.0:
					_player.add_camera_impulse(0.18 if tier >= 3 else 0.08)
