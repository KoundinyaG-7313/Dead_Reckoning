class_name BiomeParameters
extends RefCounted

# Typed contract describing a biome entry in BiomeRegistry.
# Ownership: constructed once by BiomeRegistry and exposed as read-only snapshots.

var id: int = 0
var family: int = 0
var code: String = ""
var display_name: String = ""
var map_color: Color = Color.WHITE
var tree_density: float = 0.0
var deadwood: float = 0.0
var undergrowth: float = 0.0
var anomaly: float = 0.0
var elev: float = 0.0
var moisture: float = 0.0
var blight: float = 0.0
var splat: PackedFloat32Array = PackedFloat32Array()
var tree_weights: Array = []
var rock_prob: float = 0.24
var stump_bias: float = 0.28
var is_dry_infected: bool = false
var radio_bonus: float = 0.0
var surface_tag: String = "forest"


static func from_dict(d: Dictionary) -> BiomeParameters:
	var b := BiomeParameters.new()
	b.id = int(d.get("id", 0))
	b.family = int(d.get("family", 0))
	b.code = String(d.get("code", ""))
	b.display_name = String(d.get("name", ""))
	b.map_color = d.get("color", Color.WHITE) as Color
	b.tree_density = clampf(float(d.get("tree_density", 0.0)), 0.0, 1.0)
	b.deadwood = clampf(float(d.get("deadwood", 0.0)), 0.0, 1.0)
	b.undergrowth = clampf(float(d.get("undergrowth", 0.0)), 0.0, 1.0)
	b.anomaly = clampf(float(d.get("anomaly", 0.0)), 0.0, 1.0)
	b.elev = clampf(float(d.get("elev", 0.0)), 0.0, 1.0)
	b.moisture = clampf(float(d.get("moist", 0.0)), 0.0, 1.0)
	b.blight = clampf(float(d.get("blight", 0.0)), 0.0, 1.0)
	var sp_raw: Array = d.get("splat", [])
	b.splat.resize(8)
	for i in range(8):
		b.splat[i] = float(sp_raw[i]) if i < sp_raw.size() else 0.0
	b.tree_weights = (d.get("tree_weights", []) as Array).duplicate(true)
	b.rock_prob = clampf(float(d.get("rock_prob", 0.24)), 0.0, 1.0)
	b.stump_bias = clampf(float(d.get("stump_bias", 0.28)), 0.0, 1.0)
	b.is_dry_infected = bool(d.get("is_dry_infected", false))
	b.radio_bonus = float(d.get("radio_bonus", 0.0))
	b.surface_tag = String(d.get("surface_tag", "forest"))
	return b


func to_dict() -> Dictionary:
	var sp_arr: Array = []
	for i in range(splat.size()):
		sp_arr.append(splat[i])
	return {
		"id": id,
		"family": family,
		"code": code,
		"name": display_name,
		"color": map_color,
		"tree_density": tree_density,
		"deadwood": deadwood,
		"undergrowth": undergrowth,
		"anomaly": anomaly,
		"elev": elev,
		"moist": moisture,
		"blight": blight,
		"splat": sp_arr,
		"tree_weights": tree_weights.duplicate(true),
		"rock_prob": rock_prob,
		"stump_bias": stump_bias,
		"is_dry_infected": is_dry_infected,
		"radio_bonus": radio_bonus,
		"surface_tag": surface_tag,
	}


func is_valid() -> bool:
	return id >= 0 and id < BiomeRegistry.COUNT and code != "" and splat.size() == 8 and is_finite(blight)
