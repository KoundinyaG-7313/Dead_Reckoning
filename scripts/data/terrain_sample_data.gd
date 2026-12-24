class_name TerrainSampleData
extends RefCounted

# Typed contract for a single deterministic terrain sample emitted by TerrainSampler.
# Ownership: created per query by TerrainSampler and treated as immutable once returned.

var height: float = 0.0
var biome_id: int = 0
var base_biome_id: int = 0
var enclave_weight: float = 0.0
var anomaly: float = 0.0
var road_dist: float = 1e6
var road_signed: float = 999.0
var road_kind: int = -1
var road_hw: float = 0.0
var power_dist: float = 1e6
var river_dist: float = 1e6
var river_half_width: float = 0.0
var river_water_y: float = -1000.0
var site_weight: float = 0.0


static func from_dict(d: Dictionary) -> TerrainSampleData:
	var s := TerrainSampleData.new()
	s.height = float(d.get("height", 0.0))
	s.biome_id = int(d.get("biome_id", 0))
	s.base_biome_id = int(d.get("base_biome_id", 0))
	s.enclave_weight = float(d.get("enclave_weight", 0.0))
	s.anomaly = float(d.get("anomaly", 0.0))
	s.road_dist = float(d.get("road_dist", 1e6))
	s.road_signed = float(d.get("road_signed", 999.0))
	s.road_kind = int(d.get("road_kind", -1))
	s.road_hw = float(d.get("road_hw", 0.0))
	s.power_dist = float(d.get("power_dist", 1e6))
	s.river_dist = float(d.get("river_dist", 1e6))
	s.river_half_width = float(d.get("river_half_width", 0.0))
	s.river_water_y = float(d.get("river_water_y", -1000.0))
	s.site_weight = float(d.get("site_weight", 0.0))
	return s


func to_dict() -> Dictionary:
	return {
		"height": height,
		"biome_id": biome_id,
		"base_biome_id": base_biome_id,
		"enclave_weight": enclave_weight,
		"anomaly": anomaly,
		"road_dist": road_dist,
		"road_signed": road_signed,
		"road_kind": road_kind,
		"road_hw": road_hw,
		"power_dist": power_dist,
		"river_dist": river_dist,
		"river_half_width": river_half_width,
		"river_water_y": river_water_y,
		"site_weight": site_weight,
	}


func is_valid() -> bool:
	return (
		is_finite(height)
		and is_finite(enclave_weight)
		and is_finite(anomaly)
		and is_finite(road_dist)
		and is_finite(road_signed)
		and is_finite(road_hw)
		and is_finite(power_dist)
		and is_finite(river_dist)
		and is_finite(river_half_width)
		and is_finite(river_water_y)
		and is_finite(site_weight)
		and biome_id >= 0
		and biome_id < BiomeRegistry.COUNT
		and base_biome_id >= 0
		and base_biome_id < BiomeRegistry.COUNT
	)


func is_on_road() -> bool:
	return road_kind >= 0 and road_dist < road_hw


func is_in_river() -> bool:
	return river_half_width > 0.0 and river_dist < river_half_width * 1.15
