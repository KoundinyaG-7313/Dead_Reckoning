class_name SurvivalVitals
extends RefCounted

# Evaluates derived survival vitals, movement modifiers, afflictions,
# cold-open trauma, hazard damage, and fall injury logic.


static func apply_cold_open_escape_time(inv: SurvivalInventory, seconds: float) -> void:
	var penalty: float = clampf((seconds - 8.0) * 1.4, 0.0, 38.0)
	inv.health = clampf(100.0 - penalty, 62.0, 100.0)
	inv.vitals_changed.emit()


static func get_move_speed_multiplier(inv: SurvivalInventory) -> float:
	var mult: float = 1.0
	var wt: float = InventoryCapacity.get_total_weight_kg(inv)
	if wt > 10.0:
		mult -= clampf((wt - 10.0) * 0.018, 0.0, 0.22)
	if inv.has_duffel:
		mult -= 0.06
	if inv.health < 45.0:
		mult -= 0.14
	if inv.energy < 22.0 or inv.hours_awake >= 20.0:
		mult -= 0.12
	if inv.sprain_hours > 0.05 and inv.painkiller_hours <= 0.05:
		mult -= 0.22
	if inv.hypothermia_stage >= 2:
		mult -= 0.14
	return clampf(mult, 0.45, 1.08)


static func get_exhaustion_level(inv: SurvivalInventory) -> float:
	var wake_ex: float = clampf((inv.hours_awake - 19.5) / 5.5, 0.0, 1.0)
	var eng_ex: float = clampf((22.0 - inv.energy) / 22.0, 0.0, 1.0)
	return maxf(wake_ex, eng_ex * 0.85)


static func can_sprint(inv: SurvivalInventory) -> bool:
	if inv.sprain_hours > 0.05 and inv.painkiller_hours <= 0.05:
		return false
	if inv.energy < 6.0 or inv.hypothermia_stage >= 3:
		return false
	return true


static func get_limp_intensity(inv: SurvivalInventory) -> float:
	if inv.sprain_hours > 0.05 and inv.painkiller_hours <= 0.05:
		return 1.0
	if inv.health < 35.0:
		return 0.55
	return 0.0


static func get_active_afflictions(inv: SurvivalInventory) -> Array[String]:
	var out: Array[String] = []
	if inv.bleeding_severity > 0.5:
		out.append("BLEEDING (%.0f%%)" % inv.bleeding_severity)
	if inv.sprain_hours > 0.05:
		out.append("SPRAINED ANKLE (%.1fh)" % inv.sprain_hours)
	if inv.hypothermia_stage >= 2:
		out.append("SEVERE HYPOTHERMIA" if inv.hypothermia_stage >= 3 else "HYPOTHERMIA")
	elif inv.hypothermia_stage == 1:
		out.append("CHILLED")
	if inv.waterborne_illness_hours > 0.05:
		out.append("WATERBORNE ILLNESS (%.1fh)" % inv.waterborne_illness_hours)
	if inv.painkiller_hours > 0.05:
		out.append("PAINKILLERS (%.1fh)" % inv.painkiller_hours)
	if inv.warmer_hours > 0.05:
		out.append("HAND WARMERS (%.1fh)" % inv.warmer_hours)
	if inv.comfort_bonus_hours > 0.05:
		out.append("WELL-RESTED (%.1fh)" % inv.comfort_bonus_hours)
	return out


static func apply_hazard_damage(
	inv: SurvivalInventory,
	hp_loss: float,
	add_bleed: float = 0.0,
	add_sprain_h: float = 0.0,
	source_label: String = "HAZARD"
) -> void:
	if hp_loss > 0.0:
		inv.health = maxf(0.0, inv.health - hp_loss)
		if source_label != "":
			inv.last_damage_source = source_label
	if add_bleed > 0.0:
		inv.bleeding_severity = minf(100.0, inv.bleeding_severity + add_bleed)
	if add_sprain_h > 0.0:
		inv.sprain_hours = maxf(inv.sprain_hours, add_sprain_h)
	inv.vitals_changed.emit()
	if source_label != "":
		inv.action_feedback.emit(true, "%s - Injury sustained (check [Tab])." % source_label)


static func apply_fall_damage(inv: SurvivalInventory, impact_speed: float) -> float:
	if impact_speed < 9.0:
		return 0.0
	var dmg: float = clampf((impact_speed - 8.8) * 5.6, 3.0, 52.0)
	inv.health = maxf(0.0, inv.health - dmg)
	inv.last_damage_source = "FALL IMPACT"
	var notes: Array[String] = ["-%.0f HP" % dmg]
	if impact_speed >= 9.6 and (InventoryCapacity.is_overloaded(inv) or inv.roll_survival_chance() < 0.55):
		inv.sprain_hours = maxf(inv.sprain_hours, 4.5)
		notes.append("SPRAINED ANKLE")
	if impact_speed >= 11.2:
		inv.bleeding_severity = minf(100.0, inv.bleeding_severity + clampf((impact_speed - 10.5) * 14.0, 20.0, 75.0))
		notes.append("BLEEDING")
	inv.vitals_changed.emit()
	inv.item_feedback.emit("Hard landing! (%s)" % ", ".join(notes))
	return dmg


static func export_state(inv: SurvivalInventory) -> SurvivalState:
	return SurvivalState.capture(
		inv.health,
		inv.hunger,
		inv.thirst,
		inv.energy,
		inv.warmth,
		inv.hours_awake,
		inv.bleeding_severity,
		inv.sprain_hours,
		inv.hypothermia_stage,
		inv.waterborne_illness_hours,
		inv.painkiller_hours,
		inv.warmer_hours,
		inv.comfort_bonus_hours,
		get_exhaustion_level(inv),
		get_move_speed_multiplier(inv),
		get_limp_intensity(inv),
		can_sprint(inv),
		InventoryCapacity.get_total_weight_kg(inv),
		InventoryCapacity.get_max_carry_weight_kg(inv),
		InventoryCapacity.is_overloaded(inv),
		get_active_afflictions(inv)
	)
