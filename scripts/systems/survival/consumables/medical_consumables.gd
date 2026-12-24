class_name MedicalConsumables
extends RefCounted

# Handles trauma and field medical item consumption and affliction clearing.


static func use_bandage(inv: SurvivalInventory) -> bool:
	if inv.bandages <= 0:
		return SurvivalController.emit_result(inv, false, "No Hemostatic Field Bandages remaining.", ItemRegistry.get_sfx("bandage", "fail"))
	if inv.bleeding_severity <= 0.5 and inv.health >= 98.0:
		return SurvivalController.emit_result(inv, false, "No active bleeding or wounds to bandage.", ItemRegistry.get_sfx("bandage", "fail"))
	inv.bandages -= 1
	var stopped: bool = inv.bleeding_severity > 0.5
	inv.bleeding_severity = 0.0
	inv.health = minf(100.0, inv.health + 12.0)
	return SurvivalController.emit_result(inv, true, "Applied Bandage - %s (+12%% HP, %d left)." % ["bleeding stopped" if stopped else "dressed wound", inv.bandages], ItemRegistry.get_sfx("bandage", "use"))


static func use_splint(inv: SurvivalInventory) -> bool:
	if inv.splints <= 0:
		return SurvivalController.emit_result(inv, false, "No SAM Ankle Splints remaining.", ItemRegistry.get_sfx("splint", "fail"))
	if inv.sprain_hours <= 0.05:
		return SurvivalController.emit_result(inv, false, "No sprained ankle to stabilize.", ItemRegistry.get_sfx("splint", "fail"))
	inv.splints -= 1
	inv.sprain_hours = 0.0
	return SurvivalController.emit_result(inv, true, "Applied Ankle Splint - sprint & stability restored (%d left)." % inv.splints, ItemRegistry.get_sfx("splint", "use"))


static func use_antibiotics(inv: SurvivalInventory) -> bool:
	if inv.antibiotics <= 0:
		return SurvivalController.emit_result(inv, false, "No Antibiotics & Charcoal Tabs remaining.", ItemRegistry.get_sfx("antibiotics", "fail"))
	if inv.waterborne_illness_hours <= 0.05:
		return SurvivalController.emit_result(inv, false, "No active waterborne illness to treat.", ItemRegistry.get_sfx("antibiotics", "fail"))
	inv.antibiotics -= 1
	inv.waterborne_illness_hours = 0.0
	return SurvivalController.emit_result(inv, true, "Took Antibiotics & Charcoal - Waterborne Illness cured (%d left)." % inv.antibiotics, ItemRegistry.get_sfx("antibiotics", "use"))


static func use_electrolytes(inv: SurvivalInventory) -> bool:
	if inv.electrolytes <= 0:
		return SurvivalController.emit_result(inv, false, "No Electrolytes & Painkillers remaining.", ItemRegistry.get_sfx("electrolytes", "fail"))
	inv.electrolytes -= 1
	inv.thirst = minf(100.0, inv.thirst + 28.0)
	inv.energy = minf(100.0, inv.energy + 14.0)
	inv.painkiller_hours = maxf(inv.painkiller_hours, 2.0)
	return SurvivalController.emit_result(inv, true, "Took Electrolytes & Painkillers (+28%% thirst, +14%% energy, 2h pain relief).", ItemRegistry.get_sfx("electrolytes", "use"))


static func use_hand_warmer(inv: SurvivalInventory) -> bool:
	if inv.hand_warmers <= 0:
		return SurvivalController.emit_result(inv, false, "No Chemical Hand Warmers remaining.", ItemRegistry.get_sfx("hand_warmer", "fail"))
	inv.hand_warmers -= 1
	inv.warmth = minf(100.0, inv.warmth + 28.0)
	inv.warmer_hours = maxf(inv.warmer_hours, 1.5)
	return SurvivalController.emit_result(inv, true, "Cracked Chemical Hand Warmers (+28%% warmth, 1.5h thermal buffer).", ItemRegistry.get_sfx("hand_warmer", "use"))


static func use_medkit(inv: SurvivalInventory) -> bool:
	if inv.medkits <= 0:
		return SurvivalController.emit_result(inv, false, "No Emergency Trauma Medkits remaining.", ItemRegistry.get_sfx("medkit", "fail"))
	if inv.health >= 98.0 and inv.bleeding_severity <= 0.5 and inv.sprain_hours <= 0.05:
		return SurvivalController.emit_result(inv, false, "No trauma requiring a full Medkit.", ItemRegistry.get_sfx("medkit", "fail"))
	inv.medkits -= 1
	inv.bleeding_severity = 0.0
	inv.sprain_hours = 0.0
	inv.health = minf(100.0, inv.health + 45.0)
	return SurvivalController.emit_result(inv, true, "Used Trauma Medkit - bleeding/sprain stabilized (+45%% HP, %d left)." % inv.medkits, ItemRegistry.get_sfx("medkit", "use"))
