class_name UIInventoryView
extends RefCounted

# Composes the inventory screen: objectives, gear, 4x4 grid, quick-slot cross, campcraft, inspector, and medical panel.

signal open_radio_requested()
signal close_sheet_requested()
signal toggle_compass_requested()

var root: Control
var obj_title_lbl: Label
var obj_sub_lbl: Label
var load_lbl: Label
var selected_item_id: String = "flashlight"
var inspected_item_id: String = "flashlight"

var grid := UIInventoryGrid.new()
var equipment := UIEquipmentPanel.new()
var camp := UICampPanel.new()
var inspector := UIItemInspector.new()
var medical := UIMedicalPanel.new()

var _inventory: SurvivalInventory
var _player: ThirdPersonPlayer
var _clock: WorldClockWeather
var _delta_store: ChunkDeltaStore
var _confirm_cb: Callable
var _feedback_cb: Callable
var _sfx_cb: Callable
var _icon_cb: Callable
var _req_thumb_cb: Callable
var _compass_open_cb: Callable


func build(
	sheets_safe_frame: Control,
	inventory: SurvivalInventory,
	player: ThirdPersonPlayer,
	clock: WorldClockWeather,
	delta_store: ChunkDeltaStore,
	callbacks: Dictionary
) -> void:
	_inventory = inventory
	_player = player
	_clock = clock
	_delta_store = delta_store
	_confirm_cb = callbacks.get("confirm", Callable())
	_feedback_cb = callbacks.get("feedback", Callable())
	_sfx_cb = callbacks.get("sfx", Callable())
	_icon_cb = callbacks.get("icon", Callable())
	_req_thumb_cb = callbacks.get("req_thumb", Callable())
	_compass_open_cb = callbacks.get("compass_open", Callable())

	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	sheets_safe_frame.add_child(root)

	var left_vb := VBoxContainer.new()
	left_vb.anchor_left = 0.015
	left_vb.anchor_right = 0.295
	left_vb.anchor_top = 0.115
	left_vb.anchor_bottom = 0.305
	left_vb.add_theme_constant_override("separation", 4)
	root.add_child(left_vb)

	obj_title_lbl = Label.new()
	obj_title_lbl.text = "> Escape the Detour Valley"
	obj_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(obj_title_lbl, DetourUITheme.FONT_MONO_BOLD, 14, DetourUITheme.C_BONE)
	left_vb.add_child(obj_title_lbl)

	obj_sub_lbl = Label.new()
	obj_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(obj_sub_lbl, DetourUITheme.FONT_MONO, 12, DetourUITheme.C_SILVER)
	left_vb.add_child(obj_sub_lbl)

	left_vb.add_child(DetourUITheme.make_hairline(220.0, Color(0.55, 0.58, 0.62, 0.28)))

	load_lbl = Label.new()
	load_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(load_lbl, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_DIM)
	left_vb.add_child(load_lbl)

	var inv_getter := func() -> SurvivalInventory: return _inventory
	equipment.build(root, inv_getter)
	grid.build(root)
	camp.build(root, inv_getter)
	inspector.build(root)
	medical.build_med_controls(inspector.desc_box)
	medical.build_ecg_section(root)

	var foot_hb := HBoxContainer.new()
	foot_hb.anchor_left = 0.705
	foot_hb.anchor_right = 0.985
	foot_hb.anchor_top = 0.865
	foot_hb.anchor_bottom = 0.930
	foot_hb.alignment = BoxContainer.ALIGNMENT_END
	foot_hb.add_theme_constant_override("separation", 18)
	root.add_child(foot_hb)
	foot_hb.add_child(DetourUITheme.make_key_prompt("mouse_left_outline", "Use / Toggle", 22.0, DetourUITheme.C_BONE, 13))
	foot_hb.add_child(DetourUITheme.make_action_prompt("toggle_inventory", "Close", 22.0, DetourUITheme.C_SILVER, 13))

	_connect_signals()


func _connect_signals() -> void:
	grid.item_selected.connect(func(iid: String):
		if selected_item_id != iid or inspected_item_id != iid:
			selected_item_id = iid
			inspected_item_id = iid
			refresh()
	)
	grid.item_activated.connect(func(iid: String):
		inspected_item_id = iid
		if selected_item_id == iid:
			trigger_item_action(iid)
		else:
			selected_item_id = iid
			refresh()
	)
	grid.hotbar_assign_requested.connect(func(q_idx: int):
		if _inventory != null:
			_inventory.assign_hotbar_slot(q_idx, selected_item_id)
	)
	equipment.gear_hovered.connect(update_description)
	equipment.gear_swap_requested.connect(func(slot_name: String):
		if _inventory != null:
			_inventory.cycle_gear_slot(slot_name)
			refresh()
	)
	equipment.repair_requested.connect(request_repair_most_worn)
	camp.action_requested.connect(request_camp_action)
	camp.item_hovered.connect(update_description)
	inspector.equip_requested.connect(func():
		if _inventory != null:
			_inventory.equip_item(selected_item_id, _inventory.quick_slots.find(selected_item_id))
	)
	inspector.slot_assign_requested.connect(func(s_idx: int):
		if _inventory != null:
			_inventory.assign_hotbar_slot(s_idx, selected_item_id)
	)
	inspector.drop_requested.connect(func(): request_drop_item(selected_item_id))
	medical.med_requested.connect(request_med_action)
	medical.item_hovered.connect(update_description)


func apply_styles() -> void:
	equipment.apply_style()
	camp.apply_style()
	inspector.apply_style()


func refresh() -> void:
	if _inventory == null or root == null:
		return
	var tow_cnt: int = _delta_store.get_activated_tower_count() if _delta_store != null else 0
	var pwr_cnt: int = 0
	if _delta_store != null:
		for st in _delta_store.powered_sites.values():
			if bool(st.get("active", false)):
				pwr_cnt += 1
	obj_sub_lbl.text = "RF Relays Online: %d / 3\nPowered Shelters: %d\nRoute: Dispatch -> HF-01 (North)" % [tow_cnt, pwr_cnt]
	var inp_svc := InputRebindService.get_service()
	load_lbl.text = "Carry Load: %.1f / %.0f kg%s · [%s-%s] Quick · [%s] Drop\n%s" % [
		_inventory.get_total_weight_kg(),
		_inventory.get_max_carry_weight_kg(),
		" (HEAVY)" if _inventory.is_overloaded() else "",
		inp_svc.get_action_key_label("quick_slot_1"),
		inp_svc.get_action_key_label("quick_slot_4"),
		inp_svc.get_action_key_label("ui_drop_item"),
		"One-Handed (Duffel)" if _inventory.is_one_handed_restricted() else "Hands Free (Map Ready)"
	]
	var c_open: bool = bool(_compass_open_cb.call()) if _compass_open_cb.is_valid() else false
	grid.refresh(_inventory, _player, selected_item_id, c_open, _icon_cb)
	inspector.refresh_action_bar(_inventory, selected_item_id)
	equipment.refresh(_inventory)
	camp.refresh(_inventory)
	update_description(inspected_item_id)
	medical.refresh(_inventory)


func update_description(iid: String) -> void:
	if iid == "":
		return
	inspected_item_id = iid
	var c_open: bool = bool(_compass_open_cb.call()) if _compass_open_cb.is_valid() else false
	inspector.update_item(_inventory, iid, c_open, _icon_cb, _req_thumb_cb)


func on_thumbnail_ready(iid: String, tex: Texture2D) -> void:
	if inspected_item_id == iid and inspector.thumb_rect != null:
		inspector.thumb_rect.texture = tex
	refresh()


func trigger_item_action(iid: String) -> void:
	if _inventory == null:
		return
	match iid:
		"flashlight":
			if _inventory.flashlight_battery < 85.0 and _inventory.batteries > 0:
				if _inventory.batteries == 1:
					_ask_confirm(
						"LOAD LAST 6V BATTERY?",
						"Halogen Torch is at %.0f%%. Consuming your final spare 6V Battery resets charge to 100%%." % _inventory.flashlight_battery,
						"LOAD BATTERY",
						func(): _inventory.swap_battery(); refresh()
					)
					return
				_inventory.swap_battery()
			elif _player != null:
				_player.flashlight_enabled = not _player.flashlight_enabled
				if _sfx_cb.is_valid():
					_sfx_cb.call("flashlight_click", -3.0)
		"ration":
			if _inventory.rations <= 0 or _inventory.hunger >= 98.0:
				_inventory.eat_ration()
			elif _inventory.rations == 1:
				_ask_confirm(
					"EAT FINAL RATION?",
					"This is your last Vacuum-Sealed Field Ration. Restore +44%% Hunger now?",
					"EAT RATION",
					func(): _inventory.eat_ration(); refresh()
				)
				return
			else:
				_inventory.eat_ration()
		"water":
			_inventory.drink_water()
		"medkit":
			if _inventory.medkits <= 0 or (_inventory.health >= 98.0 and _inventory.bleeding_severity <= 0.5 and _inventory.sprain_hours <= 0.05):
				_inventory.use_medkit()
			else:
				_ask_confirm(
					"USE EMERGENCY MEDKIT?",
					"Trauma Medkits are scarce (%d remaining). Consume 1 Medkit to restore wounds & +45%% Condition?" % _inventory.medkits,
					"USE MEDKIT",
					func(): _inventory.use_medkit(); refresh()
				)
				return
		"repair_kit":
			request_repair_most_worn()
			return
		"battery":
			if _inventory.batteries <= 0 or _inventory.flashlight_battery >= 95.0:
				_inventory.swap_battery()
			elif _inventory.batteries == 1 or _inventory.flashlight_battery >= 75.0:
				_ask_confirm(
					"SWAP 6V BATTERY?",
					"Torch is at %.0f%% with %d spare 6V battery remaining. Consume 1 cell to top off to 100%%?" % [_inventory.flashlight_battery, _inventory.batteries],
					"SWAP BATTERY",
					func(): _inventory.swap_battery(); refresh()
				)
				return
			else:
				_inventory.swap_battery()
		"flare":
			if _inventory.road_flares <= 0:
				_inventory.consume_road_flare()
			elif _inventory.road_flares == 1 and _player != null:
				_ask_confirm(
					"STRIKE FINAL ROAD FLARE?",
					"This is your last Magnesium Road Flare. Igniting it will close your pack and throw it ahead.",
					"STRIKE FLARE",
					func():
						close_sheet_requested.emit()
						var wic := _player.get_parent().get_node_or_null("WorldInteractionController")
						if wic != null and wic.has_method("throw_road_flare"):
							wic.throw_road_flare()
				)
				return
			elif _player != null:
				close_sheet_requested.emit()
				var wic := _player.get_parent().get_node_or_null("WorldInteractionController")
				if wic != null and wic.has_method("throw_road_flare"):
					wic.throw_road_flare()
				return
		"compass":
			toggle_compass_requested.emit()
		"radio":
			open_radio_requested.emit()
			return
		"knife":
			if _player != null:
				close_sheet_requested.emit()
				var wic := _player.get_parent().get_node_or_null("WorldInteractionController")
				if wic != null and wic.has_method("carve_tree_blaze"):
					wic.carve_tree_blaze()
				return
		"rucksack":
			if _inventory.has_rucksack:
				_ask_confirm(
					"SET DOWN EXPEDITION RUCKSACK?",
					"Drops your 65L Rucksack on the ground. Stored rations, fuel, and spare batteries stay inside the bag until picked back up.",
					"SET DOWN PACK",
					func(): _perform_toggle_bag("rucksack")
				)
				return
			_perform_toggle_bag("rucksack")
		"duffel":
			if _inventory.has_duffel:
				_ask_confirm(
					"SET DOWN GEAR DUFFEL?",
					"Drops your Duffel Bag on the ground, freeing both hands so you can unfold the USGS Map [M]. Extra flares and spark plugs stay in the bag.",
					"SET DOWN DUFFEL",
					func(): _perform_toggle_bag("duffel")
				)
				return
			_perform_toggle_bag("duffel")
		_:
			var spec := ItemRegistry.get_spec(iid)
			if not bool(spec.get("usable", true)) and _feedback_cb.is_valid():
				_feedback_cb.call(false, "%s is used contextually (%s)." % [ItemRegistry.get_display_name(iid), ItemRegistry.get_controls_text(iid)])
	refresh()


func _perform_toggle_bag(kind: String) -> void:
	if _player == null:
		return
	var wic := _player.get_parent().get_node_or_null("WorldInteractionController")
	if wic != null and wic.has_method("toggle_drop_bag"):
		var ok: bool = wic.toggle_drop_bag(kind)
		if not ok and _feedback_cb.is_valid():
			_feedback_cb.call(false, "Move closer to your dropped %s to pick it back up." % kind.capitalize())
	refresh()


func request_drop_item(iid: String) -> void:
	if _inventory == null or iid == "":
		return
	if iid == "rucksack" or iid == "duffel":
		trigger_item_action(iid)
		return
	var qty_ok: bool = true
	var q_desc: String = "1x"
	match iid:
		"ration": qty_ok = _inventory.rations > 0
		"medkit": qty_ok = _inventory.medkits > 0
		"battery": qty_ok = _inventory.batteries > 0
		"flare": qty_ok = _inventory.road_flares > 0
		"diesel":
			qty_ok = _inventory.diesel_liters >= 1.0
			q_desc = "%.0fL" % minf(5.0, _inventory.diesel_liters)
		"spark_plug": qty_ok = _inventory.spark_plugs > 0
		"repair_kit": qty_ok = _inventory.repair_kits > 0
		_:
			if _player != null:
				var wic_d := _player.get_parent().get_node_or_null("WorldInteractionController")
				if wic_d != null and wic_d.has_method("drop_inventory_item"):
					wic_d.drop_inventory_item(iid)
			refresh()
			return
	if not qty_ok:
		if _feedback_cb.is_valid():
			_feedback_cb.call(false, "None carried to drop.")
		return
	_ask_confirm(
		"DROP %s?" % ItemRegistry.get_display_name(iid).to_upper(),
		"Leave %s %s on the ground here? You can recover it if you return to this spot." % [q_desc, ItemRegistry.get_display_name(iid)],
		"DROP ITEM",
		func():
			if _player != null:
				var wic := _player.get_parent().get_node_or_null("WorldInteractionController")
				if wic != null and wic.has_method("drop_inventory_item"):
					wic.drop_inventory_item(iid)
			refresh()
	)


func request_repair_most_worn() -> void:
	if _inventory == null:
		return
	if _inventory.repair_kits <= 0:
		_inventory.repair_most_worn_gear()
		refresh()
		return
	var needs_repair: bool = false
	for sn in ItemRegistry.GEAR_SLOTS_ORDER:
		var gid: String = String(_inventory.equipped_gear.get(sn, ""))
		if gid != "" and _inventory.owned_gear.has(gid) and float(_inventory.owned_gear[gid].get("condition", 100.0)) < 98.0:
			needs_repair = true
			break
	if not needs_repair or _inventory.repair_kits != 1:
		_inventory.repair_most_worn_gear()
		refresh()
		return
	_ask_confirm(
		"USE LAST REPAIR KIT?",
		"Consumes your final Field Patch Kit to restore +35%% condition to your most worn garment.",
		"PATCH GEAR",
		func(): _inventory.repair_most_worn_gear(); refresh()
	)


func request_camp_action(ck: String) -> void:
	if _inventory == null:
		return
	match ck:
		"mre":
			trigger_item_action("ration")
			return
		"stew":
			_inventory.eat_canned_stew()
		"mix":
			_inventory.eat_trail_mix()
		"alpine":
			var needs_portable: bool = (not _inventory.near_heat_source_now) and _inventory.has_camp_stove and _inventory.stove_fuel_burns == 1
			if _inventory.alpine_meals > 0 and _inventory.clean_water_liters >= 0.35 and (needs_portable or _inventory.alpine_meals == 1):
				_ask_confirm(
					"COOK SCARCE ALPINE MEAL?",
					"Prepares Freeze-Dried Alpine Meal using 0.35L clean water%s." % (" and your final stove fuel burn" if needs_portable else ""),
					"COOK MEAL",
					func(): _inventory.cook_alpine_meal(false); refresh()
				)
				return
			_inventory.cook_alpine_meal(false)
		"raw":
			if _inventory.raw_water_liters >= 0.25:
				_ask_confirm(
					"DRINK UNTREATED CREEK WATER?",
					"High risk of Waterborne Illness (requires scarce Antibiotics). Boil, pump-filter, or drop a purification tablet if possible.",
					"DRINK RAW",
					func(): _inventory.drink_raw_water(); refresh()
				)
				return
			_inventory.drink_raw_water()
		"tabs":
			if _inventory.purification_tabs == 1 and _inventory.raw_water_liters > 0.05:
				_ask_confirm(
					"USE FINAL IODINE TABLET?",
					"Purifies up to 2.0L untreated water using your last Purification Tablet.",
					"PURIFY",
					func(): _inventory.purify_with_tabs(); refresh()
				)
				return
			_inventory.purify_with_tabs()
		"filter":
			_inventory.purify_with_filter()
		"stove":
			var has_snow: bool = (_clock != null and _clock.snow_cover >= 0.25)
			if _inventory.has_camp_stove and _inventory.stove_fuel_burns == 1:
				_ask_confirm(
					"USE FINAL STOVE FUEL BURN?",
					"Burns your last pressurized Isobutane charge to boil water, melt snow, or warm hands.",
					"LIGHT STOVE",
					func(): _inventory.use_camp_stove(has_snow); refresh()
				)
				return
			_inventory.use_camp_stove(has_snow)
		"bivvy2":
			_do_outdoor_rest(2.0)
		"bivvy6":
			_do_outdoor_rest(6.0)
	refresh()


func _do_outdoor_rest(hours: float) -> void:
	var cr: float = _clock.ambient_cold_rate if _clock != null else 1.6
	var pr: bool = _clock != null and _clock.weather in [WorldClockWeather.WeatherState.DRIZZLE, WorldClockWeather.WeatherState.HEAVY_RAIN, WorldClockWeather.WeatherState.SLEET, WorldClockWeather.WeatherState.WINTER_BLIZZARD]
	if _inventory.rest_outdoor_camp(hours, cr, pr) and _clock != null:
		_clock.time_of_day_sec = fmod(_clock.time_of_day_sec + hours * 3600.0, 86400.0)


func request_med_action(mk: String) -> void:
	if _inventory == null:
		return
	match mk:
		"bandage":
			if _inventory.bandages == 1 and (_inventory.bleeding_severity > 0.5 or _inventory.health < 98.0):
				_ask_confirm(
					"USE FINAL BANDAGE?",
					"Consumes your last Hemostatic Field Bandage.",
					"APPLY BANDAGE",
					func(): _inventory.use_bandage(); refresh()
				)
				return
			_inventory.use_bandage()
		"splint":
			_inventory.use_splint()
		"antibiotics":
			if _inventory.antibiotics == 1 and _inventory.waterborne_illness_hours > 0.05:
				_ask_confirm(
					"TAKE FINAL ANTIBIOTICS?",
					"Consumes your final Antibiotics & Charcoal dose to cure Waterborne Illness.",
					"TAKE DOSE",
					func(): _inventory.use_antibiotics(); refresh()
				)
				return
			_inventory.use_antibiotics()
		"electrolytes":
			_inventory.use_electrolytes()
		"hand_warmer":
			_inventory.use_hand_warmer()
	refresh()


func _ask_confirm(title: String, body: String, confirm_label: String, on_confirm: Callable) -> void:
	if _confirm_cb.is_valid():
		_confirm_cb.call(title, body, confirm_label, on_confirm)
	elif on_confirm.is_valid():
		on_confirm.call()


func get_focus_refs() -> Dictionary:
	return {
		"grid_slots": grid.grid_slots,
		"eq_btn": inspector.eq_btn,
		"drop_btn": inspector.drop_btn,
		"hotbar_assign_btns": inspector.hotbar_assign_btns,
		"med_btns": medical.med_btns,
		"gear_slot_btns": equipment.slot_btns,
		"gear_repair_btn": equipment.repair_btn,
		"quick_nodes": grid.quick_nodes,
		"camp_btns": camp.btns,
	}
