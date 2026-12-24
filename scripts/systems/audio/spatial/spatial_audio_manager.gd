class_name SpatialAudioManager
extends RefCounted

# Dispatches pooled 3D one-shot world sound effects with immediate occlusion sampling.

var _sfx_pool_idx: int = 0


static func configure_spatial_player(
	p3: AudioStreamPlayer3D,
	unit_size_m: float,
	max_dist_m: float,
	cutoff_hz: float = 6500.0,
	filter_db: float = -18.0,
	panning: float = 1.15,
	use_doppler: bool = false
) -> void:
	AudioBankLoader.configure_spatial_player(p3, unit_size_m, max_dist_m, cutoff_hz, filter_db, panning, use_doppler)


func play_world_sfx_3d(
	ev: AudioEvent,
	sfx_banks: Dictionary,
	pool: AudioPool,
	player: ThirdPersonPlayer,
	captions: AudioCaptionManager
) -> void:
	var bank: Array = sfx_banks.get(ev.tag, [])
	if bank.is_empty() or pool.sfx_pool.is_empty():
		return
	var slot_idx: int = _sfx_pool_idx % pool.sfx_pool.size()
	var p3: AudioStreamPlayer3D = pool.sfx_pool[slot_idx]
	_sfx_pool_idx += 1
	var occ: float = AudioOcclusion.sample_occlusion_to(player, pool.listener, ev.local_pos)
	pool.sfx_pool_meta[slot_idx] = {"base_vol": ev.volume_db, "occ": occ, "tgt_occ": occ}
	p3.global_position = ev.local_pos
	p3.stream = bank[randi() % bank.size()] as AudioStream
	p3.pitch_scale = ev.pitch_scale
	p3.attenuation_filter_cutoff_hz = lerpf(6200.0, 1050.0, occ)
	p3.volume_db = ev.volume_db - 7.5 * occ
	p3.play()
	if ev.caption_enabled and (player == null or player.global_position.distance_to(ev.local_pos) <= 28.0):
		captions.emit_sfx_caption(ev.tag)
