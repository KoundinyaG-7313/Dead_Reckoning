class_name InventorySnapshot
extends RefCounted

# Typed immutable snapshot of SurvivalInventory vitals, resources, equipment, and clothing.
# Used for save/load validation, tests, and decoupling UI inspection from mutable state.

var schema_version: int = 2
var health: float = 100.0
var energy: float = 100.0
var warmth: float = 82.0
var hunger: float = 88.0
var thirst: float = 84.0
var hydration_quality: float = 100.0
var flashlight_battery: float = 100.0
var radio_battery: float = 100.0
var radio_freq_mhz: float = 148.42
var radio_enabled: bool = false
var radio_speaker_volume: float = 0.60
var has_portable_radio_box: bool = false
var carrying_rucksack: bool = true
var carrying_duffel: bool = true
var equipped_item_id: String = "flashlight"
var bleeding_severity: float = 0.0
var hypothermia_stage: int = 0
var raw_payload: Dictionary = {}


static func from_dict(d: Dictionary) -> InventorySnapshot:
	var s := InventorySnapshot.new()
	s.schema_version = int(d.get("schema_version", 2))
	s.health = clampf(float(d.get("health", 100.0)), 0.0, 100.0)
	s.energy = clampf(float(d.get("energy", 100.0)), 0.0, 100.0)
	s.warmth = clampf(float(d.get("warmth", 82.0)), 0.0, 100.0)
	s.hunger = clampf(float(d.get("hunger", 88.0)), 0.0, 100.0)
	s.thirst = clampf(float(d.get("thirst", 84.0)), 0.0, 100.0)
	s.hydration_quality = clampf(float(d.get("hydration_quality", 100.0)), 0.0, 100.0)
	s.flashlight_battery = clampf(float(d.get("flashlight_battery", 100.0)), 0.0, 100.0)
	s.radio_battery = clampf(float(d.get("radio_battery", 100.0)), 0.0, 100.0)
	s.radio_freq_mhz = clampf(float(d.get("radio_freq_mhz", 148.42)), 148.20, 151.85)
	s.radio_enabled = bool(d.get("radio_enabled", false))
	s.radio_speaker_volume = clampf(float(d.get("radio_speaker_volume", 0.60)), 0.0, 1.0)
	s.has_portable_radio_box = bool(d.get("has_portable_radio_box", false))
	s.carrying_rucksack = bool(d.get("carrying_rucksack", true))
	s.carrying_duffel = bool(d.get("carrying_duffel", true))
	s.equipped_item_id = String(d.get("equipped_item_id", "flashlight"))
	s.bleeding_severity = clampf(float(d.get("bleeding_severity", 0.0)), 0.0, 100.0)
	s.hypothermia_stage = clampi(int(d.get("hypothermia_stage", 0)), 0, 3)
	s.raw_payload = d.duplicate(true)
	return s


func to_dict() -> Dictionary:
	var out := raw_payload.duplicate(true)
	out["health"] = health
	out["energy"] = energy
	out["warmth"] = warmth
	out["hunger"] = hunger
	out["thirst"] = thirst
	out["hydration_quality"] = hydration_quality
	out["flashlight_battery"] = flashlight_battery
	out["radio_battery"] = radio_battery
	out["radio_freq_mhz"] = radio_freq_mhz
	out["radio_enabled"] = radio_enabled
	out["radio_speaker_volume"] = radio_speaker_volume
	out["has_portable_radio_box"] = has_portable_radio_box
	out["carrying_rucksack"] = carrying_rucksack
	out["carrying_duffel"] = carrying_duffel
	out["equipped_item_id"] = equipped_item_id
	out["bleeding_severity"] = bleeding_severity
	out["hypothermia_stage"] = hypothermia_stage
	return out


func is_valid() -> bool:
	return (
		is_finite(health)
		and is_finite(energy)
		and is_finite(warmth)
		and is_finite(hunger)
		and is_finite(thirst)
		and is_finite(radio_freq_mhz)
		and radio_freq_mhz >= 148.20
		and radio_freq_mhz <= 151.85
	)
