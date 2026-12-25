class_name InputRebindService
extends RefCounted

## Unified InputMap Registry, Key-Glyph Mapper & Persistent Rebinding Service.
## Replaces hardcoded KEY_* checks across gameplay and diegetic UI sheets with
## remappable InputMap actions, same-scope collision checks, and live UI glyph resolution.

signal bindings_changed()

const DEFAULT_CONFIG_PATH := "user://detour_input_bindings.cfg"

const RESERVED_DEV_KEYS: Array[int] = [KEY_F8]

# Ordered catalog: action_name -> { label, scope ("gameplay"|"ui"), defaults: Array[int], order: int }
const ACTION_DEFS: Dictionary = {
	"move_forward": {"label": "Move Forward", "scope": "gameplay", "defaults": [KEY_W, KEY_UP], "order": 1},
	"move_back": {"label": "Move Back", "scope": "gameplay", "defaults": [KEY_S, KEY_DOWN], "order": 2},
	"move_left": {"label": "Strafe Left", "scope": "gameplay", "defaults": [KEY_A, KEY_LEFT], "order": 3},
	"move_right": {"label": "Strafe Right", "scope": "gameplay", "defaults": [KEY_D, KEY_RIGHT], "order": 4},
	"sprint": {"label": "Sprint", "scope": "gameplay", "defaults": [KEY_SHIFT], "order": 5},
	"jump": {"label": "Jump / Kick Door", "scope": "gameplay", "defaults": [KEY_SPACE], "order": 6},
	"crouch_toggle": {"label": "Toggle Crouch", "scope": "gameplay", "defaults": [KEY_C], "order": 7},
	"crouch_hold": {"label": "Hold Crouch", "scope": "gameplay", "defaults": [KEY_CTRL], "order": 8},
	"interact": {"label": "Interact / Pick Up", "scope": "gameplay", "defaults": [KEY_E], "order": 9},
	"toggle_flashlight": {"label": "Halogen Torch", "scope": "gameplay", "defaults": [KEY_F], "order": 10},
	"toggle_camera_mode": {"label": "Cycle Camera Offset", "scope": "gameplay", "defaults": [KEY_V], "order": 11},
	"toggle_first_person": {"label": "1st / 3rd Person", "scope": "gameplay", "defaults": [KEY_F5], "order": 12},
	"toggle_inventory": {"label": "Inventory Bag", "scope": "gameplay", "defaults": [KEY_TAB], "order": 13},
	"toggle_map": {"label": "USGS Paper Map", "scope": "gameplay", "defaults": [KEY_M], "order": 14},
	"toggle_logbook": {"label": "Files / Logbook", "scope": "gameplay", "defaults": [KEY_J, KEY_L], "order": 15},
	"toggle_radio": {"label": "Handheld Radio", "scope": "gameplay", "defaults": [KEY_R], "order": 16},
	"toggle_compass": {"label": "Lensatic Compass", "scope": "gameplay", "defaults": [KEY_B], "order": 17},
	"throw_flare": {"label": "Throw Road Flare", "scope": "gameplay", "defaults": [KEY_Q], "order": 18},
	"throw_item": {"label": "Throw Item / Stone", "scope": "gameplay", "defaults": [KEY_T], "order": 19},
	"place_item": {"label": "Place Held Item", "scope": "gameplay", "defaults": [KEY_Z], "order": 20},
	"carve_blaze": {"label": "Carve Tree Blaze", "scope": "gameplay", "defaults": [KEY_X], "order": 21},
	"toggle_rucksack": {"label": "Drop / Wear Rucksack", "scope": "gameplay", "defaults": [KEY_G], "order": 22},
	"toggle_duffel": {"label": "Drop / Grab Duffel", "scope": "gameplay", "defaults": [KEY_H], "order": 23},
	"quick_slot_1": {"label": "Quick Slot 1", "scope": "gameplay", "defaults": [KEY_1], "order": 24},
	"quick_slot_2": {"label": "Quick Slot 2", "scope": "gameplay", "defaults": [KEY_2], "order": 25},
	"quick_slot_3": {"label": "Quick Slot 3", "scope": "gameplay", "defaults": [KEY_3], "order": 26},
	"quick_slot_4": {"label": "Quick Slot 4", "scope": "gameplay", "defaults": [KEY_4], "order": 27},
	"ui_sheet_close": {"label": "Close Overlay Sheet", "scope": "ui", "defaults": [KEY_ESCAPE], "order": 28},
	"ui_sheet_prev": {"label": "Previous Sheet Tab", "scope": "ui", "defaults": [KEY_Q], "order": 29},
	"ui_sheet_next": {"label": "Next Sheet Tab", "scope": "ui", "defaults": [KEY_E], "order": 30},
	"ui_drop_item": {"label": "Drop Selected Item", "scope": "ui", "defaults": [KEY_U], "order": 31},
	"ui_activate_item": {"label": "Use / Trigger Selected", "scope": "ui", "defaults": [KEY_ENTER, KEY_KP_ENTER], "order": 32},
}

const KEY_GLYPH_MAP: Dictionary = {
	KEY_A: "keyboard_a_outline",
	KEY_B: "keyboard_b_outline",
	KEY_C: "keyboard_c_outline",
	KEY_D: "keyboard_d_outline",
	KEY_E: "keyboard_e_outline",
	KEY_F: "keyboard_f_outline",
	KEY_G: "keyboard_g_outline",
	KEY_H: "keyboard_h_outline",
	KEY_J: "keyboard_j_outline",
	KEY_M: "keyboard_m_outline",
	KEY_Q: "keyboard_q_outline",
	KEY_R: "keyboard_r_outline",
	KEY_S: "keyboard_s_outline",
	KEY_V: "keyboard_v_outline",
	KEY_W: "keyboard_w_outline",
	KEY_X: "keyboard_x_outline",
	KEY_SHIFT: "keyboard_shift_outline",
	KEY_SPACE: "keyboard_space_outline",
	KEY_TAB: "keyboard_tab_outline",
}

static var _instance: InputRebindService = null
var _initialized: bool = false


static func get_service() -> InputRebindService:
	if _instance == null:
		_instance = InputRebindService.new()
	_instance.ensure_registered()
	return _instance


static func ensure_actions() -> void:
	get_service()


func ensure_registered() -> void:
	if _initialized:
		return
	_initialized = true
	for act_name in ACTION_DEFS.keys():
		var def: Dictionary = ACTION_DEFS[act_name]
		if not InputMap.has_action(act_name):
			InputMap.add_action(act_name, 0.2)
		if InputMap.action_get_events(act_name).is_empty():
			for kc in def["defaults"]:
				_add_key_event(act_name, int(kc))
	load_bindings()


func _add_key_event(action_name: String, keycode: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode as Key
	ev.keycode = keycode as Key
	InputMap.action_add_event(action_name, ev)


func _set_primary_key(action_name: String, keycode: int) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, 0.2)
	var existing: Array[InputEvent] = InputMap.action_get_events(action_name)
	var secondary_keys: Array[InputEvent] = []
	for i in range(1, existing.size()):
		if existing[i] is InputEventJoypadButton or existing[i] is InputEventJoypadMotion:
			secondary_keys.append(existing[i])
	InputMap.action_erase_events(action_name)
	_add_key_event(action_name, keycode)
	for sec in secondary_keys:
		InputMap.action_add_event(action_name, sec)


func get_ordered_actions(scope_filter: String = "") -> Array[String]:
	var items: Array[String] = []
	for act_name in ACTION_DEFS.keys():
		var def: Dictionary = ACTION_DEFS[act_name]
		if scope_filter != "" and String(def["scope"]) != scope_filter:
			continue
		items.append(String(act_name))
	items.sort_custom(func(a: String, b: String) -> bool:
		return int(ACTION_DEFS[a]["order"]) < int(ACTION_DEFS[b]["order"])
	)
	return items


func get_action_label(action_name: String) -> String:
	if ACTION_DEFS.has(action_name):
		return String(ACTION_DEFS[action_name]["label"])
	return action_name.capitalize()


func get_action_scope(action_name: String) -> String:
	if ACTION_DEFS.has(action_name):
		return String(ACTION_DEFS[action_name]["scope"])
	return "gameplay"


func get_primary_keycode(action_name: String) -> int:
	ensure_registered()
	if not InputMap.has_action(action_name):
		return 0
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventKey:
			var ek := ev as InputEventKey
			var kc: int = ek.keycode if ek.keycode != 0 else ek.physical_keycode
			if kc != 0:
				return kc
	return 0


func get_action_key_label(action_name: String) -> String:
	var kc: int = get_primary_keycode(action_name)
	if kc == 0:
		return "?"
	match kc:
		KEY_ESCAPE: return "ESC"
		KEY_SPACE: return "SPACE"
		KEY_TAB: return "TAB"
		KEY_SHIFT: return "SHIFT"
		KEY_CTRL: return "CTRL"
		KEY_ALT: return "ALT"
		KEY_ENTER, KEY_KP_ENTER: return "ENTER"
		KEY_BACKSPACE: return "BKSP"
	return OS.get_keycode_string(kc as Key).to_upper()


func get_action_glyph_name(action_name: String) -> String:
	var kc: int = get_primary_keycode(action_name)
	return String(KEY_GLYPH_MAP.get(kc, ""))


func find_conflict(action_name: String, keycode: int) -> String:
	var scope: String = get_action_scope(action_name)
	for other in ACTION_DEFS.keys():
		if other == action_name:
			continue
		if get_action_scope(other) != scope:
			continue
		if get_primary_keycode(other) == keycode:
			return other
	return ""


func rebind_action(action_name: String, keycode: int, allow_swap: bool = false, save_after: bool = true) -> Dictionary:
	ensure_registered()
	if not ACTION_DEFS.has(action_name):
		return {"ok": false, "reason": "Unknown action: " + action_name, "conflict": ""}
	if keycode in RESERVED_DEV_KEYS or keycode == 0:
		return {"ok": false, "reason": "Key reserved by developer harness.", "conflict": ""}

	var old_kc: int = get_primary_keycode(action_name)
	var conflict_act: String = find_conflict(action_name, keycode)
	if conflict_act != "":
		if not allow_swap:
			return {
				"ok": false,
				"reason": "Already bound to %s." % get_action_label(conflict_act),
				"conflict": conflict_act,
			}
		if old_kc != 0:
			_set_primary_key(conflict_act, old_kc)

	_set_primary_key(action_name, keycode)
	if save_after:
		save_bindings()
	bindings_changed.emit()
	return {"ok": true, "reason": "", "conflict": conflict_act}


func reset_to_defaults(save_after: bool = true) -> void:
	ensure_registered()
	for act_name in ACTION_DEFS.keys():
		var def: Dictionary = ACTION_DEFS[act_name]
		InputMap.action_erase_events(act_name)
		for kc in def["defaults"]:
			_add_key_event(act_name, int(kc))
	if save_after:
		save_bindings()
	bindings_changed.emit()


func save_bindings(path: String = DEFAULT_CONFIG_PATH) -> Error:
	var cfg := ConfigFile.new()
	for act_name in ACTION_DEFS.keys():
		cfg.set_value("input", act_name, get_primary_keycode(act_name))
	return cfg.save(path)


func load_bindings(path: String = DEFAULT_CONFIG_PATH) -> Error:
	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	if err != OK:
		return err
	var changed: bool = false
	for act_name in ACTION_DEFS.keys():
		if cfg.has_section_key("input", act_name):
			var kc: int = int(cfg.get_value("input", act_name, 0))
			if kc != 0 and not (kc in RESERVED_DEV_KEYS):
				_set_primary_key(act_name, kc)
				changed = true
	if changed:
		bindings_changed.emit()
	return OK
