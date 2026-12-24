class_name BatteryManagement
extends RefCounted

# Handles 6V cell replacement for flashlight and radio receiver, radio power
# drain over time, and magnesium road flare consumption.


static func swap_battery(inv: SurvivalInventory) -> bool:
	if inv.batteries <= 0:
		return SurvivalController.emit_result(inv, false, "No spare 6V batteries carried.", ItemRegistry.get_sfx("battery", "fail"))
	if inv.flashlight_battery >= 95.0:
		return SurvivalController.emit_result(inv, false, "Flashlight battery is already full.", ItemRegistry.get_sfx("battery", "fail"))
	inv.batteries -= 1
	inv.flashlight_battery = 100.0
	return SurvivalController.emit_result(inv, true, "Loaded fresh 6V D-cell battery (%d left)." % inv.batteries, ItemRegistry.get_sfx("battery", "use"))


static func swap_radio_battery(inv: SurvivalInventory) -> bool:
	if inv.batteries <= 0:
		return SurvivalController.emit_result(inv, false, "No spare 6V Battery in pack for the radio.", "compass_click")
	if inv.radio_battery >= 92.0:
		return SurvivalController.emit_result(inv, false, "Radio cell is already nearly full (%.0f%%)." % inv.radio_battery, "compass_click")
	inv.batteries -= 1
	inv.radio_battery = 100.0
	inv.vitals_changed.emit()
	return SurvivalController.emit_result(inv, true, "Replaced radio battery cell - 100%% charge (%d spare left)." % inv.batteries, "pickup")


static func step_radio_battery(inv: SurvivalInventory, real_delta: float) -> void:
	if not inv.radio_enabled or not inv.has_radio:
		return
	var drain_mult: float = GameSettingsService.get_service().battery_drain_mult
	var rate: float = (0.045 + inv.radio_volume * 0.055) * drain_mult
	inv.radio_battery = maxf(0.0, inv.radio_battery - rate * real_delta)
	if inv.radio_battery <= 0.05:
		inv.radio_battery = 0.0
		inv.radio_enabled = false
		inv.action_feedback.emit(false, "Radio battery dead - swap a fresh cell inside [R].")
		inv.vitals_changed.emit()


static func consume_road_flare(inv: SurvivalInventory) -> bool:
	if inv.road_flares <= 0:
		return SurvivalController.emit_result(inv, false, "No road flares left.", ItemRegistry.get_sfx("flare", "fail"))
	inv.road_flares -= 1
	return SurvivalController.emit_result(inv, true, "", ItemRegistry.get_sfx("flare", "use"))
