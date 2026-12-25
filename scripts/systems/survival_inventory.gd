class_name SurvivalInventory
extends RefCounted

# Public-facing survival and inventory facade holding live state and signals.
# Domain logic lives in dedicated modules under scripts/systems/survival/.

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

var health: float = 100.0
var hunger: float = 92.0
var thirst: float = 88.0
var energy: float = 94.0
var warmth: float = 86.0
var hours_awake: float = 2.0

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
var owned_gear: Dictionary = {}

var has_rucksack: bool = true
var has_duffel: bool = true
var active_tool: int = ToolSlot.FLASHLIGHT

var rations: int = 4
var canned_stew: int = 1
var trail_mix: int = 2
var alpine_meals: int = 1
var purification_tabs: int = 4
var has_water_filter: bool = false
var water_filter_uses: int = 0
var has_camp_stove: bool = true
var stove_fuel_burns: int = 4
var has_bivvy_sack: bool = false
var has_sleeping_bag: bool = false
var comfort_bonus_hours: float = 0.0
var waterborne_illness_hours: float = 0.0
var near_heat_source_now: bool = false
var clean_water_liters: float = 2.0
var raw_water_liters: float = 0.0
var medkits: int = 1
var bandages: int = 2
var splints: int = 1
var antibiotics: int = 1
var electrolytes: int = 1
var hand_warmers: int = 1
var bleeding_severity: float = 0.0
var sprain_hours: float = 0.0
var hypothermia_stage: int = 0
var painkiller_hours: float = 0.0
var warmer_hours: float = 0.0
var batteries: int = 2
var flashlight_battery: float = 100.0
var road_flares: int = 3
var diesel_liters: float = 0.0
var spark_plugs: int = 0

var has_compass: bool = false
var has_starter_compass: bool = true
var has_utility_knife: bool = true
var has_mechanic_tools: bool = true
var has_pistol: bool = true
var has_rifle: bool = false
var ammo_9mm: int = 24
var mag_9mm: int = 12
var ammo_762: int = 5
var mag_762: int = 5
var has_radio: bool = true
var has_usgs_map: bool = true
var has_logbook: bool = true
var active_pencil_color: int = 0
var radio_freq_mhz: float = 148.42
var radio_enabled: bool = false
var radio_battery: float = 100.0
var radio_volume: float = 0.72
var radio_muted: bool = false
var has_portable_radio_box: bool = false

var quick_slots: Array[String] = ["flashlight", "pistol", "ration", "water"]
var equipped_item_id: String = "flashlight"
var active_hotbar_slot: int = 0
var collected_documents: Array[String] = []
var last_damage_source: String = ""

var _rucksack_items: Dictionary = {}
var _duffel_items: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 19981024
	EquipmentManager.init_starting_gear(self)


func roll_survival_chance() -> float:
	return _rng.randf()


func stash_bag_contents(kind: String, contents: Dictionary) -> void:
	if kind == "rucksack":
		_rucksack_items = contents.duplicate(true)
	elif kind == "duffel":
		_duffel_items = contents.duplicate(true)


func take_bag_contents(kind: String) -> Dictionary:
	if kind == "rucksack":
		var out_r: Dictionary = _rucksack_items.duplicate(true)
		_rucksack_items.clear()
		return out_r
	elif kind == "duffel":
		var out_d: Dictionary = _duffel_items.duplicate(true)
		_duffel_items.clear()
		return out_d
	return {}


func apply_cold_open_escape_time(seconds: float) -> void:
	SurvivalVitals.apply_cold_open_escape_time(self, seconds)


func get_max_carry_weight_kg() -> float:
	return InventoryCapacity.get_max_carry_weight_kg(self)


func get_total_weight_kg() -> float:
	return InventoryCapacity.get_total_weight_kg(self)


func is_overloaded() -> bool:
	return InventoryCapacity.is_overloaded(self)


func is_one_handed_restricted() -> bool:
	return InventoryCapacity.is_one_handed_restricted(self)


func get_move_speed_multiplier() -> float:
	return SurvivalVitals.get_move_speed_multiplier(self)


func get_exhaustion_level() -> float:
	return SurvivalVitals.get_exhaustion_level(self)


func get_flashlight_beam_params(time_elapsed: float) -> Dictionary:
	return SurvivalSimulation.get_flashlight_beam_params(self, time_elapsed)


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
	slope_deg: float = 0.0,
	is_sheltered: bool = false
) -> void:
	SurvivalSimulation.step_simulation(
		self,
		real_delta,
		clock_hours_delta,
		is_moving,
		is_sprinting,
		flashlight_on,
		ambient_cold,
		near_lit_stove,
		is_raining,
		is_snowing,
		wind_speed,
		slope_deg,
		is_sheltered
	)


func apply_hazard_damage(hp_loss: float, add_bleed: float = 0.0, add_sprain_h: float = 0.0, source_label: String = "HAZARD") -> void:
	SurvivalVitals.apply_hazard_damage(self, hp_loss, add_bleed, add_sprain_h, source_label)


func apply_fall_damage(impact_speed: float) -> float:
	return SurvivalVitals.apply_fall_damage(self, impact_speed)


func can_sprint() -> bool:
	return SurvivalVitals.can_sprint(self)


func get_limp_intensity() -> float:
	return SurvivalVitals.get_limp_intensity(self)


func get_active_afflictions() -> Array[String]:
	return SurvivalVitals.get_active_afflictions(self)


func export_state() -> SurvivalState:
	return SurvivalVitals.export_state(self)


func swap_radio_battery() -> bool:
	return BatteryManagement.swap_radio_battery(self)


func step_radio_battery(real_delta: float) -> void:
	BatteryManagement.step_radio_battery(self, real_delta)


func swap_battery() -> bool:
	return BatteryManagement.swap_battery(self)


func consume_road_flare() -> bool:
	return BatteryManagement.consume_road_flare(self)


func eat_ration() -> bool:
	return FoodConsumption.eat_ration(self)


func eat_canned_stew(heated: bool = false) -> bool:
	return FoodConsumption.eat_canned_stew(self, heated)


func eat_trail_mix() -> bool:
	return FoodConsumption.eat_trail_mix(self)


func cook_alpine_meal(at_lit_stove: bool = false) -> bool:
	return FoodConsumption.cook_alpine_meal(self, at_lit_stove)


func use_camp_stove(snow_available: bool = false) -> bool:
	return FoodConsumption.use_camp_stove(self, snow_available)


func rest_sleep(hours: float) -> void:
	FoodConsumption.rest_sleep(self, hours)


func rest_outdoor_camp(hours: float, ambient_cold: float = 1.6, is_precip: bool = false) -> bool:
	return FoodConsumption.rest_outdoor_camp(self, hours, ambient_cold, is_precip)


func drink_water() -> bool:
	return WaterManagement.drink_water(self)


func drink_raw_water() -> bool:
	return WaterManagement.drink_raw_water(self)


func purify_with_tabs() -> bool:
	return WaterManagement.purify_with_tabs(self)


func purify_with_filter() -> bool:
	return WaterManagement.purify_with_filter(self)


func refill_raw_creek_water() -> bool:
	return WaterManagement.refill_raw_creek_water(self)


func boil_raw_water() -> bool:
	return WaterManagement.boil_raw_water(self)


func use_bandage() -> bool:
	return MedicalConsumables.use_bandage(self)


func use_splint() -> bool:
	return MedicalConsumables.use_splint(self)


func use_antibiotics() -> bool:
	return MedicalConsumables.use_antibiotics(self)


func use_electrolytes() -> bool:
	return MedicalConsumables.use_electrolytes(self)


func use_hand_warmer() -> bool:
	return MedicalConsumables.use_hand_warmer(self)


func use_medkit() -> bool:
	return MedicalConsumables.use_medkit(self)


func get_clothing_summary() -> Dictionary:
	return ClothingCondition.get_summary(self)


func get_owned_gear_for_slot(slot_name: String) -> Array[String]:
	return EquipmentManager.get_owned_gear_for_slot(self, slot_name)


func equip_gear_item(item_id: String) -> bool:
	return EquipmentManager.equip_gear_item(self, item_id)


func cycle_gear_slot(slot_name: String) -> bool:
	return EquipmentManager.cycle_gear_slot(self, slot_name)


func grant_gear(item_id: String, condition: float = 92.0) -> String:
	return EquipmentManager.grant_gear(self, item_id, condition)


func repair_gear_slot(slot_name: String) -> bool:
	return EquipmentRepairs.repair_gear_slot(self, slot_name)


func repair_most_worn_gear() -> bool:
	return EquipmentRepairs.repair_most_worn_gear(self)


func has_item_available(item_id: String) -> bool:
	return InventoryManager.has_item_available(self, item_id)


func examine_item(item_id: String) -> String:
	return InventoryManager.examine_item(item_id)


func assign_hotbar_slot(slot_idx: int, item_id: String) -> bool:
	return InventoryHotbar.assign_hotbar_slot(self, slot_idx, item_id)


func equip_item(item_id: String, slot_idx: int = -1) -> bool:
	return InventoryHotbar.equip_item(self, item_id, slot_idx)


func equip_hotbar_slot(slot_idx: int) -> bool:
	return InventoryHotbar.equip_hotbar_slot(self, slot_idx)


func use_quick_slot(slot_idx: int) -> bool:
	return InventoryHotbar.equip_hotbar_slot(self, slot_idx)


func can_accept_pickup(loot_kind: String, qty_override: float = -1.0) -> Dictionary:
	return InventoryPickups.can_accept_pickup(self, loot_kind, qty_override)


func grant_pickup(loot_kind: String, qty_override: float = -1.0) -> String:
	return InventoryPickups.grant_pickup(self, loot_kind, qty_override)


func drop_item(item_id: String) -> Dictionary:
	return InventoryDrops.drop_item(self, item_id)


func drop_bag(kind: String) -> bool:
	return InventoryDrops.drop_bag(self, kind)


func pickup_bag(kind: String) -> bool:
	return InventoryDrops.pickup_bag(self, kind)


func export_save_dict() -> Dictionary:
	return SurvivalSerializer.export_dict(self)


func export_snapshot() -> InventorySnapshot:
	return SurvivalSerializer.export_snapshot(self)


func apply_save_dict(ps: Dictionary) -> void:
	if ps.is_empty():
		return
	SurvivalSerializer.apply_dict(self, ps)
	vitals_changed.emit()
	clothing_changed.emit()
	hotbar_changed.emit()
