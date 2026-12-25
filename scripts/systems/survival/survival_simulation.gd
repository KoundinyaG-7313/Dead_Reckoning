class_name SurvivalSimulation
extends RefCounted

# Advances real-time and game-clock survival simulation (hunger, thirst, fatigue,
# thermal balance, afflictions, gear weathering, and flashlight battery curve).


static func get_flashlight_beam_params(inv: SurvivalInventory, time_elapsed: float) -> Dictionary:
	if inv.flashlight_battery <= 0.05:
		return {"on": false, "energy": 0.0, "color": Color(1.0, 0.55, 0.22)}
	var batt_norm: float = clampf(inv.flashlight_battery / 100.0, 0.0, 1.0)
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


static func step_simulation(
	inv: SurvivalInventory,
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
	slope_deg: float = 0.0,
	is_sheltered: bool = false
) -> void:
	var move_mul: float = 2.1 if is_sprinting else (1.25 if is_moving else 1.0)
	var load_mul: float = 1.25 if (inv.has_rucksack and inv.has_duffel) else (1.1 if (inv.has_rucksack or inv.has_duffel) else 0.88)
	var gear_sum: Dictionary = ClothingCondition.get_summary(inv)
	var traction: float = float(gear_sum.get("slope_traction", 1.0))
	var slope_fatigue: float = 1.0
	if is_moving and slope_deg > 12.0:
		slope_fatigue += clampf((slope_deg - 12.0) / 45.0, 0.0, 0.55) / maxf(1.0, traction)

	var tune := GameSettingsService.get_service()
	inv.hunger = maxf(0.0, inv.hunger - clock_hours_delta * 6.8 * move_mul * load_mul * slope_fatigue * tune.hunger_thirst_mult)
	inv.thirst = maxf(0.0, inv.thirst - clock_hours_delta * 10.5 * move_mul * slope_fatigue * tune.hunger_thirst_mult)
	inv.hours_awake += clock_hours_delta
	var comfort_mul: float = 0.72 if inv.comfort_bonus_hours > 0.05 else 1.0
	if inv.comfort_bonus_hours > 0.0:
		inv.comfort_bonus_hours = maxf(0.0, inv.comfort_bonus_hours - clock_hours_delta)
	inv.energy = maxf(0.0, inv.energy - clock_hours_delta * (3.8 * move_mul * load_mul * slope_fatigue * comfort_mul))

	ClothingCondition.step_gear_weather_and_wear(
		inv,
		real_delta,
		clock_hours_delta,
		is_moving,
		is_sprinting,
		near_lit_stove,
		is_raining,
		is_snowing,
		wind_speed,
		slope_deg,
		is_sheltered
	)
	gear_sum = ClothingCondition.get_summary(inv)

	inv.near_heat_source_now = near_lit_stove
	if inv.bleeding_severity > 0.0:
		inv.health = maxf(0.0, inv.health - real_delta * (0.28 + inv.bleeding_severity * 0.008))
	if inv.sprain_hours > 0.0:
		inv.sprain_hours = maxf(0.0, inv.sprain_hours - clock_hours_delta * (1.8 if not is_moving else 0.45))
	if inv.painkiller_hours > 0.0:
		inv.painkiller_hours = maxf(0.0, inv.painkiller_hours - clock_hours_delta)
	if inv.warmer_hours > 0.0:
		inv.warmer_hours = maxf(0.0, inv.warmer_hours - clock_hours_delta)
		inv.warmth = minf(100.0, inv.warmth + real_delta * 0.45)

	if inv.warmth < 10.0:
		inv.hypothermia_stage = 3
	elif inv.warmth < 24.0:
		inv.hypothermia_stage = 2
	elif inv.warmth < 38.0:
		inv.hypothermia_stage = 1
	else:
		inv.hypothermia_stage = 0

	if inv.hypothermia_stage >= 2:
		inv.energy = maxf(0.0, inv.energy - clock_hours_delta * 6.5)
		if inv.hypothermia_stage >= 3:
			inv.health = maxf(0.0, inv.health - clock_hours_delta * 5.2)

	if inv.waterborne_illness_hours > 0.0:
		inv.waterborne_illness_hours = maxf(0.0, inv.waterborne_illness_hours - clock_hours_delta)
		inv.thirst = maxf(0.0, inv.thirst - clock_hours_delta * 7.5)
		inv.energy = maxf(0.0, inv.energy - clock_hours_delta * 5.0)
		inv.health = maxf(0.0, inv.health - clock_hours_delta * 1.4)

	if near_lit_stove:
		inv.warmth = minf(100.0, inv.warmth + real_delta * 8.5)
	else:
		var total_warmth_c: float = float(gear_sum.get("total_warmth_c", 14.0))
		var wind_block: float = float(gear_sum.get("windproof_pct", 50.0)) / 100.0
		var wind_chill: float = clampf(wind_speed / 12.0, 0.0, 1.4) * (1.0 - wind_block * 0.82)
		var eff_cold: float = ambient_cold + wind_chill * 1.15
		var protection_factor: float = clampf(total_warmth_c / 16.0, 0.38, 2.25)
		var move_heat: float = 0.78 if is_sprinting else (0.92 if is_moving else 1.65)
		var loss: float = clock_hours_delta * (eff_cold / protection_factor) * move_heat * tune.cold_drain_mult
		if total_warmth_c >= 24.0 and ambient_cold <= 1.8 and inv.wetness < 25.0 and is_moving:
			inv.warmth = minf(100.0, inv.warmth + clock_hours_delta * 1.2)
		else:
			inv.warmth = clampf(inv.warmth - loss, 0.0, 100.0)

	if flashlight_on and inv.flashlight_battery > 0.0:
		inv.flashlight_battery = maxf(0.0, inv.flashlight_battery - real_delta * 0.032 * tune.battery_drain_mult)

	if inv.hunger <= 0.1 or inv.thirst <= 0.1 or inv.warmth <= 1.0:
		inv.health = maxf(0.0, inv.health - clock_hours_delta * 4.5)
