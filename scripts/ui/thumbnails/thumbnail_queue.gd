class_name UIThumbnailQueue
extends RefCounted

# Deduplicated item thumbnail request queue, cache, and SVG fallback resolver.

const FALLBACK_SVG: Dictionary = {
	"flashlight": "flashlight.svg",
	"ration": "cross.svg",
	"water": "droplets.svg",
	"canteen": "droplets.svg",
	"medkit": "cross.svg",
	"bandage": "cross.svg",
	"splint": "cross.svg",
	"antibiotics": "cross.svg",
	"electrolytes": "cross.svg",
	"hand_warmer": "flame.svg",
	"purification_tabs": "droplets.svg",
	"water_filter": "droplets.svg",
	"camp_stove": "flame.svg",
	"stove_fuel": "fuel.svg",
	"flare": "flame.svg",
	"battery": "battery-charging.svg",
	"compass": "compass.svg",
	"radio": "radio.svg",
	"knife": "wrench.svg",
	"tools": "wrench.svg",
	"mechanic_tools": "wrench.svg",
	"repair_kit": "wrench.svg",
	"diesel": "fuel.svg",
	"rucksack": "backpack.svg",
	"duffel": "luggage.svg",
}

var cache: Dictionary = {}
var queue: Array[Dictionary] = []
var inflight: Dictionary = {}
var wait_frames: int = 0


func enqueue(iid: String) -> void:
	if iid == "" or cache.has(iid) or not ItemRegistry.has_item(iid):
		return
	for q in queue:
		if String(q.get("id", "")) == iid:
			return
	if String(inflight.get("id", "")) == iid:
		return
	queue.append({"id": iid})


func get_icon(iid: String) -> Texture2D:
	if cache.has(iid):
		return cache[iid] as Texture2D
	enqueue(iid)
	var svg_name: String = String(FALLBACK_SVG.get(iid, "backpack.svg"))
	return DetourUITheme.icon_tex(svg_name)


func clear_pending() -> void:
	queue.clear()
