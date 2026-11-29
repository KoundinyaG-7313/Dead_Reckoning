class_name SurvivalInventory
extends RefCounted

signal vitals_changed()
signal item_feedback(message: String)

enum ToolSlot {
	FLASHLIGHT,
	COMPASS,
	ROAD_FLARE,
	CASSETTE_RADIO,
	UTILITY_KNIFE,
	MECHANIC_TOOLS,
}

# Survival vitals (never shown as passive HUD bars during exploration — diegetic checks only)
var health: float = 100.0
var hunger: float = 92.0        # 0..100
var thirst: float = 88.0        # 0..100
var energy: float = 94.0        # 0..100
var warmth: float = 86.0        # 0..100
var hours_awake: float = 2.0    # >= 20h triggers visual blur / tunnel hallucinations

# Starting kit & dual-bag loadout (MDD Section 3)
var has_rucksack: bool = true
var has_duffel: bool = true
var active_tool: int = ToolSlot.FLASHLIGHT

var rations: int = 7            # Vacuum-sealed meals / canned goods (1 week supply)
var clean_water_liters: float = 3.5
var raw_water_liters: float = 0.0
var medkits: int = 3
var batteries: int = 2
var flashlight_battery: float = 100.0 # Judged by beam warmth & flicker!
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

# World rucksack stash contents when dropped (simple reserve scaling for gameplay feel)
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


func get_total_weight_kg() -> float:
	var kg: float = 1.6 # Coat tools (flashlight, knife, radio, map, logbook)
	if has_rucksack:
		kg += 5.5 + float(rations) * 0.55 + (clean_water_liters + raw_water_liters) * 1.0 + float(medkits) * 0.65 + float(batteries) * 0.22 + diesel_liters * 0.85
	if has_duffel:
		kg += 2.8 + float(road_flares) * 0.3 + float(spark_plugs) * 0.25 + minf(8.0, diesel_liters * 0.4)
	return kg


func is_overloaded() -> bool:
	return get_total_weight_kg() > 16.5


func is_one_handed_restricted() -> bool:
# Carrying hand Duffel Bag limits Forestry Unit-4 to one-handed equipment
	return has_duffel


func get_move_speed_multiplier() -> float:
	var mult: float = 1.0
	if has_rucksack:
		mult -= clampf((get_total_weight_kg() - 8.0) * 0.022, 0.0, 0.22)
	if has_duffel:
		mult -= 0.07
	if health < 45.0:
		mult -= 0.14
	if energy < 22.0 or hours_awake >= 20.0:
		mult -= 0.12
	return clampf(mult, 0.58, 1.08)


func get_exhaustion_level() -> float:
	# 0 = rested; ramps smoothly above 19.5 waking hours or critically low energy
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
	# Low-battery filament flicker below 20%
	if batt_norm < 0.20:
		var flk: float = sin(time_elapsed * 29.0) * sin(time_elapsed * 11.7)
		if flk > 0.52:
			energy_val *= 0.28
	return {"on": true, "energy": energy_val, "color": beam_col}


func step_simulation(real_delta: float, clock_hours_delta: float, is_moving: bool, is_sprinting: bool, flashlight_on: bool, ambient_cold: float, near_lit_stove: bool) -> void:
	# Real-time clock drives hunger/thirst/fatigue; physical movement accelerates burn
	var move_mul: float = 2.1 if is_sprinting else (1.25 if is_moving else 1.0)
	var load_mul: float = 1.25 if (has_rucksack and has_duffel) else (1.1 if (has_rucksack or has_duffel) else 0.88)

	# ~100 -> 0 hunger over ~14h hiking, thirst ~9h
	hunger = maxf(0.0, hunger - clock_hours_delta * 6.8 * move_mul * load_mul)
	thirst = maxf(0.0, thirst - clock_hours_delta * 10.5 * move_mul)
	hours_awake += clock_hours_delta
	energy = maxf(0.0, energy - clock_hours_delta * (4.4 * move_mul * load_mul))

	if near_lit_stove:
		warmth = minf(100.0, warmth + real_delta * 8.5)
	else:
		warmth = clampf(warmth - clock_hours_delta * ambient_cold * (1.8 if not is_moving else 0.9), 0.0, 100.0)

	if flashlight_on and flashlight_battery > 0.0:
		# ~4.5 real hours of continuous halogen beam per battery cell
		flashlight_battery = maxf(0.0, flashlight_battery - real_delta * 0.0062)

	if hunger <= 0.1 or thirst <= 0.1 or warmth <= 1.0:
		health = maxf(0.0, health - clock_hours_delta * 4.5)


func apply_fall_damage(impact_speed: float) -> float:
	if impact_speed < 9.5:
		return 0.0
	var dmg: float = clampf((impact_speed - 9.2) * 5.8, 3.0, 52.0)
	health = maxf(0.0, health - dmg)
	vitals_changed.emit()
	return dmg


func eat_ration() -> bool:
	if rations <= 0 or hunger >= 98.0:
		return false
	rations -= 1
	hunger = minf(100.0, hunger + 44.0)
	energy = minf(100.0, energy + 8.0)
	vitals_changed.emit()
	item_feedback.emit("Consumed sealed field ration.")
	return true


func drink_water() -> bool:
	if clean_water_liters < 0.25 or thirst >= 98.0:
		return false
	clean_water_liters = maxf(0.0, clean_water_liters - 0.5)
	thirst = minf(100.0, thirst + 48.0)
	vitals_changed.emit()
	item_feedback.emit("Drank clean boiled water.")
	return true


func refill_raw_creek_water() -> bool:
	if clean_water_liters + raw_water_liters >= 5.0:
		return false
	var space: float = 5.0 - (clean_water_liters + raw_water_liters)
	raw_water_liters += minf(2.0, space)
	vitals_changed.emit()
	item_feedback.emit("Filled canteen with untreated creek water.")
	return true


func boil_raw_water() -> bool:
	if raw_water_liters <= 0.05:
		return false
	clean_water_liters = minf(5.0, clean_water_liters + raw_water_liters)
	raw_water_liters = 0.0
	vitals_changed.emit()
	item_feedback.emit("Boiled creek water clean over stove.")
	return true


func use_medkit() -> bool:
	if medkits <= 0 or health >= 99.0:
		return false
	medkits -= 1
	health = minf(100.0, health + 42.0)
	vitals_changed.emit()
	item_feedback.emit("Applied trauma bandage & antiseptic.")
	return true


func swap_battery() -> bool:
	if batteries <= 0 or flashlight_battery >= 95.0:
		return false
	batteries -= 1
	flashlight_battery = 100.0
	vitals_changed.emit()
	item_feedback.emit("Loaded fresh rubberized D-cell battery.")
	return true


func consume_road_flare() -> bool:
	if road_flares <= 0:
		return false
	road_flares -= 1
	vitals_changed.emit()
	return true


func rest_sleep(hours: float) -> void:
	hours_awake = 0.0
	energy = minf(100.0, energy + hours * 13.5)
	warmth = minf(100.0, warmth + 25.0)
	vitals_changed.emit()
	item_feedback.emit("Slept %.0f hours on cabin cot." % hours)


func drop_bag(kind: String) -> bool:
	if kind == "rucksack" and has_rucksack:
		has_rucksack = false
		_rucksack_items = {"rations": rations, "diesel": diesel_liters, "batteries": batteries}
		rations = mini(rations, 1)
		batteries = mini(batteries, 1)
		_rucksack_items["rations"] = int(_rucksack_items["rations"]) - rations
		_rucksack_items["batteries"] = int(_rucksack_items["batteries"]) - batteries
		diesel_liters = 0.0
		vitals_changed.emit()
		item_feedback.emit("Set down Large Rucksack.")
		return true
	elif kind == "duffel" and has_duffel:
		has_duffel = false
		_duffel_items = {"flares": maxi(0, road_flares - 1), "spark_plugs": spark_plugs}
		road_flares = mini(road_flares, 1)
		spark_plugs = 0
		vitals_changed.emit()
		item_feedback.emit("Set down Duffel Bag (hands free).")
		return true
	return false


func pickup_bag(kind: String) -> bool:
	if kind == "rucksack" and not has_rucksack:
		has_rucksack = true
		rations += int(_rucksack_items.get("rations", 0))
		batteries += int(_rucksack_items.get("batteries", 0))
		diesel_liters += float(_rucksack_items.get("diesel", 0.0))
		_rucksack_items.clear()
		vitals_changed.emit()
		item_feedback.emit("Shouldered Large Rucksack.")
		return true
	elif kind == "duffel" and not has_duffel:
		has_duffel = true
		road_flares += int(_duffel_items.get("flares", 0))
		spark_plugs += int(_duffel_items.get("spark_plugs", 0))
		_duffel_items.clear()
		vitals_changed.emit()
		item_feedback.emit("Picked up Duffel Bag.")
		return true
	return false


func grant_pickup(loot_kind: String) -> String:
	match loot_kind:
		"compass":
			has_compass = true
			return "Recovered Lensatic Compass!"
		"medkit":
			medkits += 1
			return "Recovered Trauma Medkit."
		"diesel":
			diesel_liters += 5.0
			return "Filled 5L Diesel Can."
		"spark_plug":
			spark_plugs += 1
			return "Found Spare Spark Plug."
		"ration":
			rations += 2
			return "Salvaged 2 Field Rations."
		"battery":
			batteries += 1
			return "Found Heavy Flashlight Cell."
		"flare":
			road_flares += 2
			return "Recovered 2 Road Flares."
	return ""
