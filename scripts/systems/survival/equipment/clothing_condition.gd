class_name ClothingCondition
extends RefCounted

# Manages clothing condition, wetness progression under weather or heat sources,
# aggregate thermal/weather protection summaries, and legacy average stat sync.


static func sync_legacy_stats(inv: SurvivalInventory) -> void:
	var c_sum: float = 0.0
	var w_sum: float = 0.0
	var cnt: int = 0
	for slot_name in ["head", "outer", "mid", "pants", "gloves", "boots"]:
		var gid: String = String(inv.equipped_gear.get(slot_name, ""))
		if gid != "" and inv.owned_gear.has(gid):
			var st: Dictionary = inv.owned_gear[gid]
			c_sum += float(st.get("condition", 100.0))
			w_sum += float(st.get("wetness", 0.0))
			cnt += 1
	if cnt > 0:
		inv.clothing_condition = c_sum / float(cnt)
		inv.wetness = w_sum / float(cnt)


static func get_summary(inv: SurvivalInventory) -> Dictionary:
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
		var gid: String = String(inv.equipped_gear.get(slot_name, ""))
		if gid == "" or not inv.owned_gear.has(gid):
			continue
		var gs: Dictionary = ItemRegistry.get_gear_spec(gid)
		var st: Dictionary = inv.owned_gear[gid]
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


static func step_gear_weather_and_wear(
	inv: SurvivalInventory,
	real_delta: float,
	clock_hours_delta: float,
	is_moving: bool,
	is_sprinting: bool,
	near_lit_stove: bool,
	is_raining: bool,
	is_snowing: bool,
	wind_speed: float,
	slope_deg: float,
	is_sheltered: bool = false
) -> void:
	var has_gaiters: bool = String(inv.equipped_gear.get("accessory", "")) == "snow_gaiters"
	var precip_rate: float = 0.0 if is_sheltered else (7.5 if is_raining else (4.2 if is_snowing else 0.0))
	for slot_name in ItemRegistry.GEAR_SLOTS_ORDER:
		var gid: String = String(inv.equipped_gear.get(slot_name, ""))
		if gid == "" or not inv.owned_gear.has(gid):
			continue
		var st: Dictionary = inv.owned_gear[gid]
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
		inv.owned_gear[gid] = st
	sync_legacy_stats(inv)


static func dry_equipped_gear(inv: SurvivalInventory, amount: float) -> void:
	for slot_name in ItemRegistry.GEAR_SLOTS_ORDER:
		var gid: String = String(inv.equipped_gear.get(slot_name, ""))
		if gid != "" and inv.owned_gear.has(gid):
			inv.owned_gear[gid]["wetness"] = maxf(0.0, float(inv.owned_gear[gid].get("wetness", 0.0)) - amount)
	sync_legacy_stats(inv)
