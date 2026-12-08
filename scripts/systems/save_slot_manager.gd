class_name SaveSlotManager
extends RefCounted

## Phase 6 Versioned Save Slot Manager & Title -> World launch handoff.
## Supports Autosave + 3 Manual Slots under user://saves/, plus legacy
## user://detour_world_delta.json Continue detection.

const SAVE_DIR := "user://saves"
const LEGACY_PATH := "user://detour_world_delta.json"
const SLOT_IDS: Array = ["autosave", "slot_1", "slot_2", "slot_3"]
const SLOT_LABELS: Dictionary = {
	"autosave": "FIELD AUTOSAVE",
	"slot_1": "FIELD LOG SLOT I",
	"slot_2": "FIELD LOG SLOT II",
	"slot_3": "FIELD LOG SLOT III",
	"legacy": "QUICK SAVE LOG",
}

## Static scene-transition launch descriptor consumed once by CascadeWorldBuilder._ready()
static var pending_launch: Dictionary = {}


static func get_slot_path(slot_id: String) -> String:
	if slot_id == "legacy":
		return LEGACY_PATH
	return SAVE_DIR.path_join("%s.json" % slot_id)


static func save_to_slot(slot_id: String, world: CascadeWorldBuilder) -> Dictionary:
	if world == null:
		return {"ok": false, "message": "No active world to save."}
	if not DirAccess.dir_exists_absolute(SAVE_DIR):
		DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var path := get_slot_path(slot_id)
	var res := world.save_world_snapshot(path)
	if bool(res.get("ok", false)):
		res["slot_id"] = slot_id
		res["message"] = "Saved to %s." % String(SLOT_LABELS.get(slot_id, slot_id.to_upper()))
	return res


static func load_slot_into_world(slot_id: String, world: CascadeWorldBuilder) -> Dictionary:
	if world == null:
		return {"ok": false, "message": "No active world."}
	return world.load_world_snapshot(get_slot_path(slot_id))


static func delete_slot(slot_id: String) -> bool:
	var path := get_slot_path(slot_id)
	if not FileAccess.file_exists(path):
		return false
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK


static func read_slot_summary(slot_id: String) -> Dictionary:
	var path := get_slot_path(slot_id)
	var out := {
		"slot_id": slot_id,
		"label": String(SLOT_LABELS.get(slot_id, slot_id.to_upper())),
		"exists": false,
		"path": path,
		"modified_unix": 0,
		"timestamp_iso": "",
		"schema_version": 0,
		"world_seed": 4041994,
		"day_index": 0,
		"date_str": "OCT 24, 1998",
		"time_str": "17:42",
		"weather_str": "HEAVY RAIN",
		"utm_x": 0.0,
		"utm_z": 0.0,
		"relays_online": 0,
		"playtime_sec": 0.0,
		"finale_stage": "exploration",
	}
	if not FileAccess.file_exists(path):
		return out
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return out
	var d: Dictionary = parsed
	if absf(float(d.get("world_size_m", 32000.0)) - WorldBlueprint.WORLD_SIZE) > 1.0:
		return out

	out["exists"] = true
	out["modified_unix"] = FileAccess.get_modified_time(path)
	out["timestamp_iso"] = String(d.get("saved_timestamp_iso", ""))
	out["schema_version"] = int(d.get("schema_version", 1))
	out["world_seed"] = int(d.get("world_seed", 4041994))
	out["playtime_sec"] = float(d.get("playtime_sec", 0.0))
	var towers: Dictionary = d.get("activated_towers", {}) if d.get("activated_towers", {}) is Dictionary else {}
	out["relays_online"] = towers.size()
	var cs: Dictionary = d.get("clock_state", {}) if d.get("clock_state", {}) is Dictionary else {}
	out["day_index"] = int(cs.get("day_index", 0))
	out["date_str"] = String(cs.get("date_str", "DAY %d" % (int(cs.get("day_index", 0)) + 1)))
	out["time_str"] = String(cs.get("time_str", "17:42"))
	out["weather_str"] = String(cs.get("weather_str", "OVERCAST"))
	var ps: Dictionary = d.get("player_state", {}) if d.get("player_state", {}) is Dictionary else {}
	if ps.has("world_pos") and ps["world_pos"] is Array and (ps["world_pos"] as Array).size() >= 3:
		var wp: Array = ps["world_pos"]
		out["utm_x"] = float(wp[0])
		out["utm_z"] = float(wp[2])
	var fs: Dictionary = d.get("finale_state", {}) if d.get("finale_state", {}) is Dictionary else {}
	out["finale_stage"] = String(fs.get("stage", "exploration"))
	return out


static func list_all_slots(include_legacy_if_present: bool = true) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for sid in SLOT_IDS:
		out.append(read_slot_summary(String(sid)))
	if include_legacy_if_present:
		var leg := read_slot_summary("legacy")
		if bool(leg["exists"]):
			out.append(leg)
	return out


static func get_most_recent_slot() -> Dictionary:
	var best: Dictionary = {}
	var best_ts: int = -1
	for info in list_all_slots(true):
		if not bool(info["exists"]):
			continue
		var ts: int = int(info["modified_unix"])
		if ts > best_ts:
			best_ts = ts
			best = info
	return best


static func format_playtime(sec: float) -> String:
	var s := maxi(0, int(sec))
	var hrs := s / 3600
	var mins := (s % 3600) / 60
	if hrs > 0:
		return "%dh %02dm" % [hrs, mins]
	return "%dm %02ds" % [mins, s % 60]
