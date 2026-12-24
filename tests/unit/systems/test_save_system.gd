extends SceneTree

const Assert = preload("res://tests/test_assert.gd")


func _initialize() -> void:
	var a := Assert.new("test_save_system")
	var test_path := "user://saves/_unit_test_delta.json"

	var store := ChunkDeltaStore.new(4041994, WorldBlueprint.WORLD_SIZE)
	store.mark_pickup_collected("pk_test_1")
	store.service_site_generator(12, 6.5, true)
	a.is_true(store.is_site_powered(12), "generator powers on with diesel >= 1 and spark plug")
	a.is_true(store.activate_relay_tower(7, Vector3(120.0, 40.0, -340.0), "Relay_Test"), "relay activates once")
	a.is_false(store.activate_relay_tower(7, Vector3(120.0, 40.0, -340.0), "Relay_Test"), "duplicate relay activation ignored")
	a.eq(store.get_relay_escalation_tier(), 1, "escalation tier bumps to 1")
	store.add_carved_blaze(Vector3(256.0, 12.0, -128.0), Vector3(0.0, 0.0, 1.0))
	store.set_dropped_bag("duffel", Vector3(50.0, 10.0, 60.0), 1.25)
	store.add_log_entry("SAT, OCT 24, 1998", "18:05", "DRIZZLE", "TEST NOTE", "Verified unit save.")

	var save_err: Error = store.save_to_disk(test_path)
	a.eq(save_err, OK, "save_to_disk returns OK")

	var loaded := ChunkDeltaStore.new(4041994, WorldBlueprint.WORLD_SIZE)
	a.is_true(loaded.load_from_disk(test_path), "load_from_disk succeeds")
	a.is_true(loaded.is_pickup_collected("pk_test_1"), "pickup state persisted")
	a.is_true(loaded.is_site_powered(12), "powered site persisted")
	a.is_true(loaded.is_tower_activated(7), "activated tower persisted")
	a.eq(loaded.get_relay_escalation_tier(), 1, "relay tier persisted")
	a.eq(loaded.get_blazes_in_chunk(Vector2i(2, -1)).size(), 1, "carved blaze chunk lookup persisted")
	a.is_true(bool(loaded.get_dropped_bag("duffel").get("placed", false)), "dropped bag persisted")
	a.is_true(loaded.logbook_entries.size() >= 2, "logbook entries persisted")

	# Reject mismatched world size
	var mismatched := ChunkDeltaStore.new(4041994, 32000.0)
	a.is_false(mismatched.load_from_disk(test_path), "mismatched world_size_m rejected safely")

	# Format helper sanity
	a.eq(SaveSlotManager.format_playtime(3725.0), "1h 02m", "format_playtime hours")
	a.eq(SaveSlotManager.format_playtime(125.0), "2m 05s", "format_playtime minutes")

	if FileAccess.file_exists(test_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))

	a.finish(self)
