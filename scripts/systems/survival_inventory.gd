class_name SurvivalInventory
extends RefCounted

signal vitals_changed()
signal item_feedback(message: String)
signal action_feedback(ok: bool, message: String)
signal item_action_sfx(sfx_tag: String, success: bool)
signal equipped_changed(item_id: String, slot_idx: int)
signal hotbar_changed()
signal clothing_changed()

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

# Clothing / wetness baseline (clothing & wetness baseline)
var clothing_condition: float = 100.0
var wetness: float = 0.0
var repair_kits: int = 1
var equipped_gear: Dictionary = {
	"head": "knit_beanie",
	"outer": "coat",
	"mid": "flannel_shirt",
	"pants": "field_trousers",
	"gloves": "work_gloves",
	"boots": "hiking_boots",
	"accessory": "",
}
# Maps owned gear item_id -> {"condition": 0..100, "wetness": 0..100}
var owned_gear: Dictionary = {}

# Starting kit & dual-bag loadout
var has_rucksack: bool = true
var has_duffel: bool = true
var active_tool: int = ToolSlot.FLASHLIGHT

var rations: int = 7            # Vacuum-sealed meals / canned goods (1 week supply)
var canned_stew: int = 2
var trail_mix: int = 3
var alpine_meals: int = 1
var purification_tabs: int = 4
var has_water_filter: bool = false
var water_filter_uses: int = 0
var has_camp_stove: bool = true
var stove_fuel_burns: int = 4
var has_bivvy_sack: bool = false
var has_sleeping_bag: bool = false
var comfort_bonus_hours: float = 0.0   # Earned by warm cabin rest; reduces energy/fatigue drain
var waterborne_illness_hours: float = 0.0
var near_heat_source_now: bool = false
var clean_water_liters: float = 3.5
var raw_water_liters: float = 0.0
var medkits: int = 2
var bandages: int = 3
var splints: int = 1
var antibiotics: int = 2
var electrolytes: int = 2
var hand_warmers: int = 2
var bleeding_severity: float = 0.0   # 0..100, drains HP until bandaged
var sprain_hours: float = 0.0        # >0 blocks sprint & slows movement
var hypothermia_stage: int = 0       # 0=None, 1=Chilled, 2=Hypothermia, 3=Severe
var painkiller_hours: float = 0.0    # Masks sprain penalty
var warmer_hours: float = 0.0        # Slows cold loss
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
var radio_battery: float = 100.0      # 0..100, drained when powered
var radio_volume: float = 0.72        # 0.0..1.0 (higher masks threat audio)
var radio_muted: bool = false
var has_portable_radio_box: bool = false

# Quick-access slots (keys 1-4)
var quick_slots: Array[String] = ["flashlight", "knife", "ration", "water"]
var equipped_item_id: String = "flashlight"
var active_hotbar_slot: int = 0
var collected_documents: Array[String] = []
var last_damage_source: String = ""

# World rucksack/duffel stash contents when dropped
var _rucksack_items: Dictionary = {}
var _duffel_items: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 19981024
	_init_starting_gear()


func _init_starting_gear() -> void:
	owned_gear.clear()
	var starter_ids: Array[String] = [
		"knit_beanie", "coat", "flannel_shirt", "field_trousers", "work_gloves", "hiking_boots",
		"storm_shell",
	]
	for gid in starter_ids:
		owned_gear[gid] = {"condition": 100.0, "wetness": 0.0}
	_sync_legacy_clothing_stats()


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
	var gear_kg: float = 0.0
	for slot_name in ItemRegistry.GEAR_SLOTS_ORDER:
		var gid: String = String(equipped_gear.get(slot_name, ""))
		if gid != "":
			gear_kg += ItemRegistry.get_unit_weight(gid) * 0.55
	var kg: float = (
		gear_kg
		+ float(repair_kits) * ItemRegistry.get_unit_weight("repair_kit")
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
			+ float(canned_stew) * ItemRegistry.get_unit_weight("canned_stew")
			+ float(trail_mix) * ItemRegistry.get_unit_weight("trail_mix")
			+ float(alpine_meals) * ItemRegistry.get_unit_weight("alpine_meal")
			+ float(purification_tabs) * ItemRegistry.get_unit_weight("purification_tabs")
			+ (ItemRegistry.get_unit_weight("water_filter") if has_water_filter else 0.0)
			+ (ItemRegistry.get_unit_weight("camp_stove") if has_camp_stove else 0.0)
			+ (ItemRegistry.get_unit_weight("bivvy_sack") if has_bivvy_sack else 0.0)
			+ (ItemRegistry.get_unit_weight("sleeping_bag") if has_sleeping_bag else 0.0)
			+ ceil(float(stove_fuel_burns) / 4.0) * ItemRegistry.get_unit_weight("stove_fuel")
			+ (clean_water_liters + raw_water_liters) * ItemRegistry.get_unit_weight("canteen")
			+ float(medkits) * ItemRegistry.get_unit_weight("medkit")
			+ float(bandages) * ItemRegistry.get_unit_weight("bandage")
			+ float(splints) * ItemRegistry.get_unit_weight("splint")
			+ float(antibiotics) * ItemRegistry.get_unit_weight("antibiotics")
			+ float(electrolytes) * ItemRegistry.get_unit_weight("electrolytes")
			+ float(hand_warmers) * ItemRegistry.get_unit_weight("hand_warmer")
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
	if sprain_hours > 0.05 and painkiller_hours <= 0.05:
		mult -= 0.22
	if hypothermia_stage >= 2:
		mult -= 0.14
	return clampf(mult, 0.45, 1.08)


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
		var flk_scale: float = GameSettingsService.get_service().torch_flicker_scale
		var flk: float = sin(time_elapsed * 29.0) * sin(time_elapsed * 11.7)
		if flk > 0.52:
			energy_val *= lerpf(1.0, 0.28, flk_scale)
	return {"on": true, "energy": energy_val, "color": beam_col}


func step_simulation(
	real_delta: float,
	clock_hours_delta: float,
	is_moving: bool,
	is_sprinting: bool,
	flashlight_on: bool,
	ambient_cold: float,
	near_lit_stove: bool,
	is_raining: bool = false,
	is_snowing: bool = false,
	wind_speed: float = 4.0,
	slope_deg: float = 0.0
) -> void:
	var move_mul: float = 2.1 if is_sprinting else (1.25 if is_moving else 1.0)
	var load_mul: float = 1.25 if (has_rucksack and has_duffel) else (1.1 if (has_rucksack or has_duffel) else 0.88)
	var gear_sum: Dictionary = get_clothing_summary()
	var traction: float = float(gear_sum.get("slope_traction", 1.0))
	var slope_fatigue: float = 1.0
	if is_moving and slope_deg > 12.0:
		slope_fatigue += clampf((slope_deg - 12.0) / 45.0, 0.0, 0.55) / maxf(1.0, traction)

	var tune := GameSettingsService.get_service()
	hunger = maxf(0.0, hunger - clock_hours_delta * 6.8 * move_mul * load_mul * slope_fatigue * tune.hunger_thirst_mult)
	thirst = maxf(0.0, thirst - clock_hours_delta * 10.5 * move_mul * slope_fatigue * tune.hunger_thirst_mult)
	hours_awake += clock_hours_delta
	var comfort_mul: float = 0.72 if comfort_bonus_hours > 0.05 else 1.0
	if comfort_bonus_hours > 0.0:
		comfort_bonus_hours = maxf(0.0, comfort_bonus_hours - clock_hours_delta)
	energy = maxf(0.0, energy - clock_hours_delta * (3.8 * move_mul * load_mul * slope_fatigue * comfort_mul))

	var has_gaiters: bool = String(equipped_gear.get("accessory", "")) == "snow_gaiters"
	var precip_rate: float = 7.5 if is_raining else (4.2 if is_snowing else 0.0)
	for slot_name in ItemRegistry.GEAR_SLOTS_ORDER:
		var gid: String = String(equipped_gear.get(slot_name, ""))
		if gid == "" or not owned_gear.has(gid):
			continue
		var st: Dictionary = owned_gear[gid]
		var gs: Dictionary = ItemRegistry.get_gear_spec(gid)
		var wp: float = float(gs.get("waterproof", 0.3))
		var cond: float = float(st.get("condition", 100.0))
		var wet: float = float(st.get("wetness", 0.0))
		if near_lit_stove:
			wet = maxf(0.0, wet - real_delta * 5.2)
		elif precip_rate > 0.0:
			var eff_wp: float = wp * lerpf(0.55, 1.0, cond / 100.0)
			var gain: float = precip_rate * (1.0 - clampf(eff_wp, 0.0, 0.96)) * clock_hours_delta * 3.8
			if has_gaiters and (slot_name == "boots" or slot_name == "pants"):
				gain *= 0.55
			wet = minf(100.0, wet + gain)
		else:
			var dry_rate: float = (1.6 + clampf(wind_speed * 0.12, 0.0, 1.4)) * clock_hours_delta * 4.5
			wet = maxf(0.0, wet - dry_rate)
		var wear_rate: float = 0.14 if is_sprinting else (0.06 if is_moving else 0.015)
		if slot_name == "boots" or slot_name == "accessory":
			wear_rate *= (1.35 + clampf(slope_deg / 40.0, 0.0, 0.8))
		if wet > 60.0:
			wear_rate *= 1.35
		cond = maxf(5.0, cond - clock_hours_delta * wear_rate)
		st["condition"] = cond
		st["wetness"] = wet
		owned_gear[gid] = st

	_sync_legacy_clothing_stats()
	gear_sum = get_clothing_summary()

	near_heat_source_now = near_lit_stove
	if bleeding_severity > 0.0:
		health = maxf(0.0, health - real_delta * (0.28 + bleeding_severity * 0.008))
	if sprain_hours > 0.0:
		sprain_hours = maxf(0.0, sprain_hours - clock_hours_delta * (1.8 if not is_moving else 0.45))
	if painkiller_hours > 0.0:
		painkiller_hours = maxf(0.0, painkiller_hours - clock_hours_delta)
	if warmer_hours > 0.0:
		warmer_hours = maxf(0.0, warmer_hours - clock_hours_delta)
		warmth = minf(100.0, warmth + real_delta * 0.45)
	if warmth < 10.0:
		hypothermia_stage = 3
	elif warmth < 24.0:
		hypothermia_stage = 2
	elif warmth < 38.0:
		hypothermia_stage = 1
	else:
		hypothermia_stage = 0
	if hypothermia_stage >= 2:
		energy = maxf(0.0, energy - clock_hours_delta * 6.5)
		if hypothermia_stage >= 3:
			health = maxf(0.0, health - clock_hours_delta * 5.2)
	if waterborne_illness_hours > 0.0:
		waterborne_illness_hours = maxf(0.0, waterborne_illness_hours - clock_hours_delta)
		thirst = maxf(0.0, thirst - clock_hours_delta * 7.5)
		energy = maxf(0.0, energy - clock_hours_delta * 5.0)
		health = maxf(0.0, health - clock_hours_delta * 1.4)

	if near_lit_stove:
		warmth = minf(100.0, warmth + real_delta * 8.5)
	else:
		var total_warmth_c: float = float(gear_sum.get("total_warmth_c", 14.0))
		var wind_block: float = float(gear_sum.get("windproof_pct", 50.0)) / 100.0
		var wind_chill: float = clampf(wind_speed / 12.0, 0.0, 1.4) * (1.0 - wind_block * 0.82)
		var eff_cold: float = ambient_cold + wind_chill * 1.15
		var protection_factor: float = clampf(total_warmth_c / 16.0, 0.38, 2.25)
		var move_heat: float = 0.78 if is_sprinting else (0.92 if is_moving else 1.65)
		var loss: float = clock_hours_delta * (eff_cold / protection_factor) * move_heat * tune.cold_drain_mult
		if total_warmth_c >= 24.0 and ambient_cold <= 1.8 and wetness < 25.0 and is_moving:
			warmth = minf(100.0, warmth + clock_hours_delta * 1.2)
		else:
			warmth = clampf(warmth - loss, 0.0, 100.0)

	if flashlight_on and flashlight_battery > 0.0:
		flashlight_battery = maxf(0.0, flashlight_battery - real_delta * 0.0062 * tune.battery_drain_mult)

	if hunger <= 0.1 or thirst <= 0.1 or warmth <= 1.0:
		health = maxf(0.0, health - clock_hours_delta * 4.5)


func apply_hazard_damage(hp_loss: float, add_bleed: float = 0.0, add_sprain_h: float = 0.0, source_label: String = "HAZARD") -> void:
	if hp_loss > 0.0:
		health = maxf(0.0, health - hp_loss)
		if source_label != "":
			last_damage_source = source_label
	if add_bleed > 0.0:
		bleeding_severity = minf(100.0, bleeding_severity + add_bleed)
	if add_sprain_h > 0.0:
		sprain_hours = maxf(sprain_hours, add_sprain_h)
	vitals_changed.emit()
	if source_label != "":
		action_feedback.emit(true, "%s — Injury sustained (check [Tab])." % source_label)


func swap_radio_battery() -> bool:
	if batteries <= 0:
		return _emit_result(false, "No spare 6V Battery in pack for the radio.", "compass_click")
	if radio_battery >= 92.0:
		return _emit_result(false, "Radio cell is already nearly full (%.0f%%)." % radio_battery, "compass_click")
	batteries -= 1
	radio_battery = 100.0
	vitals_changed.emit()
	return _emit_result(true, "Replaced radio battery cell — 100%% charge (%d spare left)." % batteries, "pickup")


func step_radio_battery(real_delta: float) -> void:
	if not radio_enabled or not has_radio:
		return
	var drain_mult: float = GameSettingsService.get_service().battery_drain_mult
	# Higher volume draws slightly more battery from the portable receiver
	var rate: float = (0.045 + radio_volume * 0.055) * drain_mult
	radio_battery = maxf(0.0, radio_battery - rate * real_delta)
	if radio_battery <= 0.05:
		radio_battery = 0.0
		radio_enabled = false
		action_feedback.emit(false, "Radio battery dead — swap a fresh cell inside [R].")
		vitals_changed.emit()


func apply_fall_damage(impact_speed: float) -> float:
	if impact_speed < 9.0:
		return 0.0
	var dmg: float = clampf((impact_speed - 8.8) * 5.6, 3.0, 52.0)
	health = maxf(0.0, health - dmg)
	var notes: Array[String] = ["-%.0f HP" % dmg]
	if impact_speed >= 9.6 and (is_overloaded() or _rng.randf() < 0.55):
		sprain_hours = maxf(sprain_hours, 4.5)
		notes.append("SPRAINED ANKLE")
	if impact_speed >= 11.2:
		bleeding_severity = minf(100.0, bleeding_severity + clampf((impact_speed - 10.5) * 14.0, 20.0, 75.0))
		notes.append("BLEEDING")
	vitals_changed.emit()
	item_feedback.emit("Hard landing! (%s)" % ", ".join(notes))
	return dmg


func _emit_result(ok: bool, msg: String, sfx_tag: String) -> bool:
	if msg != "":
		item_feedback.emit(msg)
		action_feedback.emit(ok, msg)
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


func eat_canned_stew(heated: bool = false) -> bool:
	if canned_stew <= 0:
		return _emit_result(false, "No Canned Stew remaining.", ItemRegistry.get_sfx("canned_stew", "fail"))
	canned_stew -= 1
	hunger = minf(100.0, hunger + 38.0)
	thirst = minf(100.0, thirst + 10.0)
	energy = minf(100.0, energy + 6.0)
	var is_warm: bool = heated or near_heat_source_now
	if is_warm:
		warmth = minf(100.0, warmth + 10.0)
		return _emit_result(true, "Ate hot Camp Stew (+38%% hunger, +10%% thirst, +10%% warmth).", ItemRegistry.get_sfx("canned_stew", "use"))
	return _emit_result(true, "Ate cold Camp Stew (+38%% hunger, +10%% thirst). (%d left)" % canned_stew, ItemRegistry.get_sfx("canned_stew", "use"))


func eat_trail_mix() -> bool:
	if trail_mix <= 0:
		return _emit_result(false, "No Pemmican & Trail Mix left.", ItemRegistry.get_sfx("trail_mix", "fail"))
	trail_mix -= 1
	hunger = minf(100.0, hunger + 22.0)
	energy = minf(100.0, energy + 16.0)
	thirst = maxf(0.0, thirst - 6.0)
	return _emit_result(true, "Ate Trail Mix (+22%% hunger, +16%% energy, -6%% thirst). (%d left)" % trail_mix, ItemRegistry.get_sfx("trail_mix", "use"))


func cook_alpine_meal(at_lit_stove: bool = false) -> bool:
	if alpine_meals <= 0:
		return _emit_result(false, "No Freeze-Dried Alpine Meals remaining.", ItemRegistry.get_sfx("alpine_meal", "fail"))
	if clean_water_liters < 0.35:
		return _emit_result(false, "Need 0.35L clean water to rehydrate Alpine Meal.", ItemRegistry.get_sfx("alpine_meal", "fail"))
	var use_portable: bool = false
	if not at_lit_stove and not near_heat_source_now:
		if has_camp_stove and stove_fuel_burns > 0:
			use_portable = true
		else:
			return _emit_result(false, "Needs boiling water - use a lit cabin stove or Pocket Camp Stove with fuel.", ItemRegistry.get_sfx("alpine_meal", "fail"))
	alpine_meals -= 1
	clean_water_liters = maxf(0.0, clean_water_liters - 0.35)
	if use_portable:
		stove_fuel_burns = max(0, stove_fuel_burns - 1)
	hunger = minf(100.0, hunger + 58.0)
	energy = minf(100.0, energy + 18.0)
	warmth = minf(100.0, warmth + 16.0)
	var src_str: String = "on Pocket Camp Stove" if use_portable else "at cabin stove"
	return _emit_result(true, "Cooked Alpine Meal %s (+58%% hunger, +18%% energy, +16%% warmth)." % src_str, ItemRegistry.get_sfx("alpine_meal", "use"))


func drink_water() -> bool:
	if clean_water_liters < 0.25:
		if raw_water_liters >= 0.25:
			return _emit_result(false, "Only untreated water left - boil, filter, use tabs, or Drink Raw in [Tab].", ItemRegistry.get_sfx("canteen", "fail"))
		return _emit_result(false, "Canteen empty - refill at any creek/river or melt snow with Camp Stove.", ItemRegistry.get_sfx("canteen", "fail"))
	if thirst >= 98.0:
		return _emit_result(false, "Already hydrated.", ItemRegistry.get_sfx("canteen", "fail"))
	clean_water_liters = maxf(0.0, clean_water_liters - 0.5)
	thirst = minf(100.0, thirst + 44.0)
	return _emit_result(true, "Drank 0.5L clean water (%.1fL clean left)." % clean_water_liters, ItemRegistry.get_sfx("canteen", "use"))


func drink_raw_water() -> bool:
	if raw_water_liters < 0.25:
		return _emit_result(false, "No untreated water in canteen.", ItemRegistry.get_sfx("canteen", "fail"))
	raw_water_liters = maxf(0.0, raw_water_liters - 0.5)
	thirst = minf(100.0, thirst + 32.0)
	if _rng.randf() < 0.42:
		waterborne_illness_hours = maxf(waterborne_illness_hours, 6.0)
		return _emit_result(true, "Drank untreated water - stomach cramps! Contracted Waterborne Illness.", ItemRegistry.get_sfx("canteen", "fail"))
	return _emit_result(true, "Drank 0.5L untreated water (risky - avoided illness this time).", ItemRegistry.get_sfx("canteen", "use"))


func purify_with_tabs() -> bool:
	if purification_tabs <= 0:
		return _emit_result(false, "No Iodine Purification Tablets remaining.", ItemRegistry.get_sfx("purification_tabs", "fail"))
	if raw_water_liters <= 0.05:
		return _emit_result(false, "No untreated water in canteen to purify.", ItemRegistry.get_sfx("purification_tabs", "fail"))
	purification_tabs -= 1
	var treated: float = minf(raw_water_liters, 2.0)
	raw_water_liters = maxf(0.0, raw_water_liters - treated)
	clean_water_liters = minf(5.0, clean_water_liters + treated)
	return _emit_result(true, "Purified %.1fL water with tablet (%d tabs left)." % [treated, purification_tabs], ItemRegistry.get_sfx("purification_tabs", "use"))


func purify_with_filter() -> bool:
	if not has_water_filter:
		return _emit_result(false, "No Backcountry Pump Filter in pack.", ItemRegistry.get_sfx("water_filter", "fail"))
	if water_filter_uses <= 0:
		return _emit_result(false, "Water Filter cartridge clogged - scavenge a fresh filter.", ItemRegistry.get_sfx("water_filter", "fail"))
	if raw_water_liters <= 0.05:
		return _emit_result(false, "No untreated water to pump-filter.", ItemRegistry.get_sfx("water_filter", "fail"))
	var treated: float = minf(raw_water_liters, 1.0)
	raw_water_liters = maxf(0.0, raw_water_liters - treated)
	clean_water_liters = minf(5.0, clean_water_liters + treated)
	water_filter_uses = max(0, water_filter_uses - 1)
	return _emit_result(true, "Pump-filtered %.1fL clean water (%dL cartridge life left)." % [treated, water_filter_uses], ItemRegistry.get_sfx("water_filter", "use"))


func use_camp_stove(snow_available: bool = false) -> bool:
	if not has_camp_stove:
		return _emit_result(false, "No Pocket Camp Stove in pack.", ItemRegistry.get_sfx("camp_stove", "fail"))
	if stove_fuel_burns <= 0:
		return _emit_result(false, "Camp Stove out of fuel - scavenge an Isobutane Fuel Canister.", ItemRegistry.get_sfx("camp_stove", "fail"))
	if raw_water_liters > 0.05:
		stove_fuel_burns -= 1
		var amt: float = raw_water_liters
		clean_water_liters = minf(5.0, clean_water_liters + amt)
		raw_water_liters = 0.0
		warmth = minf(100.0, warmth + 10.0)
		return _emit_result(true, "Boiled %.1fL water on Camp Stove (+10%% warmth, %d burns left)." % [amt, stove_fuel_burns], ItemRegistry.get_sfx("camp_stove", "use"))
	if snow_available and (clean_water_liters + raw_water_liters) < 4.9:
		stove_fuel_burns -= 1
		var space: float = maxf(0.0, 5.0 - clean_water_liters - raw_water_liters)
		var melted: float = minf(1.5, space)
		clean_water_liters += melted
		warmth = minf(100.0, warmth + 10.0)
		return _emit_result(true, "Melted & boiled %.1fL snow into clean water (%d burns left)." % [melted, stove_fuel_burns], ItemRegistry.get_sfx("camp_stove", "use"))
	if alpine_meals > 0 and clean_water_liters >= 0.35:
		return cook_alpine_meal(false)
	stove_fuel_burns -= 1
	warmth = minf(100.0, warmth + 18.0)
	wetness = maxf(0.0, wetness - 12.0)
	return _emit_result(true, "Warmed hands over Pocket Camp Stove (+18%% warmth, %d burns left)." % stove_fuel_burns, ItemRegistry.get_sfx("camp_stove", "use"))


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


func can_sprint() -> bool:
	if sprain_hours > 0.05 and painkiller_hours <= 0.05:
		return false
	if energy < 6.0 or hypothermia_stage >= 3:
		return false
	return true


func get_limp_intensity() -> float:
	if sprain_hours > 0.05 and painkiller_hours <= 0.05:
		return 1.0
	if health < 35.0:
		return 0.55
	return 0.0


func get_active_afflictions() -> Array[String]:
	var out: Array[String] = []
	if bleeding_severity > 0.5:
		out.append("BLEEDING (%.0f%%)" % bleeding_severity)
	if sprain_hours > 0.05:
		out.append("SPRAINED ANKLE (%.1fh)" % sprain_hours)
	if hypothermia_stage >= 2:
		out.append("SEVERE HYPOTHERMIA" if hypothermia_stage >= 3 else "HYPOTHERMIA")
	elif hypothermia_stage == 1:
		out.append("CHILLED")
	if waterborne_illness_hours > 0.05:
		out.append("WATERBORNE ILLNESS (%.1fh)" % waterborne_illness_hours)
	if painkiller_hours > 0.05:
		out.append("PAINKILLERS (%.1fh)" % painkiller_hours)
	if warmer_hours > 0.05:
		out.append("HAND WARMERS (%.1fh)" % warmer_hours)
	if comfort_bonus_hours > 0.05:
		out.append("WELL-RESTED (%.1fh)" % comfort_bonus_hours)
	return out


func use_bandage() -> bool:
	if bandages <= 0:
		return _emit_result(false, "No Hemostatic Field Bandages remaining.", ItemRegistry.get_sfx("bandage", "fail"))
	if bleeding_severity <= 0.5 and health >= 98.0:
		return _emit_result(false, "No active bleeding or wounds to bandage.", ItemRegistry.get_sfx("bandage", "fail"))
	bandages -= 1
	var stopped: bool = bleeding_severity > 0.5
	bleeding_severity = 0.0
	health = minf(100.0, health + 12.0)
	return _emit_result(true, "Applied Bandage - %s (+12%% HP, %d left)." % ["bleeding stopped" if stopped else "dressed wound", bandages], ItemRegistry.get_sfx("bandage", "use"))


func use_splint() -> bool:
	if splints <= 0:
		return _emit_result(false, "No SAM Ankle Splints remaining.", ItemRegistry.get_sfx("splint", "fail"))
	if sprain_hours <= 0.05:
		return _emit_result(false, "No sprained ankle to stabilize.", ItemRegistry.get_sfx("splint", "fail"))
	splints -= 1
	sprain_hours = 0.0
	return _emit_result(true, "Applied Ankle Splint - sprint & stability restored (%d left)." % splints, ItemRegistry.get_sfx("splint", "use"))


func use_antibiotics() -> bool:
	if antibiotics <= 0:
		return _emit_result(false, "No Antibiotics & Charcoal Tabs remaining.", ItemRegistry.get_sfx("antibiotics", "fail"))
	if waterborne_illness_hours <= 0.05:
		return _emit_result(false, "No active waterborne illness to treat.", ItemRegistry.get_sfx("antibiotics", "fail"))
	antibiotics -= 1
	waterborne_illness_hours = 0.0
	return _emit_result(true, "Took Antibiotics & Charcoal - Waterborne Illness cured (%d left)." % antibiotics, ItemRegistry.get_sfx("antibiotics", "use"))


func use_electrolytes() -> bool:
	if electrolytes <= 0:
		return _emit_result(false, "No Electrolytes & Painkillers remaining.", ItemRegistry.get_sfx("electrolytes", "fail"))
	electrolytes -= 1
	thirst = minf(100.0, thirst + 28.0)
	energy = minf(100.0, energy + 14.0)
	painkiller_hours = maxf(painkiller_hours, 2.0)
	return _emit_result(true, "Took Electrolytes & Painkillers (+28%% thirst, +14%% energy, 2h pain relief).", ItemRegistry.get_sfx("electrolytes", "use"))


func use_hand_warmer() -> bool:
	if hand_warmers <= 0:
		return _emit_result(false, "No Chemical Hand Warmers remaining.", ItemRegistry.get_sfx("hand_warmer", "fail"))
	hand_warmers -= 1
	warmth = minf(100.0, warmth + 28.0)
	warmer_hours = maxf(warmer_hours, 1.5)
	return _emit_result(true, "Cracked Chemical Hand Warmers (+28%% warmth, 1.5h thermal buffer).", ItemRegistry.get_sfx("hand_warmer", "use"))


func use_medkit() -> bool:
	if medkits <= 0:
		return _emit_result(false, "No Emergency Trauma Medkits remaining.", ItemRegistry.get_sfx("medkit", "fail"))
	if health >= 98.0 and bleeding_severity <= 0.5 and sprain_hours <= 0.05:
		return _emit_result(false, "No trauma requiring a full Medkit.", ItemRegistry.get_sfx("medkit", "fail"))
	medkits -= 1
	bleeding_severity = 0.0
	sprain_hours = 0.0
	health = minf(100.0, health + 45.0)
	return _emit_result(true, "Used Trauma Medkit - bleeding/sprain stabilized (+45%% HP, %d left)." % medkits, ItemRegistry.get_sfx("medkit", "use"))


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
	# Safe-shack cabin cot rest: high comfort, dries gear, heals wounds & grants Well-Rested buffer
	hours_awake = maxf(0.0, hours_awake - hours * 2.5)
	energy = minf(100.0, energy + hours * 18.5)
	health = minf(100.0, health + hours * 5.0)
	warmth = minf(100.0, warmth + hours * 16.0)
	hunger = maxf(0.0, hunger - hours * 3.2)
	thirst = maxf(0.0, thirst - hours * 4.5)
	sprain_hours = maxf(0.0, sprain_hours - hours * 1.4)
	comfort_bonus_hours = maxf(comfort_bonus_hours, minf(4.0, hours * 0.65))
	for slot_name in ItemRegistry.GEAR_SLOTS_ORDER:
		var gid: String = String(equipped_gear.get(slot_name, ""))
		if gid != "" and owned_gear.has(gid):
			owned_gear[gid]["wetness"] = maxf(0.0, float(owned_gear[gid].get("wetness", 0.0)) - hours * 18.0)
	_sync_legacy_clothing_stats()
	clothing_changed.emit()
	_emit_result(true, "Slept %.0fh on cabin cot - warm, dry & Well-Rested (%.1fh buffer)." % [hours, comfort_bonus_hours], "pickup")


func rest_outdoor_camp(hours: float, ambient_cold: float = 1.6, is_precip: bool = false) -> bool:
	if not has_sleeping_bag and not has_bivvy_sack:
		return _emit_result(false, "Need an Emergency Bivvy Sack or 4-Season Sleeping Bag to rest outdoors.", "compass_click")
	if bleeding_severity > 0.5:
		return _emit_result(false, "Stop active bleeding with a Bandage before attempting to sleep!", "compass_click")
	var using_bag: bool = has_sleeping_bag
	var gear_sum: Dictionary = get_clothing_summary()
	var total_warmth_c: float = float(gear_sum.get("total_warmth_c", 14.0))
	var bag_bonus: float = 16.0 if using_bag else 7.0
	var net_cold: float = maxf(0.0, (ambient_cold * (1.35 if is_precip else 1.0)) - ((total_warmth_c + bag_bonus) / 14.0))
	hours_awake = maxf(0.0, hours_awake - hours * (2.1 if using_bag else 1.55))
	energy = minf(100.0, energy + hours * (15.0 if using_bag else 10.5))
	health = minf(100.0, health + hours * (3.2 if using_bag else 1.2))
	hunger = maxf(0.0, hunger - hours * 3.8)
	thirst = maxf(0.0, thirst - hours * 5.0)
	sprain_hours = maxf(0.0, sprain_hours - hours * 0.9)
	if using_bag:
		warmth = clampf(warmth + hours * 4.0 - net_cold * hours * 5.0, 12.0, 96.0)
	else:
		warmth = clampf(warmth - net_cold * hours * 9.5, 8.0, 88.0)
	var gear_name: String = "4-Season Sleeping Bag" if using_bag else "Emergency Bivvy Sack"
	return _emit_result(true, "Rested %.0fh in %s (Energy %.0f%%, Warmth %.0f%%)." % [hours, gear_name, energy, warmth], "pickup")


func _sync_legacy_clothing_stats() -> void:
	var c_sum: float = 0.0
	var w_sum: float = 0.0
	var cnt: int = 0
	for slot_name in ["head", "outer", "mid", "pants", "gloves", "boots"]:
		var gid: String = String(equipped_gear.get(slot_name, ""))
		if gid != "" and owned_gear.has(gid):
			var st: Dictionary = owned_gear[gid]
			c_sum += float(st.get("condition", 100.0))
			w_sum += float(st.get("wetness", 0.0))
			cnt += 1
	if cnt > 0:
		clothing_condition = c_sum / float(cnt)
		wetness = w_sum / float(cnt)


func get_clothing_summary() -> Dictionary:
	var total_warmth: float = 0.0
	var wind_sum: float = 0.0
	var water_sum: float = 0.0
	var slot_weight_sum: float = 0.0
	var cond_sum: float = 0.0
	var wet_sum: float = 0.0
	var count_core: int = 0
	var traction: float = 1.0
	var max_climb: float = 46.0
	var slot_weights: Dictionary = {
		"head": 0.14, "outer": 0.30, "mid": 0.16,
		"pants": 0.18, "gloves": 0.10, "boots": 0.12, "accessory": 0.05,
	}
	for slot_name in ItemRegistry.GEAR_SLOTS_ORDER:
		var gid: String = String(equipped_gear.get(slot_name, ""))
		if gid == "" or not owned_gear.has(gid):
			continue
		var gs: Dictionary = ItemRegistry.get_gear_spec(gid)
		var st: Dictionary = owned_gear[gid]
		var cond: float = clampf(float(st.get("condition", 100.0)), 0.0, 100.0)
		var wet: float = clampf(float(st.get("wetness", 0.0)), 0.0, 100.0)
		var cond_mul: float = lerpf(0.45, 1.0, cond / 100.0)
		var wet_ret: float = float(gs.get("wet_warmth_retain", 0.55))
		var wet_mul: float = lerpf(1.0, wet_ret, wet / 100.0)
		total_warmth += float(gs.get("warmth_c", 0.0)) * cond_mul * wet_mul
		var sw: float = float(slot_weights.get(slot_name, 0.1))
		if slot_name != "accessory" or float(gs.get("waterproof", 0.0)) > 0.0:
			wind_sum += float(gs.get("windproof", 0.0)) * cond_mul * sw
			water_sum += float(gs.get("waterproof", 0.0)) * cond_mul * sw
			slot_weight_sum += sw
		if slot_name != "accessory":
			cond_sum += cond
			wet_sum += wet
			count_core += 1
		var tr: float = float(gs.get("slope_traction", 1.0))
		if tr > traction:
			traction = tr
		var mc: float = float(gs.get("max_climb_deg", 46.0))
		if mc > max_climb:
			max_climb = mc
	var avg_c: float = (cond_sum / float(count_core)) if count_core > 0 else 100.0
	var avg_w: float = (wet_sum / float(count_core)) if count_core > 0 else 0.0
	var wind_pct: float = (wind_sum / maxf(0.01, slot_weight_sum)) * 100.0
	var water_pct: float = (water_sum / maxf(0.01, slot_weight_sum)) * 100.0
	return {
		"total_warmth_c": total_warmth,
		"windproof_pct": clampf(wind_pct, 0.0, 100.0),
		"waterproof_pct": clampf(water_pct, 0.0, 100.0),
		"avg_condition": avg_c,
		"avg_wetness": avg_w,
		"slope_traction": traction,
		"max_climb_angle_deg": max_climb,
	}


func get_owned_gear_for_slot(slot_name: String) -> Array[String]:
	var out: Array[String] = []
	for gid in ItemRegistry.get_gear_ids_for_slot(slot_name):
		if owned_gear.has(gid):
			out.append(gid)
	return out


func equip_gear_item(item_id: String) -> bool:
	if item_id == "":
		return false
	if not ItemRegistry.is_clothing(item_id):
		return _emit_result(false, "Not wearable equipment.", "compass_click")
	if not owned_gear.has(item_id):
		return _emit_result(false, "You do not own %s." % ItemRegistry.get_display_name(item_id), "compass_click")
	var gs: Dictionary = ItemRegistry.get_gear_spec(item_id)
	var slot_name: String = String(gs.get("slot", ""))
	if slot_name == "":
		return false
	equipped_gear[slot_name] = item_id
	_sync_legacy_clothing_stats()
	clothing_changed.emit()
	return _emit_result(true, "Equipped %s (%s)." % [ItemRegistry.get_display_name(item_id), String(gs.get("tier", ""))], "pickup")


func cycle_gear_slot(slot_name: String) -> bool:
	var owned: Array[String] = get_owned_gear_for_slot(slot_name)
	if slot_name == "accessory":
		if owned.is_empty():
			return _emit_result(false, "No peak attachments scavenged yet (Gaiters / Crampons).", "compass_click")
		var cur_a: String = String(equipped_gear.get("accessory", ""))
		var opts: Array[String] = [""]
		opts.append_array(owned)
		var idx_a: int = opts.find(cur_a)
		var next_a: String = opts[(idx_a + 1) % opts.size()]
		equipped_gear["accessory"] = next_a
		_sync_legacy_clothing_stats()
		clothing_changed.emit()
		if next_a == "":
			return _emit_result(true, "Stowed peak attachment.", "pickup")
		return _emit_result(true, "Attached %s." % ItemRegistry.get_display_name(next_a), "pickup")
	if owned.size() <= 1:
		return _emit_result(false, "No spare %s gear in pack." % String(ItemRegistry.GEAR_SLOT_LABELS.get(slot_name, slot_name)), "compass_click")
	var cur: String = String(equipped_gear.get(slot_name, ""))
	var idx: int = owned.find(cur)
	var next_id: String = owned[(idx + 1) % owned.size()]
	return equip_gear_item(next_id)


func repair_gear_slot(slot_name: String) -> bool:
	if repair_kits <= 0:
		return _emit_result(false, "No Field Repair Kits remaining.", "compass_click")
	var gid: String = String(equipped_gear.get(slot_name, ""))
	if gid == "" or not owned_gear.has(gid):
		return _emit_result(false, "Nothing equipped in that slot.", "compass_click")
	var st: Dictionary = owned_gear[gid]
	var cond: float = float(st.get("condition", 100.0))
	if cond >= 98.0:
		return _emit_result(false, "%s is already in prime condition." % ItemRegistry.get_display_name(gid), "compass_click")
	repair_kits -= 1
	st["condition"] = minf(100.0, cond + 35.0)
	owned_gear[gid] = st
	_sync_legacy_clothing_stats()
	clothing_changed.emit()
	return _emit_result(true, "Patched %s (+35%% condition)." % ItemRegistry.get_display_name(gid), "pickup")


func repair_most_worn_gear() -> bool:
	var worst_slot: String = ""
	var worst_cond: float = 98.0
	for slot_name in ItemRegistry.GEAR_SLOTS_ORDER:
		var gid: String = String(equipped_gear.get(slot_name, ""))
		if gid == "" or not owned_gear.has(gid):
			continue
		var c: float = float(owned_gear[gid].get("condition", 100.0))
		if c < worst_cond:
			worst_cond = c
			worst_slot = slot_name
	if worst_slot == "":
		return _emit_result(false, "All equipped gear is already in good condition.", "compass_click")
	return repair_gear_slot(worst_slot)


func grant_gear(item_id: String, condition: float = 92.0) -> String:
	if not ItemRegistry.is_clothing(item_id):
		return ""
	var gs: Dictionary = ItemRegistry.get_gear_spec(item_id)
	var dname: String = ItemRegistry.get_display_name(item_id)
	if owned_gear.has(item_id):
		var cur_c: float = float(owned_gear[item_id].get("condition", 100.0))
		if condition > cur_c:
			owned_gear[item_id]["condition"] = condition
			_sync_legacy_clothing_stats()
			clothing_changed.emit()
			return "Replaced %s with better condition (%.0f%%)" % [dname, condition]
		return "Already own %s" % dname
	owned_gear[item_id] = {"condition": clampf(condition, 30.0, 100.0), "wetness": 0.0}
	var slot_name: String = String(gs.get("slot", ""))
	var cur_eq: String = String(equipped_gear.get(slot_name, ""))
	var cur_warmth: float = float(ItemRegistry.get_gear_spec(cur_eq).get("warmth_c", -1.0)) if cur_eq != "" else -1.0
	var new_warmth: float = float(gs.get("warmth_c", 0.0))
	if cur_eq == "" or new_warmth > cur_warmth:
		equipped_gear[slot_name] = item_id
		_sync_legacy_clothing_stats()
		clothing_changed.emit()
		return "Picked up & equipped %s (%s)" % [dname, String(gs.get("tier", ""))]
	clothing_changed.emit()
	return "Stowed %s in pack (swap in [Tab] Gear)" % dname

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
		"repair_kit": return repair_kits > 0
		"canned_stew": return canned_stew > 0
		"trail_mix": return trail_mix > 0
		"alpine_meal": return alpine_meals > 0
		"purification_tabs": return purification_tabs > 0
		"water_filter": return has_water_filter and water_filter_uses > 0
		"camp_stove": return has_camp_stove and stove_fuel_burns > 0
		"stove_fuel": return stove_fuel_burns > 0
		"bandage": return bandages > 0
		"splint": return splints > 0
		"antibiotics": return antibiotics > 0
		"electrolytes": return electrolytes > 0
		"hand_warmer": return hand_warmers > 0
		"bivvy_sack": return has_bivvy_sack
		"sleeping_bag": return has_sleeping_bag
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
	if ItemRegistry.is_clothing(loot_kind):
		return {"ok": true, "reason": ""}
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
		"repair_kit":
			add_qty = 1.0 if add_qty <= 0.0 else add_qty
			if float(repair_kits) + add_qty > ItemRegistry.get_max_qty("repair_kit"):
				return {"ok": false, "reason": "Repair kits full."}
		"canned_stew":
			add_qty = 1.0 if add_qty <= 0.0 else add_qty
			if float(canned_stew) + add_qty > ItemRegistry.get_max_qty("canned_stew"):
				return {"ok": false, "reason": "No room for more Canned Stew."}
		"trail_mix":
			add_qty = 2.0 if add_qty <= 0.0 else add_qty
			if float(trail_mix) + add_qty > ItemRegistry.get_max_qty("trail_mix"):
				return {"ok": false, "reason": "Trail Mix pocket full."}
		"alpine_meal":
			add_qty = 1.0 if add_qty <= 0.0 else add_qty
			if float(alpine_meals) + add_qty > ItemRegistry.get_max_qty("alpine_meal"):
				return {"ok": false, "reason": "Alpine Meal pouch full."}
		"purification_tabs":
			add_qty = 4.0 if add_qty <= 0.0 else add_qty
			if float(purification_tabs) + add_qty > ItemRegistry.get_max_qty("purification_tabs"):
				return {"ok": false, "reason": "Purification tablets full."}
		"water_filter":
			return {"ok": true, "reason": ""}
		"camp_stove":
			return {"ok": true, "reason": ""}
		"stove_fuel":
			add_qty = 1.0 if add_qty <= 0.0 else add_qty
			if ceil(float(stove_fuel_burns) / 4.0) + add_qty > ItemRegistry.get_max_qty("stove_fuel"):
				return {"ok": false, "reason": "Fuel canister pouch full."}
		"bandage":
			add_qty = 2.0 if add_qty <= 0.0 else add_qty
			if float(bandages) + add_qty > ItemRegistry.get_max_qty("bandage"):
				return {"ok": false, "reason": "Bandage pouch full."}
		"splint":
			add_qty = 1.0 if add_qty <= 0.0 else add_qty
			if float(splints) + add_qty > ItemRegistry.get_max_qty("splint"):
				return {"ok": false, "reason": "Splint compartment full."}
		"antibiotics":
			add_qty = 2.0 if add_qty <= 0.0 else add_qty
			if float(antibiotics) + add_qty > ItemRegistry.get_max_qty("antibiotics"):
				return {"ok": false, "reason": "Antibiotics bottle full."}
		"electrolytes":
			add_qty = 2.0 if add_qty <= 0.0 else add_qty
			if float(electrolytes) + add_qty > ItemRegistry.get_max_qty("electrolytes"):
				return {"ok": false, "reason": "Electrolyte packets full."}
		"hand_warmer":
			add_qty = 2.0 if add_qty <= 0.0 else add_qty
			if float(hand_warmers) + add_qty > ItemRegistry.get_max_qty("hand_warmer"):
				return {"ok": false, "reason": "Hand warmer pocket full."}
		"bivvy_sack":
			return {"ok": true, "reason": ""}
		"sleeping_bag":
			return {"ok": true, "reason": ""}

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
			_emit_result(true, "Dropped 1 Spare Spark Plug.", "ui_drop")
			return {"item_id": "spark_plug", "qty": 1.0}
		"repair_kit":
			if repair_kits <= 0:
				_emit_result(false, "No Repair Kits to drop.", ItemRegistry.get_sfx("repair_kit", "fail"))
				return {}
			repair_kits -= 1
			_emit_result(true, "Dropped 1 Field Patch Kit.", "ui_drop")
			return {"item_id": "repair_kit", "qty": 1.0}
	var spec := ItemRegistry.get_spec(item_id)
	if not bool(spec.get("droppable", true)):
		_emit_result(false, "%s is essential Forestry gear and cannot be dropped." % ItemRegistry.get_display_name(item_id), "ui_error")
	else:
		_emit_result(false, "Cannot drop %s individually here." % ItemRegistry.get_display_name(item_id), "ui_error")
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
		return _emit_result(true, "Set down Large Rucksack (%.1f kg lighter)." % (get_max_carry_weight_kg() * 0.25), "ui_drop")
	elif kind == "duffel" and has_duffel:
		has_duffel = false
		_duffel_items = {"flares": maxi(0, road_flares - 1), "spark_plugs": spark_plugs}
		road_flares = mini(road_flares, 1)
		spark_plugs = 0
		return _emit_result(true, "Set down Duffel Bag (hands free for USGS Map [M]).", "ui_drop")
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
	if ItemRegistry.is_clothing(loot_kind):
		var gmsg: String = grant_gear(loot_kind, 92.0)
		_emit_result(true, gmsg, "pickup")
		return gmsg
	if loot_kind == "repair_kit":
		repair_kits += 1
		_emit_result(true, "+1 Field Repair Kit", "pickup")
		return "+1 Field Repair Kit"
	if loot_kind == "canned_stew":
		canned_stew += 1
		_emit_result(true, "+1 Hearty Camp Stew", "pickup")
		return "+1 Hearty Camp Stew"
	if loot_kind == "trail_mix":
		trail_mix += 2
		_emit_result(true, "+2 Pemmican & Trail Mix", "pickup")
		return "+2 Pemmican & Trail Mix"
	if loot_kind == "alpine_meal":
		alpine_meals += 1
		_emit_result(true, "+1 Freeze-Dried Alpine Meal", "pickup")
		return "+1 Freeze-Dried Alpine Meal"
	if loot_kind == "purification_tabs":
		purification_tabs = mini(24, purification_tabs + 4)
		_emit_result(true, "+4 Iodine Purification Tablets", "pickup")
		return "+4 Iodine Purification Tablets"
	if loot_kind == "water_filter":
		has_water_filter = true
		water_filter_uses = 15
		_emit_result(true, "Equipped Backcountry Pump Filter (15L cartridge)", "pickup")
		return "Backcountry Pump Filter (15L)"
	if loot_kind == "camp_stove":
		has_camp_stove = true
		stove_fuel_burns = mini(32, stove_fuel_burns + 4)
		_emit_result(true, "Picked up Pocket Camp Stove (+4 fuel burns)", "pickup")
		return "Pocket Camp Stove (+4 burns)"
	if loot_kind == "stove_fuel":
		stove_fuel_burns = mini(32, stove_fuel_burns + 4)
		_emit_result(true, "+1 Isobutane Fuel Canister (+4 burns)", "pickup")
		return "+1 Isobutane Fuel Canister"
	if loot_kind == "bandage":
		bandages = mini(12, bandages + 2)
		_emit_result(true, "+2 Hemostatic Field Bandages", "pickup")
		return "+2 Hemostatic Field Bandages"
	if loot_kind == "splint":
		splints = mini(4, splints + 1)
		_emit_result(true, "+1 SAM Malleable Ankle Splint", "pickup")
		return "+1 SAM Ankle Splint"
	if loot_kind == "antibiotics":
		antibiotics = mini(8, antibiotics + 2)
		_emit_result(true, "+2 Antibiotics & Charcoal Tabs", "pickup")
		return "+2 Antibiotics & Charcoal Tabs"
	if loot_kind == "electrolytes":
		electrolytes = mini(10, electrolytes + 2)
		_emit_result(true, "+2 Electrolytes & Painkillers", "pickup")
		return "+2 Electrolytes & Painkillers"
	if loot_kind == "hand_warmer":
		hand_warmers = mini(10, hand_warmers + 2)
		_emit_result(true, "+2 Chemical Hand Warmers", "pickup")
		return "+2 Chemical Hand Warmers"
	if loot_kind == "bivvy_sack":
		has_bivvy_sack = true
		_emit_result(true, "Packed Emergency Thermal Bivvy Sack (rest outdoors in [Tab])", "pickup")
		return "Emergency Thermal Bivvy Sack"
	if loot_kind == "sleeping_bag":
		has_sleeping_bag = true
		_emit_result(true, "Strapped 4-Season -20C Alpine Sleeping Bag to pack", "pickup")
		return "4-Season Alpine Sleeping Bag"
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


func export_save_dict() -> Dictionary:
	return {
		"health": health,
		"hunger": hunger,
		"thirst": thirst,
		"energy": energy,
		"warmth": warmth,
		"hours_awake": hours_awake,
		"clothing_condition": clothing_condition,
		"wetness": wetness,
		"repair_kits": repair_kits,
		"equipped_gear": equipped_gear.duplicate(true),
		"owned_gear": owned_gear.duplicate(true),
		"has_rucksack": has_rucksack,
		"has_duffel": has_duffel,
		"active_tool": active_tool,
		"rations": rations,
		"canned_stew": canned_stew,
		"trail_mix": trail_mix,
		"alpine_meals": alpine_meals,
		"purification_tabs": purification_tabs,
		"has_water_filter": has_water_filter,
		"water_filter_uses": water_filter_uses,
		"has_camp_stove": has_camp_stove,
		"stove_fuel_burns": stove_fuel_burns,
		"has_bivvy_sack": has_bivvy_sack,
		"has_sleeping_bag": has_sleeping_bag,
		"comfort_bonus_hours": comfort_bonus_hours,
		"waterborne_illness_hours": waterborne_illness_hours,
		"clean_water_liters": clean_water_liters,
		"raw_water_liters": raw_water_liters,
		"medkits": medkits,
		"bandages": bandages,
		"splints": splints,
		"antibiotics": antibiotics,
		"electrolytes": electrolytes,
		"hand_warmers": hand_warmers,
		"bleeding_severity": bleeding_severity,
		"sprain_hours": sprain_hours,
		"hypothermia_stage": hypothermia_stage,
		"painkiller_hours": painkiller_hours,
		"warmer_hours": warmer_hours,
		"batteries": batteries,
		"flashlight_battery": flashlight_battery,
		"road_flares": road_flares,
		"diesel_liters": diesel_liters,
		"spark_plugs": spark_plugs,
		"has_compass": has_compass,
		"has_utility_knife": has_utility_knife,
		"has_mechanic_tools": has_mechanic_tools,
		"has_radio": has_radio,
		"has_usgs_map": has_usgs_map,
		"has_logbook": has_logbook,
		"active_pencil_color": active_pencil_color,
		"radio_freq_mhz": radio_freq_mhz,
		"radio_enabled": radio_enabled,
		"radio_battery": radio_battery,
		"radio_volume": radio_volume,
		"radio_muted": radio_muted,
		"has_portable_radio_box": has_portable_radio_box,
	}


func apply_save_dict(ps: Dictionary) -> void:
	if ps.is_empty():
		return
	health = float(ps.get("health", health))
	hunger = float(ps.get("hunger", hunger))
	thirst = float(ps.get("thirst", thirst))
	energy = float(ps.get("energy", energy))
	warmth = float(ps.get("warmth", warmth))
	hours_awake = float(ps.get("hours_awake", hours_awake))
	repair_kits = int(ps.get("repair_kits", repair_kits))
	has_rucksack = bool(ps.get("has_rucksack", has_rucksack))
	has_duffel = bool(ps.get("has_duffel", has_duffel))
	active_tool = int(ps.get("active_tool", active_tool))
	rations = int(ps.get("rations", rations))
	canned_stew = int(ps.get("canned_stew", canned_stew))
	trail_mix = int(ps.get("trail_mix", trail_mix))
	alpine_meals = int(ps.get("alpine_meals", alpine_meals))
	purification_tabs = int(ps.get("purification_tabs", purification_tabs))
	has_water_filter = bool(ps.get("has_water_filter", has_water_filter))
	water_filter_uses = int(ps.get("water_filter_uses", water_filter_uses))
	has_camp_stove = bool(ps.get("has_camp_stove", has_camp_stove))
	stove_fuel_burns = int(ps.get("stove_fuel_burns", stove_fuel_burns))
	has_bivvy_sack = bool(ps.get("has_bivvy_sack", has_bivvy_sack))
	has_sleeping_bag = bool(ps.get("has_sleeping_bag", has_sleeping_bag))
	comfort_bonus_hours = float(ps.get("comfort_bonus_hours", comfort_bonus_hours))
	waterborne_illness_hours = float(ps.get("waterborne_illness_hours", waterborne_illness_hours))
	clean_water_liters = float(ps.get("clean_water_liters", clean_water_liters))
	raw_water_liters = float(ps.get("raw_water_liters", raw_water_liters))
	medkits = int(ps.get("medkits", medkits))
	bandages = int(ps.get("bandages", bandages))
	splints = int(ps.get("splints", splints))
	antibiotics = int(ps.get("antibiotics", antibiotics))
	electrolytes = int(ps.get("electrolytes", electrolytes))
	hand_warmers = int(ps.get("hand_warmers", hand_warmers))
	bleeding_severity = float(ps.get("bleeding_severity", bleeding_severity))
	sprain_hours = float(ps.get("sprain_hours", sprain_hours))
	hypothermia_stage = int(ps.get("hypothermia_stage", hypothermia_stage))
	painkiller_hours = float(ps.get("painkiller_hours", painkiller_hours))
	warmer_hours = float(ps.get("warmer_hours", warmer_hours))
	batteries = int(ps.get("batteries", batteries))
	flashlight_battery = float(ps.get("flashlight_battery", flashlight_battery))
	road_flares = int(ps.get("road_flares", road_flares))
	diesel_liters = float(ps.get("diesel_liters", diesel_liters))
	spark_plugs = int(ps.get("spark_plugs", spark_plugs))
	has_compass = bool(ps.get("has_compass", has_compass))
	has_utility_knife = bool(ps.get("has_utility_knife", has_utility_knife))
	has_mechanic_tools = bool(ps.get("has_mechanic_tools", has_mechanic_tools))
	has_radio = bool(ps.get("has_radio", has_radio))
	has_usgs_map = bool(ps.get("has_usgs_map", has_usgs_map))
	has_logbook = bool(ps.get("has_logbook", has_logbook))
	active_pencil_color = int(ps.get("active_pencil_color", active_pencil_color))
	radio_freq_mhz = float(ps.get("radio_freq_mhz", radio_freq_mhz))
	radio_enabled = bool(ps.get("radio_enabled", radio_enabled))
	radio_battery = float(ps.get("radio_battery", radio_battery))
	radio_volume = float(ps.get("radio_volume", radio_volume))
	radio_muted = bool(ps.get("radio_muted", radio_muted))
	has_portable_radio_box = bool(ps.get("has_portable_radio_box", has_portable_radio_box))

	if ps.has("owned_gear") and ps["owned_gear"] is Dictionary:
		owned_gear = (ps["owned_gear"] as Dictionary).duplicate(true)
	if ps.has("equipped_gear") and ps["equipped_gear"] is Dictionary:
		equipped_gear = (ps["equipped_gear"] as Dictionary).duplicate(true)
	_sync_legacy_clothing_stats()
	clothing_condition = float(ps.get("clothing_condition", clothing_condition))
	wetness = float(ps.get("wetness", wetness))

	vitals_changed.emit()
	clothing_changed.emit()
	hotbar_changed.emit()
