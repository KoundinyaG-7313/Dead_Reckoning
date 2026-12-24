class_name PlayerPhysiologicalAudio
extends RefCounted

# Drives exertion/cold breathing, ash/hypothermia coughing, vocal effort clips,
# and BPM-scaled heartbeat audio driven by dread, injury, or hypothermia.

var _exertion: float = 0.0
var _breath_timer: float = 1.6
var _heart_timer: float = 0.8
var _cough_timer: float = 18.0
var _last_voice_idx: Dictionary = {}


func play_voice_clip(
	player_node: AudioStreamPlayer,
	voice_banks: Dictionary,
	bank_key: String,
	vol_db: float,
	pitch: float
) -> void:
	var bank: Array = voice_banks.get(bank_key, [])
	if bank.is_empty() or player_node == null:
		return
	var count: int = bank.size()
	var prev: int = int(_last_voice_idx.get(bank_key, -1))
	var idx: int = randi() % count
	if count > 1 and idx == prev:
		idx = (idx + 1) % count
	_last_voice_idx[bank_key] = idx
	player_node.stream = bank[idx] as AudioStream
	player_node.volume_db = vol_db
	player_node.pitch_scale = pitch
	player_node.play()


func step_breathing_and_heartbeat(
	delta: float,
	player: ThirdPersonPlayer,
	inventory: SurvivalInventory,
	dread_level: float,
	current_surface: String,
	voice_banks: Dictionary,
	heartbeat_clip: AudioStream,
	pool: AudioPool
) -> void:
	var target_exert: float = 0.0
	if player.is_sprinting_now:
		target_exert = 0.85 + clampf(player.current_slope_deg / 40.0, 0.0, 0.15)
	elif player.is_moving_now and player.current_slope_deg > 16.0:
		target_exert = 0.42
	if inventory != null and inventory.energy < 40.0:
		target_exert = maxf(target_exert, clampf((40.0 - inventory.energy) / 40.0, 0.0, 1.0))

	var rate: float = 0.45 if target_exert > _exertion else 0.18
	_exertion = lerpf(_exertion, target_exert, clampf(delta * rate, 0.005, 1.0))

	var is_freezing: bool = (inventory != null and inventory.warmth < 32.0)

	_breath_timer -= delta
	if _breath_timer <= 0.0 and pool.breath_player != null and not pool.breath_player.playing:
		if _exertion > 0.32 and voice_banks.has("breath_exertion"):
			play_voice_clip(pool.breath_player, voice_banks, "breath_exertion", lerpf(-14.0, -3.5, _exertion), randf_range(0.94, 1.08))
			_breath_timer = lerpf(2.2, 0.95, _exertion)
		elif is_freezing and voice_banks.has("breath_cold"):
			var cold_t: float = clampf((32.0 - inventory.warmth) / 32.0, 0.0, 1.0)
			play_voice_clip(pool.breath_player, voice_banks, "breath_cold", lerpf(-13.0, -4.5, cold_t), randf_range(0.95, 1.05))
			_breath_timer = lerpf(3.4, 1.6, cold_t)
		elif voice_banks.has("breath_normal") and _exertion > 0.12:
			play_voice_clip(pool.breath_player, voice_banks, "breath_normal", -17.0, randf_range(0.96, 1.04))
			_breath_timer = randf_range(3.6, 5.2)
		else:
			_breath_timer = 1.2

	_cough_timer -= delta
	if _cough_timer <= 0.0:
		_cough_timer = randf_range(22.0, 48.0)
		if (current_surface == "ash" or is_freezing) and voice_banks.has("cough") and pool.voice_player != null and not pool.voice_player.playing:
			play_voice_clip(pool.voice_player, voice_banks, "cough", -7.5, randf_range(0.94, 1.04))

	if heartbeat_clip != null and pool.heart_player != null:
		var stress: float = clampf(dread_level, 0.0, 1.0)
		if inventory != null:
			if inventory.health < 45.0:
				stress = maxf(stress, clampf((45.0 - inventory.health) / 40.0, 0.0, 1.0))
			if inventory.warmth < 25.0:
				stress = maxf(stress, clampf((25.0 - inventory.warmth) / 25.0, 0.0, 0.85))
		if stress > 0.08:
			var dread_scale: float = GameSettingsService.get_service().dread_audio_scale
			_heart_timer -= delta
			if _heart_timer <= 0.0:
				var bpm: float = lerpf(64.0, 134.0, stress)
				_heart_timer = 60.0 / bpm
				pool.heart_player.stream = heartbeat_clip
				pool.heart_player.volume_db = lerpf(-22.0, 1.0, stress * dread_scale)
				pool.heart_player.pitch_scale = lerpf(0.92, 1.14, stress)
				pool.heart_player.play()
		else:
			_heart_timer = 0.25
