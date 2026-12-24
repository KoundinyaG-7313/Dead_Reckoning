class_name UIAudioFeedback
extends RefCounted

# Plays debounced UI interaction sounds on the dedicated UI audio bus.

var _last_ui_hover_ms: int = -1000


func play_ui_sfx(ev: AudioEvent, sfx_banks: Dictionary, ui_player: AudioStreamPlayer) -> void:
	if ev.tag == "ui_hover":
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - _last_ui_hover_ms < 55:
			return
		_last_ui_hover_ms = now_ms
	var bank: Array = sfx_banks.get(ev.tag, [])
	if bank.is_empty() or ui_player == null:
		return
	ui_player.stream = bank[randi() % bank.size()] as AudioStream
	ui_player.pitch_scale = ev.pitch_scale
	ui_player.volume_db = ev.volume_db
	ui_player.play()
