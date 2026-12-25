class_name RadioMusicSystem
extends Node

## Radio Gameplay, Dynamic Broadcasts & Music Score Controller.
## Loads project VHF voice transmissions, degraded anomaly tapes, and CC0 radio static/clicks/hums
## and dynamically loads any player-provided original score tracks dropped into
## res://assets/audio/music/ (prefixed: calm_, shelter_, tension_, blight_, finale_, ending_).

signal broadcast_started(freq_mhz: float, speaker: String, text: String, is_anomaly: bool)
signal broadcast_ended()
signal reception_updated(signal_strength: float, is_locked: bool, status_text: String)

const SQUELCH_DIR: String = "res://assets/audio/sfx/radio_squelch/"
const HUM_DIR: String = "res://assets/audio/sfx/van_warning/"
const CLICK_SFX_PATH: String = "res://assets/audio/sfx/compass_click.ogg"
const MUSIC_DIRS: Array[String] = ["res://assets/audio/music/", "user://music/"]

const VOICE_DIR: String = "res://assets/audio/radio/voices/"
const TAPES_DIR: String = "res://assets/audio/radio/tapes/"

const BROADCAST_ESSENTIAL: Array[Dictionary] = [
	{"dur": 9.0, "clip_id": "wx_alert_01", "speaker": "AUTOMATED WX · 148.40 MHz", "line": "Cascade Corridor alert: heavy rain front moving over Highway 9. Seek indoor stove heat below +2°C."},
	{"dur": 9.9, "clip_id": "quarantine_advisory_01", "speaker": "QUARANTINE NET · 148.20 MHz", "line": "Alder-Vane Advisory: Corridor 04 sealed since Oct 12. Boil all runoff. Avoid pale timber gullies after dark."},
	{"dur": 7.6, "clip_id": "hf01_beacon_01", "speaker": "SITE 04 BEACON · 148.45 MHz", "line": "Sub-Level HF-01 standby. Unauthorized helicopter approaches will NOT be cleared to land."},
]

const BROADCAST_ANOMALY_BY_TIER: Dictionary = {
	0: [
		{"dur": 4.4, "clip_id": "tier0_hale_medic", "tape_id": "tape_tier0_coldstorage", "speaker": "BLACKWOOD · 148.42 MHz", "line": "\"Please send a medic. It's cold.\" [T. Hale — pronounced dead Oct 12]"},
		{"dur": 5.8, "tape_id": "tape_tier0_coldstorage", "speaker": "BLACKWOOD · 148.42 MHz", "line": "[wet static hiss] \"...cold storage door four... unlatched...\""},
	],
	1: [
		{"dur": 6.4, "clip_id": "tier1_sato_warning", "speaker": "DR. SATO · 148.42 MHz", "line": "\"Do NOT open HF-01 from outside. Route all three relays and burn the east breaker—\" [signal cut]"},
		{"dur": 6.2, "tape_id": "tape_tier1_ducts", "speaker": "BLACKWOOD · 148.42 MHz", "line": "[loud rhythmic breathing through air ducts, repeating every six seconds]"},
	],
	2: [
		{"dur": 7.0, "clip_id": "tier2_brandt_confession", "speaker": "CAPT. BRANDT · 148.42 MHz", "line": "\"Aim high on the pale ones. Antibiotics fail. Kessler left us down here to rot—\" [metallic slam]"},
		{"dur": 6.7, "clip_id": "tier2_subject01_vance", "speaker": "SUBJECT 01 · 148.42 MHz", "line": "\"...Vance? Corporal Vance? Gate is open. Come down to Level Four...\" [calm flat monotone]"},
	],
	3: [
		{"dur": 10.1, "clip_id": "tier3_purge_armed", "tape_id": "tape_tier3_hatch", "speaker": "BLACKWOOD · 148.42 MHz", "line": "\"480V purge grid ARMED. Access Shaft HF-01 live. Choose: TELEMETRY UPLINK or THERMAL PURGE.\""},
		{"dur": 6.8, "tape_id": "tape_tier3_hatch", "speaker": "SUBJECT 01 · 148.42 MHz", "line": "[low subterranean roar rising behind hatch steel — distant voices repeating HAMMER-1's names]"},
	],
}

var current_signal_strength: float = 0.0
var current_status_text: String = "STANDBY"
var current_is_locked: bool = false
var current_masking_factor: float = 0.0 # 0..1 tactical masking of nearby environmental/threat audio
var current_music_mood: String = "none"
var broadcast_active: bool = false
var loaded_music_count: int = 0
var active_world_radios: Dictionary = {} # radio_id -> {"node": Node3D, "player": AudioStreamPlayer3D, "on": bool}

var _player: ThirdPersonPlayer
var _inventory: SurvivalInventory
var _delta_store: ChunkDeltaStore
var _clock: WorldClockWeather
var _sampler: TerrainSampler
var _origin: FloatingOrigin
var _world_audio: WorldAudioController
var _strain_ref: Node = null

var _radio_static_player: AudioStreamPlayer
var _radio_hum_player: AudioStreamPlayer
var _radio_click_player: AudioStreamPlayer
var _radio_voice_player: AudioStreamPlayer
var _voice_base_db: float = -1.0
var current_broadcast_dur: float = 7.5
var _voice_cache: Dictionary = {}
var _squelch_clips: Array[AudioStream] = []
var _hum_clips: Array[AudioStream] = []
var _click_clip: AudioStream = null
var _click_followup_t: float = 0.0

var _music_deck_a: AudioStreamPlayer
var _music_deck_b: AudioStreamPlayer
var _music_active_is_a: bool = true
var _music_pools: Dictionary = {
	"calm": [], "shelter": [], "tension": [], "blight": [], "finale": [], "ending": [],
}
var _music_fade_t: float = 1.0
var _music_eval_timer: float = 0.5

var _broadcast_timer: float = 18.0
var _broadcast_dur_left: float = 0.0
var _broadcast_idx: int = 0
var _last_tier: int = 0
var _override_music_mood: String = ""
var _override_broadcast_active: bool = false

var _amb_bus_idx: int = -1
var _threats_bus_idx: int = -1
var _radio_bus_idx: int = -1
var _base_amb_db: float = 0.0
var _base_threats_db: float = 0.0
var _mask_smooth: float = 0.0


func setup(
	p_player: ThirdPersonPlayer,
	p_inventory: SurvivalInventory,
	p_delta_store: ChunkDeltaStore,
	p_clock: WorldClockWeather,
	p_sampler: TerrainSampler,
	p_origin: FloatingOrigin,
	p_world_audio: WorldAudioController
) -> void:
	_player = p_player
	_inventory = p_inventory
	_delta_store = p_delta_store
	_clock = p_clock
	_sampler = p_sampler
	_origin = p_origin
	_world_audio = p_world_audio

	_amb_bus_idx = AudioServer.get_bus_index("Ambience")
	_threats_bus_idx = AudioServer.get_bus_index("Threats")
	_radio_bus_idx = AudioServer.get_bus_index("Radio")
	if _delta_store != null:
		_last_tier = _delta_store.relay_escalation_tier

	_load_radio_sfx()
	_build_players()
	_scan_user_music_score()
	if not DisplayServer.get_name().contains("headless"):
		print("[RadioMusic] Ready — %d squelch, %d hum, %d original score tracks found." % [
			_squelch_clips.size(), _hum_clips.size(), loaded_music_count
		])


func set_strain_system(s: Node) -> void:
	_strain_ref = s


func set_music_override(mood: String) -> void:
	_override_music_mood = mood
	_eval_music_mood(true)


func register_external_broadcast(freq_mhz: float, speaker: String, text: String, dur: float, is_anomaly: bool = true, clip_id: String = "", tape_id: String = "") -> void:
	_override_broadcast_active = true
	broadcast_active = true
	_broadcast_dur_left = dur
	current_broadcast_dur = maxf(2.0, dur)
	_play_click_pattern(1 if is_anomaly else 2)
	if clip_id != "" or tape_id != "":
		play_radio_clip(clip_id, tape_id, -1.0)
	broadcast_started.emit(freq_mhz, speaker, text, is_anomaly)


func clear_external_broadcast() -> void:
	if _override_broadcast_active:
		_override_broadcast_active = false
		broadcast_active = false
		_broadcast_dur_left = 0.0
		stop_radio_clip()
		broadcast_ended.emit()


func _load_radio_stream(clip_id: String, fallback_tape_id: String) -> AudioStream:
	var key := "%s|%s" % [clip_id, fallback_tape_id]
	if _voice_cache.has(key):
		return _voice_cache[key] as AudioStream
	var found: AudioStream = null
	if clip_id != "":
		for ext in [".ogg", ".wav", ".mp3"]:
			var vp: String = VOICE_DIR + clip_id + String(ext)
			if ResourceLoader.exists(vp):
				found = ResourceLoader.load(vp) as AudioStream
				break
	if found == null and fallback_tape_id != "":
		for ext in [".wav", ".ogg", ".mp3"]:
			var tp: String = TAPES_DIR + fallback_tape_id + String(ext)
			if ResourceLoader.exists(tp):
				found = ResourceLoader.load(tp) as AudioStream
				break
	_voice_cache[key] = found
	return found


func play_radio_clip(clip_id: String, fallback_tape_id: String = "", vol_db: float = -1.5) -> bool:
	if _radio_voice_player == null:
		_radio_voice_player = AudioStreamPlayer.new()
		_radio_voice_player.name = "RadioVoiceTapePlayer"
		_radio_voice_player.bus = AudioBankLoader.safe_bus("Radio")
		add_child(_radio_voice_player)
	var st := _load_radio_stream(clip_id, fallback_tape_id)
	if st == null:
		return false
	_voice_base_db = vol_db
	var gain_lin: float = _inventory.radio_volume if (_inventory != null and not _inventory.radio_muted) else 1.0
	if _override_broadcast_active and _inventory != null and not _inventory.radio_muted:
		gain_lin = maxf(0.45, gain_lin)
	_radio_voice_player.stream = st
	_radio_voice_player.volume_db = _voice_base_db + linear_to_db(maxf(0.0005, gain_lin))
	_radio_voice_player.play()
	return true


func stop_radio_clip() -> void:
	if _radio_voice_player != null and _radio_voice_player.playing:
		_radio_voice_player.stop()


func _load_radio_sfx() -> void:
	for p in [SQUELCH_DIR]:
		var da := DirAccess.open(p)
		if da != null:
			da.list_dir_begin()
			var fn := da.get_next()
			while fn != "":
				if not da.current_is_dir() and (fn.ends_with(".wav") or fn.ends_with(".ogg")) and not fn.ends_with(".import"):
					var st := ResourceLoader.load(p + fn) as AudioStream
					if st != null:
						_squelch_clips.append(st)
				fn = da.get_next()
			da.list_dir_end()
	var da2 := DirAccess.open(HUM_DIR)
	if da2 != null:
		da2.list_dir_begin()
		var fn2 := da2.get_next()
		while fn2 != "":
			if not da2.current_is_dir() and (fn2.ends_with(".wav") or fn2.ends_with(".ogg")) and not fn2.ends_with(".import"):
				var st2 := ResourceLoader.load(HUM_DIR + fn2) as AudioStream
				if st2 != null:
					_hum_clips.append(st2)
			fn2 = da2.get_next()
		da2.list_dir_end()
	_click_clip = ResourceLoader.load(CLICK_SFX_PATH) as AudioStream


func _build_players() -> void:
	_radio_static_player = AudioStreamPlayer.new()
	_radio_static_player.name = "RadioStaticBed"
	_radio_static_player.bus = &"Radio" if AudioServer.get_bus_index("Radio") >= 0 else &"Master"
	_radio_static_player.volume_db = -60.0
	if not _squelch_clips.is_empty():
		_radio_static_player.stream = _squelch_clips[0]
	_radio_static_player.finished.connect(func():
		if is_instance_valid(_radio_static_player) and _inventory != null and _inventory.radio_enabled:
			_radio_static_player.play()
	)
	add_child(_radio_static_player)

	_radio_hum_player = AudioStreamPlayer.new()
	_radio_hum_player.name = "RadioCarrierHum"
	_radio_hum_player.bus = &"Radio" if AudioServer.get_bus_index("Radio") >= 0 else &"Master"
	_radio_hum_player.volume_db = -60.0
	_radio_hum_player.pitch_scale = 0.56
	if not _hum_clips.is_empty():
		_radio_hum_player.stream = _hum_clips[0]
	_radio_hum_player.finished.connect(func():
		if is_instance_valid(_radio_hum_player) and _inventory != null and _inventory.radio_enabled:
			_radio_hum_player.play()
	)
	add_child(_radio_hum_player)

	_radio_click_player = AudioStreamPlayer.new()
	_radio_click_player.name = "RadioClickFX"
	_radio_click_player.bus = &"Radio" if AudioServer.get_bus_index("Radio") >= 0 else &"Master"
	_radio_click_player.volume_db = -4.0
	add_child(_radio_click_player)

	_music_deck_a = AudioStreamPlayer.new()
	_music_deck_a.name = "MusicDeckA"
	_music_deck_a.bus = &"Music" if AudioServer.get_bus_index("Music") >= 0 else &"Master"
	_music_deck_a.volume_db = -60.0
	add_child(_music_deck_a)

	_music_deck_b = AudioStreamPlayer.new()
	_music_deck_b.name = "MusicDeckB"
	_music_deck_b.bus = &"Music" if AudioServer.get_bus_index("Music") >= 0 else &"Master"
	_music_deck_b.volume_db = -60.0
	add_child(_music_deck_b)


func _scan_user_music_score() -> void:
	loaded_music_count = 0
	for k in _music_pools.keys():
		(_music_pools[k] as Array).clear()
	for base_dir in MUSIC_DIRS:
		if not DirAccess.dir_exists_absolute(base_dir):
			continue
		var da := DirAccess.open(base_dir)
		if da == null:
			continue
		da.list_dir_begin()
		var fn := da.get_next()
		while fn != "":
			if not da.current_is_dir() and not fn.ends_with(".import"):
				var lo := fn.to_lower()
				if lo.ends_with(".ogg") or lo.ends_with(".wav") or lo.ends_with(".mp3"):
					var st := ResourceLoader.load(base_dir + fn) as AudioStream
					if st != null:
						var cat := "calm"
						if lo.begins_with("ending_"):
							cat = "ending"
						elif lo.begins_with("finale_"):
							cat = "finale"
						elif lo.begins_with("blight_"):
							cat = "blight"
						elif lo.begins_with("tension_"):
							cat = "tension"
						elif lo.begins_with("shelter_"):
							cat = "shelter"
						(_music_pools[cat] as Array).append(st)
						loaded_music_count += 1
			fn = da.get_next()
		da.list_dir_end()


func pickup_world_radio_box(radio_id: String, node_3d: Node3D) -> bool:
	if _inventory == null or _delta_store == null:
		return false
	if _inventory.has_portable_radio_box:
		return false
	_inventory.has_portable_radio_box = true
	var st: Dictionary = _delta_store.world_radio_states.get(radio_id, {"on": false, "freq": 148.42, "picked": false})
	st["picked"] = true
	st["on"] = false
	_delta_store.world_radio_states[radio_id] = st
	_sync_world_radio_audio(radio_id, node_3d, false)
	if node_3d != null and is_instance_valid(node_3d):
		node_3d.visible = false
	_inventory.vitals_changed.emit()
	_play_click_pattern(2)
	return true


func deploy_portable_radio_box(local_pos: Vector3) -> Node3D:
	if _origin == null or _player == null:
		return null
	var ps := ResourceLoader.load("res://assets/models/props/cassette_player/cassette_player.gltf") as PackedScene
	if ps == null:
		return null
	var holder := Node3D.new()
	var rid := "deployed_rad_%d" % Time.get_ticks_msec()
	holder.name = "DeployedRadioBox_" + rid
	holder.position = local_pos
	get_parent().add_child(holder)
	var mesh_inst := ps.instantiate() as Node3D
	mesh_inst.scale = Vector3.ONE * 1.35
	holder.add_child(mesh_inst)
	var sb := StaticBody3D.new()
	sb.set_meta("interact_type", "radio_box")
	sb.set_meta("prompt", "Toggle Deployed Radio Box")
	sb.set_meta("radio_id", rid)
	sb.set_meta("radio_label", "Deployed Field Radio Box")
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new(); bx.size = Vector3(0.55, 0.38, 0.45)
	cs.shape = bx; cs.position = Vector3(0.0, 0.18, 0.0)
	sb.add_child(cs)
	holder.add_child(sb)
	if _delta_store != null:
		_delta_store.world_radio_states[rid] = {"on": true, "freq": _inventory.radio_freq_mhz if _inventory != null else 148.42, "picked": false}
	_sync_world_radio_audio(rid, holder, true)
	return holder


func _exit_tree() -> void:
	stop_radio_clip()
	var gs := GameSettingsService.get_service()
	if _amb_bus_idx >= 0 and not gs.mute_ambience:
		AudioServer.set_bus_volume_db(_amb_bus_idx, linear_to_db(maxf(0.0001, gs.vol_ambience)))
	if _threats_bus_idx >= 0 and not gs.mute_effects:
		AudioServer.set_bus_volume_db(_threats_bus_idx, linear_to_db(maxf(0.0001, gs.vol_effects)))


func toggle_world_radio_box(radio_id: String, node_3d: Node3D) -> bool:
	if _delta_store == null or node_3d == null:
		return false
	var st: Dictionary = _delta_store.world_radio_states.get(radio_id, {"on": false, "freq": 148.42, "picked": false})
	var next_on: bool = not bool(st.get("on", false))
	st["on"] = next_on
	_delta_store.world_radio_states[radio_id] = st
	_sync_world_radio_audio(radio_id, node_3d, next_on)
	_play_click_pattern(1 if absf(float(st.get("freq", 148.42)) - 148.42) < 0.025 else 2)
	return next_on


func _sync_world_radio_audio(radio_id: String, node_3d: Node3D, is_on: bool) -> void:
	var rec: Dictionary = active_world_radios.get(radio_id, {})
	if is_on:
		var p3_raw = rec.get("player", null)
		var p3: AudioStreamPlayer3D = (p3_raw as AudioStreamPlayer3D) if (p3_raw != null and is_instance_valid(p3_raw)) else null
		if p3 == null:
			p3 = AudioStreamPlayer3D.new()
			p3.name = "WorldRadio3D_" + radio_id
			p3.bus = &"Radio" if AudioServer.get_bus_index("Radio") >= 0 else &"Master"
			WorldAudioController.configure_spatial_player(p3, 6.0, 30.0, 5200.0, -20.0, 1.2, false)
			p3.volume_db = -8.0
			if not _squelch_clips.is_empty():
				p3.stream = _squelch_clips[absi(radio_id.hash()) % _squelch_clips.size()]
			p3.finished.connect(func():
				if is_instance_valid(p3) and bool((active_world_radios.get(radio_id, {}) as Dictionary).get("on", false)):
					p3.play()
			)
			node_3d.add_child(p3)
		if not p3.playing and p3.stream != null:
			p3.play()
		active_world_radios[radio_id] = {"node": node_3d, "player": p3, "on": true}
	else:
		if rec.has("player") and is_instance_valid(rec["player"]):
			(rec["player"] as AudioStreamPlayer3D).stop()
		active_world_radios.erase(radio_id)


func compute_reception() -> Dictionary:
	if _inventory == null:
		return {"signal": 0.0, "locked": false, "anomaly": false, "status": "NO RECEIVER"}
	var f: float = _inventory.radio_freq_mhz
	var tier: int = _delta_store.relay_escalation_tier if _delta_store != null else 0
	var terrain_bonus: float = 0.0
	if _player != null and _sampler != null and _origin != null:
		var wp := _origin.local_to_world(_player.global_position)
		var sp := _sampler.sample_point(wp.x, wp.z)
		var elev_n: float = clampf(float(sp.get("height", 0.0)) / 240.0, 0.0, 1.0)
		var bl: float = float(BiomeRegistry.get_spec(int(sp.get("biome_id", 0))).get("blight", 0.0))
		terrain_bonus = elev_n * 18.0 - bl * 14.0
	if _inventory.has_portable_radio_box:
		terrain_bonus += 18.0
	if _clock != null and (_clock.weather == WorldClockWeather.WeatherState.HEAVY_RAIN or _clock.weather == WorldClockWeather.WeatherState.WINTER_BLIZZARD):
		terrain_bonus -= 8.0

	var sig: float = clampf(12.0 + terrain_bonus * 0.6, 5.0, 35.0)
	var locked: bool = false
	var anomaly: bool = false
	var status: String = "STATIC CARRIER — Sweep 148.20..151.85 MHz (50 kHz grid) for powered relay locks."

	if absf(f - 148.42) < 0.025:
		anomaly = true
		var base_an := 42.0 if tier == 0 else minf(94.0, 42.0 + float(tier) * 16.0)
		sig = clampf(base_an + terrain_bonus * 0.4, 24.0, 99.0)
		if tier == 0:
			status = "OFF-GRID SPLIT CARRIER (148.42 MHz) · +20 kHz above Ch. 5 · Faint single-click pulse, no voice."
		elif tier == 1:
			status = "OFF-GRID SPLIT CARRIER (148.42 MHz) · Dry static click followed by clipped unmodulated hum."
		elif tier == 2:
			status = "OFF-GRID SPLIT CARRIER (148.42 MHz) · Intermittent breathless carrier echo across ridge steel."
		else:
			status = "OFF-GRID SPLIT CARRIER (148.42 MHz) · Continuous resonant lock converging north on Station HF-01."
	elif _delta_store != null:
		for tid in _delta_store.activated_towers.keys():
			var t: Dictionary = _delta_store.activated_towers[tid]
			var tf: float = float(t["freq_mhz"])
			if absf(tf - f) < 0.024:
				sig = clampf(92.0 + terrain_bonus * 0.25, 76.0, 100.0)
				locked = true
				status = "SIGNAL LOCKED: %s · Automated emergency beacon active." % t["name"]
				break

	if not _inventory.radio_enabled:
		status = ("POWER OFF (CELL %.0f%%) · " % _inventory.radio_battery) + status
	elif _inventory.radio_battery <= 0.05:
		sig = 0.0
		status = "BATTERY DEPLETED — Install a fresh 6V cell to restore reception."

	return {"signal": sig, "locked": locked, "anomaly": anomaly, "status": status}


func _play_click_pattern(clicks: int) -> void:
	if _click_clip == null or _radio_click_player == null:
		return
	if _inventory != null and _inventory.radio_muted:
		return
	_radio_click_player.stream = _click_clip
	_radio_click_player.pitch_scale = 0.88 if clicks == 1 else 1.04
	_radio_click_player.play()
	if clicks >= 2:
		_click_followup_t = 0.16


func _physics_process(delta: float) -> void:
	if _click_followup_t > 0.0:
		_click_followup_t -= delta
		if _click_followup_t <= 0.0 and is_instance_valid(_radio_click_player) and _click_clip != null:
			_radio_click_player.pitch_scale = 1.08
			_radio_click_player.play()
	if _inventory == null:
		return

	# Update battery drain & tier-jump event
	_inventory.step_radio_battery(delta)
	var tier_now: int = _delta_store.relay_escalation_tier if _delta_store != null else 0
	if tier_now != _last_tier:
		_last_tier = tier_now
		if tier_now == 2:
			_inventory.radio_freq_mhz = 148.42
			_inventory.radio_enabled = true
			_play_click_pattern(1)
		_broadcast_timer = minf(_broadcast_timer, 3.5)

	var rec: Dictionary = compute_reception()
	current_signal_strength = float(rec["signal"])
	current_is_locked = bool(rec["locked"])
	current_status_text = String(rec["status"])
	var is_anom: bool = bool(rec["anomaly"])
	reception_updated.emit(current_signal_strength, current_is_locked, current_status_text)

	var audible_on: bool = _inventory.radio_enabled and not _inventory.radio_muted and _inventory.radio_battery > 0.05
	var vol: float = _inventory.radio_volume if audible_on else 0.0

	if _radio_static_player != null:
		if audible_on and not _radio_static_player.playing and _radio_static_player.stream != null:
			_radio_static_player.play()
		var static_gain: float = vol * lerpf(0.75, 0.22, current_signal_strength / 100.0)
		var target_db: float = linear_to_db(maxf(0.0005, static_gain * 0.22)) if audible_on else -60.0
		_radio_static_player.volume_db = lerpf(_radio_static_player.volume_db, target_db, clampf(delta * 6.0, 0.04, 1.0))

	if _radio_hum_player != null:
		if audible_on and is_anom and not _radio_hum_player.playing and _radio_hum_player.stream != null:
			_radio_hum_player.play()
		var hum_strength: float = (0.14 + float(tier_now) * 0.14) * vol if (audible_on and is_anom) else 0.0
		_radio_hum_player.pitch_scale = 0.50 + float(tier_now) * 0.06
		var hum_db: float = linear_to_db(maxf(0.0005, hum_strength * 0.30)) if hum_strength > 0.01 else -60.0
		_radio_hum_player.volume_db = lerpf(_radio_hum_player.volume_db, hum_db, clampf(delta * 4.5, 0.03, 1.0))

	# Tactical audio-masking tradeoff: louder radio softens external cues (Ambience & Threats)
	var target_mask: float = vol * (0.48 if is_anom else 0.36) if audible_on else 0.0
	_mask_smooth = lerpf(_mask_smooth, target_mask, clampf(delta * 4.0, 0.04, 1.0))
	current_masking_factor = _mask_smooth
	var gs := GameSettingsService.get_service()
	if _amb_bus_idx >= 0 and not gs.mute_ambience:
		var amb_base := linear_to_db(maxf(0.0001, gs.vol_ambience))
		AudioServer.set_bus_volume_db(_amb_bus_idx, amb_base - lerpf(0.0, 5.5, _mask_smooth))
	if _threats_bus_idx >= 0 and not gs.mute_effects:
		var th_base := linear_to_db(maxf(0.0001, gs.vol_effects))
		AudioServer.set_bus_volume_db(_threats_bus_idx, th_base - lerpf(0.0, 6.5, _mask_smooth))

	# Periodic essential / anomaly broadcasts
	if _radio_voice_player != null and _radio_voice_player.playing:
		if not audible_on and not _override_broadcast_active:
			stop_radio_clip()
		else:
			var v_lin: float = _inventory.radio_volume if (not _inventory.radio_muted) else 0.0
			if _override_broadcast_active and not _inventory.radio_muted:
				v_lin = maxf(0.45, v_lin)
			var tgt_v_db: float = (_voice_base_db + linear_to_db(maxf(0.0005, v_lin))) if v_lin > 0.004 else -60.0
			_radio_voice_player.volume_db = lerpf(_radio_voice_player.volume_db, tgt_v_db, clampf(delta * 10.0, 0.08, 1.0))

	if _broadcast_dur_left > 0.0:
		_broadcast_dur_left -= delta
		if _broadcast_dur_left <= 0.0:
			broadcast_active = false
			_override_broadcast_active = false
			stop_radio_clip()
			broadcast_ended.emit()
	elif audible_on and not _override_broadcast_active:
		_broadcast_timer -= delta
		if _broadcast_timer <= 0.0:
			_broadcast_timer = randf_range(34.0, 56.0)
			if is_anom:
				var pool: Array = BROADCAST_ANOMALY_BY_TIER.get(tier_now, BROADCAST_ANOMALY_BY_TIER[0])
				var item: Dictionary = pool[_broadcast_idx % pool.size()]
				_broadcast_idx += 1
				_play_click_pattern(1)
				broadcast_active = true
				_broadcast_dur_left = float(item["dur"])
				current_broadcast_dur = maxf(2.0, _broadcast_dur_left)
				if _delta_store != null:
					_delta_store.finale_state["radio_calls_answered"] = int(_delta_store.finale_state.get("radio_calls_answered", 0)) + 1
				play_radio_clip(String(item.get("clip_id", "")), String(item.get("tape_id", "")), -1.0)
				broadcast_started.emit(148.42, String(item["speaker"]), String(item["line"]), true)
			elif current_is_locked or absf(_inventory.radio_freq_mhz - 148.40) < 0.025 or absf(_inventory.radio_freq_mhz - 148.20) < 0.025:
				var item2: Dictionary = BROADCAST_ESSENTIAL[_broadcast_idx % BROADCAST_ESSENTIAL.size()]
				_broadcast_idx += 1
				_play_click_pattern(2)
				broadcast_active = true
				_broadcast_dur_left = float(item2["dur"])
				current_broadcast_dur = maxf(2.0, _broadcast_dur_left)
				play_radio_clip(String(item2.get("clip_id", "")), String(item2.get("tape_id", "")), -1.5)
				broadcast_started.emit(_inventory.radio_freq_mhz, String(item2["speaker"]), String(item2["line"]), false)

	# Occlude deployed/world cassette radios realistically behind walls & terrain
	if _world_audio != null and not active_world_radios.is_empty():
		for rid in active_world_radios.keys():
			var rrec: Dictionary = active_world_radios[rid]
			var rp_raw = rrec.get("player", null)
			if rp_raw == null or not is_instance_valid(rp_raw):
				active_world_radios.erase(rid)
				continue
			var rp := rp_raw as AudioStreamPlayer3D
			if rp.playing:
				var target_occ := _world_audio.sample_occlusion_to(rp.global_position)
				var cur_occ := lerpf(float(rrec.get("occ", 0.0)), target_occ, clampf(delta * 6.0, 0.05, 1.0))
				rrec["occ"] = cur_occ
				active_world_radios[rid] = rrec
				rp.attenuation_filter_cutoff_hz = lerpf(5200.0, 920.0, cur_occ)
				rp.volume_db = -8.0 - 8.5 * cur_occ

	# Music deck crossfader & mood selection
	_music_eval_timer -= delta
	if _music_eval_timer <= 0.0:
		_music_eval_timer = 1.5
		_eval_music_mood(false)
	if _music_fade_t < 1.0:
		_music_fade_t = minf(1.0, _music_fade_t + delta * 0.45)
		var in_p := _music_deck_a if _music_active_is_a else _music_deck_b
		var out_p := _music_deck_b if _music_active_is_a else _music_deck_a
		if in_p != null:
			in_p.volume_db = lerpf(-48.0, -6.0, _music_fade_t)
		if out_p != null:
			out_p.volume_db = lerpf(-6.0, -60.0, _music_fade_t)
			if _music_fade_t >= 0.99 and out_p.playing:
				out_p.stop()


func _eval_music_mood(force: bool) -> void:
	if loaded_music_count == 0:
		current_music_mood = "none"
		return
	var desired := "calm"
	if _override_music_mood != "":
		desired = _override_music_mood
	elif _player != null and _sampler != null and _origin != null:
		var wp := _origin.local_to_world(_player.global_position)
		var sp := _sampler.sample_point(wp.x, wp.z)
		var bid: int = int(sp.get("biome_id", 0))
		var bl: float = float(BiomeRegistry.get_spec(bid).get("blight", 0.0))
		var tier_now: int = _delta_store.relay_escalation_tier if _delta_store != null else 0
		var st_val: float = float(_strain_ref.get("strain")) if (_strain_ref != null and "strain" in _strain_ref) else 0.0
		if _inventory != null and _inventory.warmth > 92.0 and bid == BiomeRegistry.Id.GREEN_ISLAND:
			desired = "shelter"
		elif bl >= 0.35:
			desired = "blight"
		elif tier_now >= 2 or st_val >= 52.0:
			desired = "tension"
		else:
			desired = "calm"

	if not force and desired == current_music_mood:
		return
	var pool: Array = _music_pools.get(desired, [])
	if pool.is_empty():
		pool = _music_pools.get("calm", [])
	if pool.is_empty():
		return
	current_music_mood = desired
	_music_active_is_a = not _music_active_is_a
	var target_p := _music_deck_a if _music_active_is_a else _music_deck_b
	target_p.stream = pool[randi() % pool.size()]
	target_p.volume_db = -48.0
	target_p.play()
	_music_fade_t = 0.0
