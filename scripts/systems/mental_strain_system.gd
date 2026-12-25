class_name MentalStrainSystem
extends Node

## Hidden Mental-Strain & Perception Controller.
## Strictly NO visible strain meter anywhere in the UI.
## Escalates subtly from mild compass jitter & FOV breathing (25..50) into
## phantom 148.42 clicks & triple guy-wire taps (50..75), and fleeting shadow
## glimpses & false footsteps behind the player only after sustained high strain (75..100).

signal hallucination_glimpse_requested(world_pos: Vector3)

var strain: float = 6.0 # 0..100 hidden value, persisted in delta_store.finale_state["mental_strain"]
var perception_tier: int = 0 # 0=Clear, 1=Subtle, 2=Unsettling, 3=High
var compass_jitter_rad: float = 0.0

var _player: ThirdPersonPlayer
var _inventory: SurvivalInventory
var _delta_store: ChunkDeltaStore
var _clock: WorldClockWeather
var _sampler: TerrainSampler
var _origin: FloatingOrigin
var _world_audio: WorldAudioController
var _radio_music: RadioMusicSystem

var _vignette_layer: CanvasLayer
var _vignette_rect: ColorRect
var _vignette_shader_mat: ShaderMaterial
var _cue_timer: float = 14.0
var _foot_phantom_timer: float = 28.0
var _glimpse_timer: float = 36.0
var _base_fov_cache: float = 62.0
var _breath_phase: float = 0.0
var _tap_queue: Array[Dictionary] = []


func setup(
	p_player: ThirdPersonPlayer,
	p_inventory: SurvivalInventory,
	p_delta_store: ChunkDeltaStore,
	p_clock: WorldClockWeather,
	p_sampler: TerrainSampler,
	p_origin: FloatingOrigin,
	p_world_audio: WorldAudioController,
	p_radio_music: RadioMusicSystem
) -> void:
	_player = p_player
	_inventory = p_inventory
	_delta_store = p_delta_store
	_clock = p_clock
	_sampler = p_sampler
	_origin = p_origin
	_world_audio = p_world_audio
	_radio_music = p_radio_music
	if _delta_store != null:
		strain = clampf(float(_delta_store.finale_state.get("mental_strain", 6.0)), 0.0, 100.0)
	_build_vignette_overlay()


func add_strain(amount: float) -> void:
	strain = clampf(strain + amount, 0.0, 100.0)
	if _delta_store != null:
		_delta_store.finale_state["mental_strain"] = strain


func apply_recovery(amount: float) -> void:
	strain = clampf(strain - amount, 0.0, 100.0)
	if _delta_store != null:
		_delta_store.finale_state["mental_strain"] = strain


func _build_vignette_overlay() -> void:
	_vignette_layer = CanvasLayer.new()
	_vignette_layer.name = "PerceptionVignetteLayer"
	_vignette_layer.layer = 5
	add_child(_vignette_layer)

	_vignette_rect = ColorRect.new()
	_vignette_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_rect.color = Color(0.02, 0.025, 0.032, 0.0)

	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv * vec2(1.18, 1.0));
	float vig = smoothstep(0.30, 0.85, dist) * intensity * (0.85 + 0.15 * pulse);
	COLOR = vec4(0.018, 0.022, 0.028, clamp(vig, 0.0, 0.62));
}
"""
	_vignette_shader_mat = ShaderMaterial.new()
	_vignette_shader_mat.shader = sh
	_vignette_rect.material = _vignette_shader_mat
	_vignette_layer.add_child(_vignette_rect)


func _physics_process(delta: float) -> void:
	if _player == null or _sampler == null or _origin == null or _delta_store == null:
		return

	var wp := _origin.local_to_world(_player.global_position)
	var sp := _sampler.sample_point(wp.x, wp.z)
	var bl: float = float(sp.get("blight", 0.0))
	var anom: float = float(sp.get("anomaly", 0.0))
	var bid: int = int(sp.get("biome_id", 0))
	var tier: int = _delta_store.relay_escalation_tier

	# Compute organic strain drift rate per real second
	var delta_rate: float = 0.0
	if bl >= 0.28:
		delta_rate += 0.42 * bl # Blighted bonewoods / sinkholes wear nerves down
	if anom >= 0.30:
		delta_rate += 0.28 * anom
	if _clock != null:
		var hr: float = _clock.time_of_day_sec / 3600.0
		var is_night: bool = (hr < 6.0 or hr >= 19.5)
		if is_night and (not _player.flashlight_enabled or (_inventory != null and _inventory.flashlight_battery <= 0.5)):
			delta_rate += 0.45
		if _clock.weather == WorldClockWeather.WeatherState.WINTER_BLIZZARD or _clock.weather == WorldClockWeather.WeatherState.HEAVY_RAIN:
			delta_rate += 0.12
	if _inventory != null:
		if _inventory.hours_awake > 20.0:
			delta_rate += 0.22
		if _inventory.warmth < 35.0:
			delta_rate += 0.32
		if _inventory.radio_enabled and absf(_inventory.radio_freq_mhz - 148.42) < 0.025:
			delta_rate += 0.24 + float(tier) * 0.14
	# Escalating valley baseline pressure from powered relays
	delta_rate += float(tier) * 0.11

	# Recovery factors (warm shelters, Green Islands, clean radio/score)
	if bid == BiomeRegistry.Id.GREEN_ISLAND:
		delta_rate -= 0.72
	if _inventory != null and _inventory.warmth > 90.0:
		delta_rate -= 0.85
	if _radio_music != null and _radio_music.current_music_mood in ["calm", "shelter"]:
		delta_rate -= 0.35
	if _inventory != null and _inventory.radio_enabled and not (absf(_inventory.radio_freq_mhz - 148.42) < 0.025):
		delta_rate -= 0.22

	strain = clampf(strain + delta_rate * delta, 0.0, 100.0)
	_delta_store.finale_state["mental_strain"] = strain

	if strain >= 75.0:
		perception_tier = 3
	elif strain >= 50.0:
		perception_tier = 2
	elif strain >= 25.0:
		perception_tier = 1
	else:
		perception_tier = 0

	var dread_scale: float = GameSettingsService.get_service().dread_audio_scale
	var strain_norm: float = clampf((strain - 18.0) / 82.0, 0.0, 1.0)
	if _world_audio != null:
		_world_audio.dread_level = clampf(maxf(_world_audio.dread_level * 0.94, strain_norm * (0.45 + float(tier) * 0.18) * dread_scale), 0.0, 1.0)

	# Visual edge vignette (no meters, no text!)
	_breath_phase += delta * lerpf(1.1, 2.35, strain_norm)
	if _vignette_shader_mat != null:
		_vignette_shader_mat.set_shader_parameter("intensity", strain_norm * 0.85)
		_vignette_shader_mat.set_shader_parameter("pulse", 0.5 + 0.5 * sin(_breath_phase))

	# Subtle compass needle drift jitter
	if perception_tier >= 1:
		compass_jitter_rad = sin(_breath_phase * 2.7) * deg_to_rad(lerpf(2.0, 14.0, strain_norm))
	else:
		compass_jitter_rad = 0.0

	if not _tap_queue.is_empty():
		var pending_taps: Array[Dictionary] = []
		for tp in _tap_queue:
			var rem: float = float(tp["t"]) - delta
			if rem <= 0.0:
				if is_instance_valid(_world_audio) and is_instance_valid(_player):
					_world_audio.play_world_sfx_3d("metal_tap", _player.global_position + (tp["off"] as Vector3), -8.5)
			else:
				tp["t"] = rem
				pending_taps.append(tp)
		_tap_queue = pending_taps

	# Tiered sensory cues (never loud cheap jumpscares)
	_cue_timer -= delta
	if _cue_timer <= 0.0:
		if perception_tier == 1:
			_cue_timer = randf_range(28.0, 44.0)
			if _world_audio != null and dread_scale > 0.1:
				var ang := randf_range(0.0, TAU)
				_world_audio.play_world_sfx_3d("metal_tap", _player.global_position + Vector3(cos(ang) * 14.0, 1.5, sin(ang) * 14.0), -11.0 * (2.0 - dread_scale))
		elif perception_tier >= 2:
			_cue_timer = randf_range(16.0, 28.0)
			if _world_audio != null and dread_scale > 0.1:
				# Triple guy-wire tap pattern echoing Blackwood 1989 / Orderly Bell 1998
				var side_ang := _player.rotation.y + (PI * 0.65 if randf() < 0.5 else -PI * 0.65)
				var local_off: Vector3 = Vector3(-sin(side_ang), 0.2, -cos(side_ang)) * 18.0
				for k in range(3):
					_tap_queue.append({"t": float(k) * 0.42, "off": local_off})
		else:
			_cue_timer = 14.0

	# Sustained high strain: false footstep behind player + fleeting peripheral shadow glimpse
	if perception_tier >= 3:
		_foot_phantom_timer -= delta
		if _foot_phantom_timer <= 0.0:
			_foot_phantom_timer = randf_range(22.0, 38.0)
			if _world_audio != null and dread_scale > 0.15:
				var back := Basis(Vector3.UP, _player.rotation.y).z * 6.5
				_world_audio.play_world_sfx_3d("door_creak", _player.global_position + back, -14.0)
		_glimpse_timer -= delta
		if _glimpse_timer <= 0.0:
			_glimpse_timer = randf_range(26.0, 44.0)
			var side := _player.rotation.y + (0.9 if randf() < 0.5 else -0.9)
			var g_local := _player.global_position + Vector3(-sin(side), 0.0, -cos(side)) * 26.0
			hallucination_glimpse_requested.emit(_origin.local_to_world(g_local))
