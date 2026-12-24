extends SceneTree

const Assert = preload("res://tests/test_assert.gd")


func _initialize() -> void:
	var a := Assert.new("test_terrain_sampler")

	var bp_a := WorldBlueprint.new(4041994)
	var bp_b := WorldBlueprint.new(4041994)
	var bp_c := WorldBlueprint.new(9876543)
	var s_a := TerrainSampler.new(bp_a)
	var s_b := TerrainSampler.new(bp_b)
	var s_c := TerrainSampler.new(bp_c)

	var probes: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(512.0, -512.0),
		Vector2(-4200.0, 3100.0),
		Vector2(bp_a.crash_site_pos.x, bp_a.crash_site_pos.z),
		Vector2(29000.0, 0.0),
		Vector2(-31500.0, 31500.0),
		Vector2(12800.0, -19400.0),
	]

	var diff_count: int = 0
	for p in probes:
		var ra: Dictionary = s_a.sample_point(p.x, p.y)
		var rb: Dictionary = s_b.sample_point(p.x, p.y)
		var rc: Dictionary = s_c.sample_point(p.x, p.y)

		a.near(float(ra["height"]), float(rb["height"]), 0.0001, "identical seed deterministic height at %s" % str(p))
		a.eq(int(ra["biome_id"]), int(rb["biome_id"]), "identical seed deterministic biome at %s" % str(p))
		a.near(float(ra["anomaly"]), float(rb["anomaly"]), 0.0001, "identical seed deterministic anomaly at %s" % str(p))

		a.is_finite_f(float(ra["height"]), "finite height at %s" % str(p))
		a.is_finite_f(float(ra["anomaly"]), "finite anomaly at %s" % str(p))
		a.is_finite_f(float(ra["river_water_y"]), "finite river_water_y at %s" % str(p))
		a.is_true(float(ra["anomaly"]) >= 0.0 and float(ra["anomaly"]) <= 1.0, "anomaly clamped [0,1]")

		var nrm: Vector3 = s_a.get_normal(p.x, p.y)
		a.is_finite_v3(nrm, "finite normal at %s" % str(p))
		a.near(nrm.length(), 1.0, 0.001, "unit normal length at %s" % str(p))
		a.is_true(nrm.y > 0.0, "normal points upward (+Y) at %s" % str(p))

		if absf(float(ra["height"]) - float(rc["height"])) > 0.1:
			diff_count += 1

	a.is_true(diff_count >= 4, "different seeds produce distinct heights across basin")

	# Rim elevation must rise substantially above average interior basin elevation
	var interior_sum: float = 0.0
	var interior_pts: Array[Vector2] = [Vector2(0, 0), Vector2(4000, 4000), Vector2(-4000, 4000), Vector2(4000, -4000), Vector2(-4000, -4000)]
	for ip in interior_pts:
		interior_sum += bp_a.eval_macro_height(ip.x, ip.y)
	var avg_interior_h: float = interior_sum / float(interior_pts.size())
	var rim_h: float = bp_a.eval_macro_height(32000.0, 0.0)
	a.is_true(rim_h > avg_interior_h + 100.0, "rim mountains rise sharply above average valley interior (rim=%.1f avg=%.1f)" % [rim_h, avg_interior_h])

	# Typed wrapper round-trip
	var td := TerrainSampleData.from_dict(s_a.sample_point(100.0, -200.0))
	a.is_true(td.is_valid(), "TerrainSampleData.is_valid()")

	a.finish(self)
