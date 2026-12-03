class_name SurvivalInventory
extends RefCounted

signal vitals_changed()
signal item_feedback(message: String)
signal item_action_sfx(sfx_tag: String, success: bool)
signal equipped_changed(item_id: String, slot_idx: int)
signal hotbar_changed()

enum ToolSlot {
	FLASHLIGHT,
	COMPASS,
	ROAD_FLARE,
	CASSETTE_RADIO,
	UTILITY_KNIFE,
	MECHANIC_TOOLS,
}

const BASE_COAT_CAP_KG: float = 6.0
const RUCKSACK_CAP_KG: float = 16.0
const DUFFEL_CAP_KG: float = 10.0

# Survival vitals (never shown as passive HUD bars during exploration — diegetic checks only)
var health: float = 100.0
var hunger: float = 92.0        # 0..100
var thirst: float = 88.0        # 0..100
var energy: float = 94.0        # 0..100
var warmth: float = 86.0        # 0..100
var hours_awake: float = 2.0    # >= 20h triggers visual blur / tunnel hallucinations

# Clothing / wetness baseline (expanded in Phase 4)
var clothing_condition: float = 100.0
var wetness: float = 0.0

# Starting kit & dual-bag loadout
var has_rucksack: bool = true
var has_duffel: bool = true
var active_tool: int = ToolSlot.FLASHLIGHT

var rations: int = 7            # Vacuum-sealed meals / canned goods (1 week supply)
var clean_water_liters: float = 3.5
var raw_water_liters: float = 0.0
var medkits: int = 3
var batteries: int = 2
var flashlight_battery: float = 100.0 # Judged by beam warmth & flicker
var road_flares: int = 3
var diesel_liters: float = 0.0
var spark_plugs: int = 0

var has_compass: bool = false         # Scavenged from early camp / crash salvage
var has_utility_knife: bool = true
var has_mechanic_tools: bool = true
var has_radio: bool = true
var has_usgs_map: bool = true
var has_logbook: bool = true
var active_pencil_color: int = 0      # 0=Red, 1=Blue, 2=Yellow
var radio_freq_mhz: float = 148.42    # Portable cassette frequency
var radio_enabled: bool = false

# Quick-access slots (keys 1-4)
var quick_slots: Array[String] = ["flashlight", "knife", "ration", "water"]
var equipped_item_id: String = "flashlight"
var active_hotbar_slot: int = 0
var collected_documents: Array[String] = []

# World rucksack/duffel stash contents when dropped
var _rucksack_items: Dictionary = {}
var _duffel_items: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 19981024


func apply_cold_open_escape_time(seconds: float) -> void:
	# Quick escape leaves Forestry Unit-4 near peak health; slow hesitation causes glass/smoke cuts
	var penalty: float = clampf((seconds - 8.0) * 1.4, 0.0, 34.0)
	health = clampf(100.0 - penalty, 62.0, 100.0)
	vitals_changed.emit()


func get_max_carry_weight_kg() -> float:
	var cap: float = BASE_COAT_CAP_KG
	if has_rucksack:
		cap += RUCKSACK_CAP_KG
	if has_duffel:
		cap += DUFFEL_CAP_KG
	return cap


func get_total_weight_kg() -> float:
	var kg: float = (
		ItemRegistry.get_unit_weight("coat")
		+ ItemRegistry.get_unit_weight("flashlight")
		+ ItemRegistry.get_unit_weight("knife")
		+ ItemRegistry.get_unit_weight("radio")
		+ ItemRegistry.get_unit_weight("usgs_map")
		+ ItemRegistry.get_unit_weight("logbook")
	)
	if has_compass:
		kg += ItemRegistry.get_unit_weight("compass")
	if has_rucksack:
		kg += (
			ItemRegistry.get_unit_weight("rucksack")
			+ float(rations) * ItemRegistry.get_unit_weight("ration")
			+ (clean_water_liters + raw_water_liters) * ItemRegistry.get_unit_weight("canteen")
			+ float(medkits) * ItemRegistry.get_unit_weight("medkit")
			+ float(batteries) * ItemRegistry.get_unit_weight("battery")
			+ diesel_liters * ItemRegistry.get_unit_weight("diesel")
		)
	else:
		# Pocketed essentials when rucksack is set down
		kg += float(rations) * ItemRegistry.get_unit_weight("ration") + float(batteries) * ItemRegistry.get_unit_weight("battery")
	if has_duffel:
		kg += (
			ItemRegistry.get_unit_weight("duffel")
			+ ItemRegistry.get_unit_weight("mechanic_tools")
			+ float(road_flares) * ItemRegistry.get_unit_weight("flare")
			+ float(spark_plugs) * ItemRegistry.get_unit_weight("spark_plug")
		)
	else:
		kg += float(road_flares) * ItemRegistry.get_unit_weight("flare")
	return kg


func is_overloaded() -> bool:
	return get_total_weight_kg() > get_max_carry_weight_kg() * 0.78


func is_one_handed_restricted() -> bool:
	# Carrying hand Duffel Bag limits Forestry Unit-4 to one-handed equipment
	return has_duffel


func get_move_speed_multiplier() -> float:
	var mult: float = 1.0
	var wt: float = get_total_weight_kg()
	if wt > 10.0:
		mult -= clampf((wt - 10.0) * 0.018, 0.0, 0.22)
	if has_duffel:
		mult -= 0.06
	if health < 45.0:
		mult -= 0.14
	if energy < 22.0 or hours_awake >= 20.0:
		mult -= 0.12
	return clampf(mult, 0.58, 1.08)


func get_exhaustion_level() -> float:
	var wake_ex: float = clampf((hours_awake - 19.5) / 5.5, 0.0, 1.0)
	var eng_ex: float = clampf((22.0 - energy) / 22.0, 0.0, 1.0)
	return maxf(wake_ex, eng_ex * 0.85)


func get_flashlight_beam_params(time_elapsed: float) -> Dictionary:
	if flashlight_battery <= 0.05:
		return {"on": false, "energy": 0.0, "color": Color(1.0, 0.55, 0.22)}
	var batt_norm: float = clampf(flashlight_battery / 100.0, 0.0, 1.0)
	var warm := Color(1.0, 0.68, 0.34)
	var cool := Color(0.95, 0.96, 1.0)
	var beam_col: Color = warm.lerp(cool, smoothstep(0.12, 0.58, batt_norm))
	var energy_val: float = lerpf(1.9, 4.0, sqrt(batt_norm))
	if batt_norm < 0.20:
		var flk: float = sin(time_elapsed * 29.0) * sin(time_elapsed * 11.7)
		if flk > 0.52:
			energy_val *= 0.28
	return {"on": true, "energy": energy_val, "color": beam_col}


func step_simulation(real_delta: float, clock_hours_delta: float, is_moving: bool, is_sprinting: bool, flashlight_on: bool, ambient_cold: float, near_lit_stove: bool) -> void:
	var move_mul: float = 2.1 if is_sprinting else (1.25 if is_moving else 1.0)
	var load_mul: float = 1.25 if (has_rucksack and has_duffel) else (1.1 if (has_rucksack or has_duffel) else 0.88)

	hunger = maxf(0.0, hunger - clock_hours_delta * 6.8 * move_mul * load_mul)
	thirst = maxf(0.0, thirst - clock_hours_delta * 10.5 * move_mul)
	hours_awake += clock_hours_delta
	energy = maxf(0.0, energy - clock_hours_delta * (4.4 * move_mul * load_mul))

	if near_lit_stove:
		warmth = minf(100.0, warmth + real_delta * 8.5)
		wetness = maxf(0.0, wetness - real_delta * 4.0)
	else:
		var coat_insul: float = lerpf(0.68, 1.0, clampf(clothing_condition / 100.0, 0.0, 1.0)) * (1.0 - wetness * 0.003)
		warmth = clampf(warmth - clock_hours_delta * (ambient_cold / maxf(0.45, coat_insul)) * (1.8 if not is_moving else 0.9), 0.0, 100.0)

	if flashlight_on and flashlight_battery > 0.0:
		flashlight_battery = maxf(0.0, flashlight_battery - real_delta * 0.0062)

	if hunger <= 0.1 or thirst <= 0.1 or warmth <= 1.0:
		health = maxf(0.0, health - clock_hours_delta * 4.5)


func apply_fall_damage(impact_speed: float) -> float:
	if impact_speed < 9.5:
		return 0.0
	var dmg: float = clampf((impact_speed - 9.2) * 5.8, 3.0, 52.0)
	health = maxf(0.0, health - dmg)
	vitals_changed.emit()
	item_feedback.emit("Hard landing! (-%.0f HP)" % dmg)
	return dmg


func _emit_result(ok: bool, msg: String, sfx_tag: String) -> bool:
	if msg != "":
		item_feedback.emit(msg)
	if sfx_tag != "":
		item_action_sfx.emit(sfx_tag, ok)
	if ok:
		vitals_changed.emit()
	return ok


func eat_ration() -> bool:
	if rations <= 0:
		return _emit_result(false, "No field rations left.", ItemRegistry.get_sfx("ration", "fail"))
	if hunger >= 98.0:
		return _emit_result(false, "Not hungry right now.", ItemRegistry.get_sfx("ration", "fail"))
	rations -= 1
	hunger = minf(100.0, hunger + 44.0)
	energy = minf(100.0, energy + 8.0)
	return _emit_result(true, "Consumed sealed field ration (%d left)." % rations, ItemRegistry.get_sfx("ration", "use"))


func drink_water() -> bool:
	if clean_water_liters < 0.25:
		if raw_water_liters >= 0.25:
			return _emit_result(false, "Only untreated creek water left — boil at a stove first.", ItemRegistry.get_sfx("canteen", "fail"))
		return _emit_result(false, "Canteen is empty — refill at a creek.", ItemRegistry.get_sfx("canteen", "fail"))
	if thirst >= 98.0:
		return _emit_result(false, "Already hydrated.", ItemRegistry.get_sfx("canteen", "fail"))
	clean_water_liters = maxf(0.0, clean_water_liters - 0.5)
	thirst = minf(100.0, thirst + 48.0)
	return _emit_result(true, "Drank 0.5L clean water (%.1fL left)." % clean_water_liters, ItemRegistry.get_sfx("canteen", "use"))


func refill_raw_creek_water() -> bool:
	if clean_water_liters + raw_water_liters >= 4.95:
		return _emit_result(false, "Water canteen is already full (5.0L).", ItemRegistry.get_sfx("canteen", "fail"))
	var space: float = 5.0 - (clean_water_liters + raw_water_liters)
	var added: float = minf(2.0, space)
	raw_water_liters += added
	return _emit_result(true, "Collected %.1fL untreated creek water (boil at stove)." % added, ItemRegistry.get_sfx("canteen", "pickup"))


func boil_raw_water() -> bool:
	if raw_water_liters <= 0.05:
		return false
	var boiled: float = raw_water_liters
	clean_water_liters = minf(5.0, clean_water_liters + boiled)
	raw_water_liters = 0.0
	return _emit_result(true, "Boiled %.1fL creek water clean over stove." % boiled, ItemRegistry.get_sfx("canteen", "use"))


func use_medkit() -> bool:
	if medkits <= 0:
		return _emit_result(false, "No trauma medkits left.", ItemRegistry.get_sfx("medkit", "fail"))
	if health >= 99.0:
		return _emit_result(false, "Health is already full.", ItemRegistry.get_sfx("medkit", "fail"))
	medkits -= 1
	health = minf(100.0, health + 42.0)
	return _emit_result(true, "Applied trauma bandage & antiseptic (%d left)." % medkits, ItemRegistry.get_sfx("medkit", "use"))


func swap_battery() -> bool:
	if batteries <= 0:
		return _emit_result(false, "No spare 6V batteries carried.", ItemRegistry.get_sfx("battery", "fail"))
	if flashlight_battery >= 95.0:
		return _emit_result(false, "Flashlight battery is already full.", ItemRegistry.get_sfx("battery", "fail"))
	batteries -= 1
	flashlight_battery = 100.0
	return _emit_result(true, "Loaded fresh 6V D-cell battery (%d left)." % batteries, ItemRegistry.get_sfx("battery", "use"))


func consume_road_flare() -> bool:
	if road_flares <= 0:
		return _emit_result(false, "No road flares left.", ItemRegistry.get_sfx("flare", "fail"))
	road_flares -= 1
	return _emit_result(true, "", ItemRegistry.get_sfx("flare", "use"))


func rest_sleep(hours: float) -> void:
	hours_awake = 0.0
	energy = minf(100.0, energy + hours * 13.5)
	warmth = minf(100.0, warmth + 25.0)
	_emit_result(true, "Slept %.0f hours on cabin cot." % hours, "pickup")


func has_item_available(item_id: String) -> bool:
	match item_id:
		"flashlight": return true
		"ration": return rations > 0
		"water", "canteen": return (clean_water_liters + raw_water_liters) > 0.05
		"medkit": return medkits > 0
		"battery": return batteries > 0
		"flare": return road_flares > 0
		"compass": return has_compass
		"radio": return has_radio
		"knife": return has_utility_knife
		"tools", "mechanic_tools": return has_mechanic_tools
		"diesel": return diesel_liters > 0.1
		"usgs_map": return has_usgs_map
		"logbook": return has_logbook
	return false


func assign_hotbar_slot(slot_idx: int, item_id: String) -> bool:
	if slot_idx < 0 or slot_idx >= quick_slots.size() or item_id == "" or item_id in ["rucksack", "duffel"]:
		return false
	# Clear duplicates if item is already in another slot
	for i in range(quick_slots.size()):
		if i != slot_idx and quick_slots[i] == item_id:
			quick_slots[i] = ""
	quick_slots[slot_idx] = item_id
	hotbar_changed.emit()
	item_action_sfx.emit("compass_click", true)
	item_feedback.emit("Mapped %s to Hotbar [%d]." % [ItemRegistry.get_display_name(item_id), slot_idx + 1])
	return true


func equip_item(item_id: String, slot_idx: int = -1) -> bool:
	if item_id == "":
		equipped_item_id = ""
		active_hotbar_slot = -1
		equipped_changed.emit("", -1)
		return true
	if not has_item_available(item_id):
		_emit_result(false, "No %s available to equip." % ItemRegistry.get_display_name(item_id), "compass_click")
		return false
	equipped_item_id = item_id
	active_hotbar_slot = slot_idx
	equipped_changed.emit(equipped_item_id, active_hotbar_slot)
	item_action_sfx.emit(ItemRegistry.get_sfx(item_id, "pickup"), true)
	return true


func equip_hotbar_slot(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= quick_slots.size():
		return false
	var iid: String = quick_slots[slot_idx]
	if iid == "":
		_emit_result(false, "Hotbar [%d] is empty — map an item in [Tab] Inventory." % (slot_idx + 1), "compass_click")
		return false
	if active_hotbar_slot == slot_idx and equipped_item_id == iid:
		# Toggle holster
		return equip_item("", -1)
	return equip_item(iid, slot_idx)


func use_quick_slot(slot_idx: int) -> bool:
	return equip_hotbar_slot(slot_idx)


func examine_item(item_id: String) -> String:
	var base: String = ItemRegistry.get_examine_text(item_id)
	var wt: float = ItemRegistry.get_unit_weight(item_id)
	return "%s  [%.2f kg]" % [base, wt]


func can_accept_pickup(loot_kind: String, qty_override: float = -1.0) -> Dictionary:
	var norm_id: String = loot_kind
	var add_qty: float = qty_override
	match loot_kind:
		"compass":
			if has_compass:
				return {"ok": false, "reason": "Already carrying a Lensatic Compass."}
			return {"ok": true, "reason": ""}
		"medkit":
			add_qty = 1.0 if add_qty <= 0.0 else add_qty
			if float(medkits) + add_qty > ItemRegistry.get_max_qty("medkit"):
				return {"ok": false, "reason": "Medkit pouch full (max %.0f)." % ItemRegistry.get_max_qty("medkit")}
		"diesel":
			add_qty = 5.0 if add_qty <= 0.0 else add_qty
			if not has_rucksack:
				return {"ok": false, "reason": "Need Rucksack [G] to carry diesel cans."}
			if diesel_liters + add_qty > ItemRegistry.get_max_qty("diesel"):
				return {"ok": false, "reason": "Diesel capacity full (max %.0fL)." % ItemRegistry.get_max_qty("diesel")}
		"spark_plug":
			add_qty = 1.0 if add_qty <= 0.0 else add_qty
			if float(spark_plugs) + add_qty > ItemRegistry.get_max_qty("spark_plug"):
				return {"ok": false, "reason": "Spark plug pouch full."}
		"ration":
			add_qty = 2.0 if add_qty <= 0.0 else add_qty
			if float(rations) + add_qty > ItemRegistry.get_max_qty("ration"):
				return {"ok": false, "reason": "Ration compartment full."}
		"battery":
			add_qty = 1.0 if add_qty <= 0.0 else add_qty
			if float(batteries) + add_qty > ItemRegistry.get_max_qty("battery"):
				return {"ok": false, "reason": "Battery pouch full."}
		"flare":
			add_qty = 2.0 if add_qty <= 0.0 else add_qty
			if float(road_flares) + add_qty > ItemRegistry.get_max_qty("flare"):
				return {"ok": false, "reason": "Flare sleeve full."}

	var add_kg: float = ItemRegistry.get_unit_weight(norm_id) * maxf(1.0, add_qty)
	if get_total_weight_kg() + add_kg > get_max_carry_weight_kg() + 2.5:
		return {"ok": false, "reason": "Too heavy (%.1f / %.1f kg) — drop items or shoulder pack." % [get_total_weight_kg(), get_max_carry_weight_kg()]}
	return {"ok": true, "reason": ""}


func drop_item(item_id: String) -> Dictionary:
	match item_id:
		"ration":
			if rations <= 0:
				_emit_result(false, "No rations to drop.", ItemRegistry.get_sfx("ration", "fail"))
				return {}
			rations -= 1
			_emit_result(true, "Dropped 1 Field Ration.", "pickup")
			return {"item_id": "ration", "qty": 1.0}
		"medkit":
			if medkits <= 0:
				_emit_result(false, "No medkits to drop.", ItemRegistry.get_sfx("medkit", "fail"))
				return {}
			medkits -= 1
			_emit_result(true, "Dropped 1 Trauma Medkit.", "pickup")
			return {"item_id": "medkit", "qty": 1.0}
		"battery":
			if batteries <= 0:
				_emit_result(false, "No spare batteries to drop.", ItemRegistry.get_sfx("battery", "fail"))
				return {}
			batteries -= 1
			_emit_result(true, "Dropped 1 Spare 6V Battery.", "pickup")
			return {"item_id": "battery", "qty": 1.0}
		"flare":
			if road_flares <= 0:
				_emit_result(false, "No road flares to drop.", ItemRegistry.get_sfx("flare", "fail"))
				return {}
			road_flares -= 1
			_emit_result(true, "Dropped 1 Road Flare.", "pickup")
			return {"item_id": "flare", "qty": 1.0}
		"diesel":
			if diesel_liters < 1.0:
				_emit_result(false, "No diesel carried to drop.", ItemRegistry.get_sfx("diesel", "fail"))
				return {}
			var drop_l: float = minf(5.0, diesel_liters)
			diesel_liters = maxf(0.0, diesel_liters - drop_l)
			_emit_result(true, "Set down %.0fL Diesel Can." % drop_l, "pickup")
			return {"item_id": "diesel", "qty": drop_l}
		"spark_plug":
			if spark_plugs <= 0:
				_emit_result(false, "No spark plugs to drop.", ItemRegistry.get_sfx("spark_plug", "fail"))
				return {}
			spark_plugs -= 1
			_emit_result(true, "Dropped 1 Spare Spark Plug.", "pickup")
			return {"item_id": "spark_plug", "qty": 1.0}
	return {}


func drop_bag(kind: String) -> bool:
	if kind == "rucksack" and has_rucksack:
		has_rucksack = false
		_rucksack_items = {"rations": rations, "diesel": diesel_liters, "batteries": batteries}
		rations = mini(rations, 1)
		batteries = mini(batteries, 1)
		_rucksack_items["rations"] = int(_rucksack_items["rations"]) - rations
		_rucksack_items["batteries"] = int(_rucksack_items["batteries"]) - batteries
		diesel_liters = 0.0
		return _emit_result(true, "Set down Large Rucksack (%.1f kg lighter)." % (get_max_carry_weight_kg() * 0.25), "pickup")
	elif kind == "duffel" and has_duffel:
		has_duffel = false
		_duffel_items = {"flares": maxi(0, road_flares - 1), "spark_plugs": spark_plugs}
		road_flares = mini(road_flares, 1)
		spark_plugs = 0
		return _emit_result(true, "Set down Duffel Bag (hands free for USGS Map [M]).", "pickup")
	return false


func pickup_bag(kind: String) -> bool:
	if kind == "rucksack" and not has_rucksack:
		has_rucksack = true
		rations += int(_rucksack_items.get("rations", 0))
		batteries += int(_rucksack_items.get("batteries", 0))
		diesel_liters += float(_rucksack_items.get("diesel", 0.0))
		_rucksack_items.clear()
		return _emit_result(true, "Shouldered Large Rucksack.", "pickup")
	elif kind == "duffel" and not has_duffel:
		has_duffel = true
		road_flares += int(_duffel_items.get("flares", 0))
		spark_plugs += int(_duffel_items.get("spark_plugs", 0))
		_duffel_items.clear()
		return _emit_result(true, "Picked up Gear Duffel Bag.", "pickup")
	return false


func grant_pickup(loot_kind: String, qty_override: float = -1.0) -> String:
	var chk: Dictionary = can_accept_pickup(loot_kind, qty_override)
	if not bool(chk.get("ok", true)):
		_emit_result(false, String(chk.get("reason", "Cannot carry more.")), ItemRegistry.get_sfx(loot_kind, "fail"))
		return ""

	var msg: String = ""
	match loot_kind:
		"compass":
			has_compass = true
			msg = "Recovered Lensatic Compass! Press [B] to check bearing."
		"medkit":
			var q: int = 1 if qty_override <= 0.0 else int(qty_override)
			medkits += q
			msg = "Recovered %d Trauma Medkit%s." % [q, "s" if q > 1 else ""]
		"diesel":
			var qd: float = 5.0 if qty_override <= 0.0 else qty_override
			diesel_liters += qd
			msg = "Filled %.0fL Diesel Can (%.0fL total)." % [qd, diesel_liters]
		"spark_plug":
			var qp: int = 1 if qty_override <= 0.0 else int(qty_override)
			spark_plugs += qp
			msg = "Found %d Spare Spark Plug%s." % [qp, "s" if qp > 1 else ""]
		"ration":
			var qr: int = 2 if qty_override <= 0.0 else int(qty_override)
			rations += qr
			msg = "Salvaged %d Field Ration%s." % [qr, "s" if qr > 1 else ""]
		"battery":
			var qb: int = 1 if qty_override <= 0.0 else int(qty_override)
			batteries += qb
			msg = "Found %d Heavy 6V Flashlight Cell%s." % [qb, "s" if qb > 1 else ""]
		"flare":
			var qf: int = 2 if qty_override <= 0.0 else int(qty_override)
			road_flares += qf
			msg = "Recovered %d Magnesium Road Flare%s." % [qf, "s" if qf > 1 else ""]

	if msg != "":
		vitals_changed.emit()
		item_action_sfx.emit(ItemRegistry.get_sfx(loot_kind, "pickup"), true)
	return msg
