extends SceneTree

const Assert = preload("res://tests/test_assert.gd")


func _initialize() -> void:
	var a := Assert.new("test_player_world_interaction")

	# 1. Verify PlayerCharacter.tscn loads and exposes expected root script
	var p_scene: PackedScene = ResourceLoader.load("res://scenes/PlayerCharacter.tscn") as PackedScene
	a.is_true(p_scene != null, "PlayerCharacter.tscn loads")
	var player := p_scene.instantiate() as Node3D if p_scene != null else null
	a.is_true(player != null, "PlayerCharacter instantiates")
	if player != null:
		root.add_child(player)

	# 2. Wire minimal WorldInteractionController to validate prompt contracts & requirement checks
	var wi := WorldInteractionController.new()
	var inv := SurvivalInventory.new()
	var store := ChunkDeltaStore.new(4041994, WorldBlueprint.WORLD_SIZE)
	wi._inventory = inv
	wi._delta_store = store
	root.add_child(wi)

	var pickup_node := Node3D.new()
	pickup_node.set_meta("interact_type", "pickup")
	pickup_node.set_meta("loot_kind", "spark_plug")
	pickup_node.set_meta("pickup_id", "pk_unit_spark")
	pickup_node.set_meta("interact_label", "Spark Plug")
	var p_prompt: String = wi._format_interact_prompt(pickup_node, 1.8)
	a.is_true(p_prompt.contains("[E] Pick up"), "pickup prompt offers [E] Pick up")
	a.is_true(p_prompt.contains("1.8m"), "pickup prompt shows distance")

	var gen_node := Node3D.new()
	gen_node.set_meta("interact_type", "generator")
	gen_node.set_meta("site_id", 42)
	gen_node.set_meta("interact_label", "Diesel Generator")
	var g_missing: String = wi._format_interact_prompt(gen_node, 2.2)
	a.is_true(g_missing.contains("Needs 2L Diesel"), "generator prompt flags missing diesel")
	a.is_true(g_missing.contains("Needs Spark Plug"), "generator prompt flags missing spark plug")

	var breaker_node := Node3D.new()
	breaker_node.set_meta("interact_type", "relay_breaker")
	breaker_node.set_meta("site_id", 42)
	breaker_node.set_meta("interact_label", "Relay Breaker")
	a.is_true(wi._format_interact_prompt(breaker_node, 1.5).contains("No Power"), "relay breaker requires generator power first")

	# Supply resources & power generator -> verify breaker prompt updates to Power Ready
	var g_msg: String = inv.grant_pickup("diesel")
	var s_msg: String = inv.grant_pickup("spark_plug")
	a.is_true(g_msg != "" and s_msg != "", "grant_pickup accepts diesel and spark plug")
	a.is_true(wi._format_interact_prompt(gen_node, 2.2).contains("Fuel Ready"), "generator prompt recognizes ready fuel")
	store.service_site_generator(42, 5.0, true)
	a.is_true(wi._format_interact_prompt(breaker_node, 1.5).contains("Power Ready"), "breaker prompt transitions to Power Ready")
	store.activate_relay_tower(42, Vector3(0.0, 20.0, 0.0), "Relay_Test_42")
	a.is_true(wi._format_interact_prompt(breaker_node, 1.5).contains("Transmitting"), "breaker prompt transitions to Transmitting")

	# 3. Verify TitleMenu.tscn loads cleanly without instantiation crash
	var title_ps: PackedScene = ResourceLoader.load("res://scenes/TitleMenu.tscn") as PackedScene
	a.is_true(title_ps != null, "TitleMenu.tscn loads")

	pickup_node.free()
	gen_node.free()
	breaker_node.free()
	wi.free()
	if player != null:
		player.free()
	a.finish(self)
