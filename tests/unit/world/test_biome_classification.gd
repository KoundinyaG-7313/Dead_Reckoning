extends SceneTree

const Assert = preload("res://tests/test_assert.gd")


func _initialize() -> void:
	var a := Assert.new("test_biome_classification")
	var specs: Array[Dictionary] = BiomeRegistry.get_all_specs()
	a.eq(specs.size(), BiomeRegistry.COUNT, "all 32 biome specs initialized")

	for i in range(BiomeRegistry.COUNT):
		var sp: Dictionary = BiomeRegistry.get_spec(i)
		a.eq(int(sp["id"]), i, "biome spec id matches index %d" % i)
		a.is_true((sp["splat"] as Array).size() == 8, "splat array has 8 channels")
		a.is_true(String(sp["name"]) != "", "biome has non-empty name")
		var bp := BiomeParameters.from_dict(sp)
		a.is_true(bp.is_valid(), "BiomeParameters valid for biome %d" % i)

	# Pale Bonewood must never contain living birch trees (regression guard)
	var pale_weights: Array = BiomeRegistry.get_spec(BiomeRegistry.Id.PALE_BONEWOOD)["tree_weights"]
	for entry in pale_weights:
		a.is_true(String(entry[1]) != "birch", "Pale Bonewood excludes living birch")

	# Rim wall always classifies as basalt rim cliff
	a.eq(BiomeRegistry.classify_base_biome(0.5, 0.5, 0.5, 0.1, 0.5, 0.8), BiomeRegistry.Id.BASALT_RIM_CLIFF, "outer rim classifies as BASALT_RIM_CLIFF")

	# High blight + dry region yields dry infected biome
	var blight_id: int = BiomeRegistry.classify_base_biome(0.4, 0.2, 0.82, 0.1, 0.2, 0.0)
	a.is_true(bool(BiomeRegistry.get_spec(blight_id)["is_dry_infected"]), "high dry blight classifies as dry infected biome")

	# Green Island spec has zero anomaly
	a.near(float(BiomeRegistry.get_spec(BiomeRegistry.Id.GREEN_ISLAND)["anomaly"]), 0.0, 0.0001, "GREEN_ISLAND has zero anomaly")

	a.finish(self)
