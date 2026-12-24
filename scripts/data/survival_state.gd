class_name SurvivalState
extends RefCounted

# Typed read-only state snapshot describing live survival vitals, affliction
# flags, movement penalties, and equipment readiness.

var health: float = 100.0
var hunger: float = 100.0
var thirst: float = 100.0
var energy: float = 100.0
var warmth: float = 100.0
var hours_awake: float = 0.0
var bleeding_severity: float = 0.0
var sprain_hours: float = 0.0
var hypothermia_stage: int = 0
var waterborne_illness_hours: float = 0.0
var painkiller_hours: float = 0.0
var warmer_hours: float = 0.0
var comfort_bonus_hours: float = 0.0
var exhaustion_level: float = 0.0
var move_speed_multiplier: float = 1.0
var limp_intensity: float = 0.0
var can_sprint: bool = true
var total_weight_kg: float = 0.0
var max_carry_weight_kg: float = 0.0
var overloaded: bool = false
var active_afflictions: Array[String] = []


static func capture(
	p_health: float,
	p_hunger: float,
	p_thirst: float,
	p_energy: float,
	p_warmth: float,
	p_hours_awake: float,
	p_bleeding: float,
	p_sprain: float,
	p_hypothermia: int,
	p_illness: float,
	p_painkiller: float,
	p_warmer: float,
	p_comfort: float,
	p_exhaustion: float,
	p_move_mult: float,
	p_limp: float,
	p_can_sprint: bool,
	p_weight_kg: float,
	p_max_kg: float,
	p_overloaded: bool,
	p_afflictions: Array[String]
) -> SurvivalState:
	var st := SurvivalState.new()
	st.health = clampf(p_health, 0.0, 100.0)
	st.hunger = clampf(p_hunger, 0.0, 100.0)
	st.thirst = clampf(p_thirst, 0.0, 100.0)
	st.energy = clampf(p_energy, 0.0, 100.0)
	st.warmth = clampf(p_warmth, 0.0, 100.0)
	st.hours_awake = maxf(0.0, p_hours_awake)
	st.bleeding_severity = clampf(p_bleeding, 0.0, 100.0)
	st.sprain_hours = maxf(0.0, p_sprain)
	st.hypothermia_stage = clampi(p_hypothermia, 0, 3)
	st.waterborne_illness_hours = maxf(0.0, p_illness)
	st.painkiller_hours = maxf(0.0, p_painkiller)
	st.warmer_hours = maxf(0.0, p_warmer)
	st.comfort_bonus_hours = maxf(0.0, p_comfort)
	st.exhaustion_level = clampf(p_exhaustion, 0.0, 1.0)
	st.move_speed_multiplier = clampf(p_move_mult, 0.45, 1.08)
	st.limp_intensity = clampf(p_limp, 0.0, 1.0)
	st.can_sprint = p_can_sprint
	st.total_weight_kg = maxf(0.0, p_weight_kg)
	st.max_carry_weight_kg = maxf(0.0, p_max_kg)
	st.overloaded = p_overloaded
	st.active_afflictions = p_afflictions.duplicate()
	return st


func to_dict() -> Dictionary:
	return {
		"health": health,
		"hunger": hunger,
		"thirst": thirst,
		"energy": energy,
		"warmth": warmth,
		"hours_awake": hours_awake,
		"bleeding_severity": bleeding_severity,
		"sprain_hours": sprain_hours,
		"hypothermia_stage": hypothermia_stage,
		"waterborne_illness_hours": waterborne_illness_hours,
		"painkiller_hours": painkiller_hours,
		"warmer_hours": warmer_hours,
		"comfort_bonus_hours": comfort_bonus_hours,
		"exhaustion_level": exhaustion_level,
		"move_speed_multiplier": move_speed_multiplier,
		"limp_intensity": limp_intensity,
		"can_sprint": can_sprint,
		"total_weight_kg": total_weight_kg,
		"max_carry_weight_kg": max_carry_weight_kg,
		"overloaded": overloaded,
		"active_afflictions": active_afflictions.duplicate(),
	}
