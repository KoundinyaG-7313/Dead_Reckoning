class_name PlayerGearAudio
extends RefCounted

# Dispatches non-spatial player gear/foley audio events on a round-robin pool.

var _gear_idx: int = 0


func play_gear_sfx(
	ev: AudioEvent,
	sfx_banks: Dictionary,
	gear_players: Array[AudioStreamPlayer],
	captions: AudioCaptionManager
) -> void:
	var bank: Array = sfx_banks.get(ev.tag, [])
	if bank.is_empty() or gear_players.is_empty():
		return
	var gp: AudioStreamPlayer = gear_players[_gear_idx % gear_players.size()]
	_gear_idx += 1
	gp.stream = bank[randi() % bank.size()] as AudioStream
	gp.pitch_scale = ev.pitch_scale
	gp.volume_db = ev.volume_db
	gp.play()
	if ev.caption_enabled:
		captions.emit_sfx_caption(ev.tag)
