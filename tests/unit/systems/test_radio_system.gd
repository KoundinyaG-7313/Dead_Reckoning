extends SceneTree

const Assert = preload("res://tests/test_assert.gd")


func _initialize() -> void:
	var a := Assert.new("test_radio_system")
	var radio := RadioMusicSystem.new()
	root.add_child(radio)

	# Without setup/inventory, compute_reception returns safe NO RECEIVER contract
	var no_rx: Dictionary = radio.compute_reception()
	var typed_no_rx := RadioSignalData.from_dict(no_rx, 148.42)
	a.is_true(typed_no_rx.is_valid(), "RadioSignalData valid when uninitialized")
	a.eq(String(no_rx["status"]), "NO RECEIVER", "uninitialized receiver reports NO RECEIVER")

	# Wire minimal dependencies without audio asset dependency issues
	var bp := WorldBlueprint.new(4041994)
	var smp := TerrainSampler.new(bp)
	var fo := FloatingOrigin.new()
	var inv := SurvivalInventory.new()
	var store := ChunkDeltaStore.new(4041994, WorldBlueprint.WORLD_SIZE)
	root.add_child(fo)
	radio._inventory = inv
	radio._delta_store = store
	radio._sampler = smp
	radio._origin = fo

	# Off-carrier frequency vs 148.42 MHz anomaly carrier
	inv.radio_freq_mhz = 150.10
	var rec_off: Dictionary = radio.compute_reception()
	a.is_true(RadioSignalData.from_dict(rec_off, inv.radio_freq_mhz).is_valid(), "off-carrier signal data valid")

	inv.radio_freq_mhz = 148.42
	var rec_anom: Dictionary = radio.compute_reception()
	a.is_true(RadioSignalData.from_dict(rec_anom, inv.radio_freq_mhz).is_valid(), "carrier 148.42 signal data valid")
	a.is_true(float(rec_anom["signal"]) >= 0.0 and float(rec_anom["signal"]) <= 100.0, "signal bounded [0,100]")

	# External broadcast signal emission contract
	var seen_bcast: Array[String] = []
	radio.broadcast_started.connect(func(_freq: float, _spk: String, txt: String, _is_a: bool) -> void:
		seen_bcast.append(txt)
	)
	radio.register_external_broadcast(148.42, "TEST", "Unit broadcast line", 4.0, true)
	a.is_true(radio.broadcast_active, "external broadcast activates flag")
	a.eq(seen_bcast.size(), 1, "broadcast_started emitted")
	radio.clear_external_broadcast()
	a.is_false(radio.broadcast_active, "clear_external_broadcast clears flag")

	# Escalating anomaly broadcasts exist for tiers 0..3
	for tier in range(4):
		var entries: Array = RadioMusicSystem.BROADCAST_ANOMALY_BY_TIER.get(tier, [])
		a.is_true(entries.size() >= 1, "tier %d has anomaly broadcast lines" % tier)

	fo.free()
	radio.free()
	a.finish(self)
