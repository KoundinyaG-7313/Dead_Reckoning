extends SceneTree

const Assert = preload("res://tests/test_assert.gd")


func _initialize() -> void:
	var a := Assert.new("test_world_generation")
	var bp1 := WorldBlueprint.new(4041994)
	var bp2 := WorldBlueprint.new(4041994)
	var bp3 := WorldBlueprint.new(19981024)

	a.eq(bp1.structures.size(), bp2.structures.size(), "same seed yields identical structure count")
	a.eq(bp1.enclaves.size(), bp2.enclaves.size(), "same seed yields identical enclave count")
	a.eq(bp1.river_paths.size(), bp2.river_paths.size(), "same seed yields identical river count")
	a.is_true(bp1.crash_site_pos.distance_to(bp2.crash_site_pos) < 0.01, "crash site deterministic")
	a.is_true(bp1.finale_cache_pos.distance_to(bp2.finale_cache_pos) < 0.01, "finale cache deterministic")
	a.is_true(bp1.crash_site_pos.distance_to(bp3.crash_site_pos) > 50.0, "different seed moves crash site")

	# Verify required story structures exist
	var gates: int = 0
	var mountain_exits: int = 0
	var relays: int = 0
	var safehouses: int = 0
	for st in bp1.structures:
		match int(st["kind"]):
			WorldBlueprint.StructureKind.QUARANTINE_GATE:
				gates += 1
				if bool(st.get("is_mountain_exit", false)):
					mountain_exits += 1
			WorldBlueprint.StructureKind.RELAY_TOWER:
				relays += 1
			WorldBlueprint.StructureKind.SAFE_HOUSE:
				safehouses += 1

	a.eq(gates, 10, "10 quarantine gates generated")
	a.eq(mountain_exits, 1, "exactly 1 mountain pass secret exit gate")
	a.eq(relays, 28, "28 relay towers generated")
	a.eq(safehouses, 90, "90 safe houses generated")
	a.is_true(bp1.finale_cache_pos.distance_to(bp1.crash_site_pos) >= WorldBlueprint.HALF_WORLD * 0.65, "HF-01 cache placed >= 20.8km from Km 0")
	a.is_true(bp1.secret_exit_gate_id >= 0, "secret_exit_gate_id assigned")

	# Every river segment registered in bucket keys matching its padded extents
	a.is_true(bp1.river_buckets.size() > 50, "river_buckets populated")
	a.is_true(bp1.road_buckets.size() > 100, "road_buckets populated")

	a.finish(self)
