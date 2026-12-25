class_name GeneratorAudio
extends RefCounted

# Spawns and tracks persistent looping 3D hum emitters attached to powered generators.

var gen_hum_players: Dictionary = {}


func sync_generator_hum(site_id: int, anchor_node: Node3D, sfx_banks: Dictionary) -> void:
	if anchor_node == null or not is_instance_valid(anchor_node):
		return
	if gen_hum_players.has(site_id):
		var old_raw = gen_hum_players[site_id].get("player", null)
		if old_raw != null and is_instance_valid(old_raw):
			var old_p := old_raw as AudioStreamPlayer3D
			if not old_p.playing and old_p.stream != null:
				old_p.play()
			return
		gen_hum_players.erase(site_id)
	var hum_bank: Array = sfx_banks.get("van_warning", [])
	if hum_bank.is_empty():
		return
	var p3 := AudioStreamPlayer3D.new()
	p3.name = "GeneratorHum3D_%d" % site_id
	p3.bus = AudioBankLoader.safe_bus("WorldSFX")
	p3.stream = hum_bank[0] as AudioStream
	p3.pitch_scale = 0.34
	p3.volume_db = -14.0
	p3.position = Vector3(0.0, 1.1, 0.0)
	AudioBankLoader.configure_spatial_player(p3, 5.5, 34.0, 4200.0, -22.0, 1.15, false)
	p3.finished.connect(func():
		if is_instance_valid(p3):
			p3.play()
	)
	anchor_node.add_child(p3)
	p3.play()
	gen_hum_players[site_id] = {"player": p3, "occ": 0.0, "tgt_occ": 0.0}
