extends SceneTree

const Assert = preload("res://tests/test_assert.gd")


func _initialize() -> void:
	var a := Assert.new("test_save_load_roundtrip")
	var slot_path := "user://saves/_integration_roundtrip.json"

	var inv := SurvivalInventory.new()
	inv.health = 68.0
	inv.hunger = 51.0
	inv.thirst = 44.0
	inv.grant_pickup("diesel", 10.0)
	inv.grant_pickup("spark_plug", 2.0)
	inv.radio_freq_mhz = 148.42
	inv.radio_enabled = true

	var cw := WorldClockWeather.new()
	cw.set_date_offset_for_season(14, 21.5, WorldClockWeather.WeatherState.DENSE_FOG)

	var store := ChunkDeltaStore.new(4041994, WorldBlueprint.WORLD_SIZE)
	store.cold_open_completed = true
	store.cold_open_escape_sec = 11.4
	store.activate_relay_tower(1, Vector3(1000.0, 62.0, -900.0), "Relay_Tower_01")
	store.activate_relay_tower(2, Vector3(-2400.0, 88.0, 1500.0), "Relay_Tower_02")
	store.map_strokes.append({
		"color_idx": 1,
		"space": "world",
		"stamp": "RELAY",
		"points": [Vector2(1000.0, -900.0), Vector2(1050.0, -860.0)],
	})
	store.discovered_clues["clue_01"] = {"title": "Broken Seal", "day": 14}
	store.world_radio_states["cabin_01"] = {"on": true, "freq": 148.42, "picked": false}
	store.capture_runtime_state(Vector3(-512.25, 34.5, 1280.75), 1.85, inv, cw, 2460.0)

	var err: Error = store.save_to_disk(slot_path)
	a.eq(err, OK, "roundtrip save_to_disk OK")

	var loaded := ChunkDeltaStore.new(4041994, WorldBlueprint.WORLD_SIZE)
	a.is_true(loaded.load_from_disk(slot_path), "roundtrip load_from_disk OK")
	a.is_true(loaded.cold_open_completed, "cold_open_completed preserved")
	a.near(loaded.cold_open_escape_sec, 11.4, 0.01, "cold_open_escape_sec preserved")
	a.eq(loaded.get_activated_tower_count(), 2, "2 towers preserved")
	a.eq(loaded.get_relay_escalation_tier(), 2, "tier 2 preserved")
	a.near(loaded.playtime_sec, 2460.0, 0.1, "playtime_sec preserved")
	a.eq(loaded.map_strokes.size(), 1, "map stroke preserved")
	a.is_true(loaded.discovered_clues.has("clue_01"), "discovered clue preserved")
	a.is_true(bool((loaded.world_radio_states.get("cabin_01", {}) as Dictionary).get("on", false)), "world radio state preserved")

	var inv_after := SurvivalInventory.new()
	inv_after.apply_save_dict(loaded.player_state)
	a.near(inv_after.health, 68.0, 0.01, "player health round-trip")
	a.near(inv_after.diesel_liters, 10.0, 0.01, "player diesel round-trip")
	a.eq(inv_after.spark_plugs, 2, "player spark plugs round-trip")
	a.is_true(inv_after.radio_enabled, "player radio enabled round-trip")

	var wp: Array = loaded.player_state["world_pos"]
	a.near(float(wp[0]), -512.25, 0.001, "world_pos X round-trip")
	a.near(float(wp[1]), 34.5, 0.001, "world_pos Y round-trip")
	a.near(float(wp[2]), 1280.75, 0.001, "world_pos Z round-trip")
	a.eq(int(loaded.clock_state["day_index"]), 14, "clock day_index round-trip")
	a.eq(int(loaded.clock_state["weather"]), WorldClockWeather.WeatherState.DENSE_FOG, "clock weather round-trip")

	if FileAccess.file_exists(slot_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_path))

	a.finish(self)
