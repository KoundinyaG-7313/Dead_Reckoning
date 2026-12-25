extends SceneTree

const Assert = preload("res://tests/test_assert.gd")


func _initialize() -> void:
	var a := Assert.new("test_inventory")
	var inv := SurvivalInventory.new()

	var initial_rations: int = inv.rations
	var initial_medkits: int = inv.medkits
	a.is_true(inv.get_max_carry_weight_kg() > 0.0, "positive max carry capacity")
	a.is_true(inv.get_total_weight_kg() > 0.0, "starting kit has positive weight")
	a.is_true(not inv.has_compass, "starting kit does not own compass")

	# Verify SFX tags never emit compass_click on unrelated items or failed actions
	var seen_sfx: Array[String] = []
	inv.item_action_sfx.connect(func(tag: String, _ok: bool): seen_sfx.append(tag))
	for iid in ItemRegistry.get_all_ids():
		a.is_true(ItemRegistry.get_sfx(iid, "fail") != "compass_click", "fail sfx not compass_click for " + iid)
		if iid != "compass":
			a.is_true(ItemRegistry.get_sfx(iid, "pickup") != "compass_click", "pickup sfx not compass_click for " + iid)
			a.is_true(ItemRegistry.get_sfx(iid, "use") != "compass_click", "use sfx not compass_click for " + iid)
	inv.assign_hotbar_slot(0, "flashlight")
	inv.equip_item("compass", -1)
	inv.use_quick_slot(3)
	inv.rest_outdoor_camp(2.0)
	inv.swap_radio_battery()
	inv.repair_most_worn_gear()
	inv.cycle_gear_slot("accessory")
	a.is_true(not seen_sfx.has("compass_click"), "unowned compass and unrelated actions never emit compass_click")
	seen_sfx.clear()

	# Pickup quantities and bounds
	var msg: String = inv.grant_pickup("ration", 2.0)
	a.is_true(msg != "", "ration pickup returns message")
	a.eq(inv.rations, initial_rations + 2, "ration count increments by 2")

	inv.grant_pickup("medkit", 1.0)
	a.eq(inv.medkits, initial_medkits + 1, "medkit count increments by 1")

	inv.grant_pickup("diesel", 5.0)
	a.near(inv.diesel_liters, 5.0, 0.001, "diesel pickup adds 5L")

	inv.grant_pickup("spark_plug", 2.0)
	a.eq(inv.spark_plugs, 2, "spark plugs added")

	inv.grant_pickup("compass", 1.0)
	a.is_true(inv.has_compass, "compass pickup flags has_compass")

	# Typed snapshot validation & serialization round-trip preserving quantities/metadata
	inv.health = 73.5
	inv.warmth = 61.0
	inv.radio_freq_mhz = 148.45
	inv.radio_battery = 54.0
	inv.bleeding_severity = 18.0
	inv.collected_documents.append("doc_km0_workorder")

	var snap: InventorySnapshot = inv.export_snapshot()
	a.is_true(snap.is_valid(), "exported InventorySnapshot is valid")
	a.near(snap.health, 73.5, 0.01, "snapshot preserves health")
	a.near(snap.radio_freq_mhz, 148.45, 0.001, "snapshot preserves radio freq")

	var raw_dict: Dictionary = inv.export_save_dict()
	var inv2 := SurvivalInventory.new()
	inv2.apply_save_dict(raw_dict)
	a.near(inv2.health, 73.5, 0.01, "apply_save_dict preserves health")
	a.near(inv2.warmth, 61.0, 0.01, "apply_save_dict preserves warmth")
	a.eq(inv2.rations, initial_rations + 2, "apply_save_dict preserves rations")
	a.eq(inv2.spark_plugs, 2, "apply_save_dict preserves spark plugs")
	a.near(inv2.diesel_liters, 5.0, 0.001, "apply_save_dict preserves diesel")
	a.is_true(inv2.has_compass, "apply_save_dict preserves compass")
	a.is_true(inv2.collected_documents.has("doc_km0_workorder"), "apply_save_dict preserves collected documents")
	a.near(inv2.bleeding_severity, 18.0, 0.01, "apply_save_dict preserves bleeding metadata")

	a.finish(self)
