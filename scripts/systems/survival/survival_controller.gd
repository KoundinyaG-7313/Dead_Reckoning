class_name SurvivalController
extends RefCounted

# Shared signal dispatch helper for survival domain modules so item feedback,
# action results, SFX cues, and vital refreshes follow one uniform contract.


static func emit_result(inv: SurvivalInventory, ok: bool, msg: String, sfx_tag: String) -> bool:
	if msg != "":
		inv.item_feedback.emit(msg)
		inv.action_feedback.emit(ok, msg)
	if sfx_tag != "":
		inv.item_action_sfx.emit(sfx_tag, ok)
	if ok:
		inv.vitals_changed.emit()
	return ok
