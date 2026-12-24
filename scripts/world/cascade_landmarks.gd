class_name CascadeLandmarks
extends RefCounted

# Public compatibility facade delegating landmark construction to CascadeLandmarkFactory.
# Builders, construction helpers, dressing, storytelling, and loot live under res://scripts/world/landmarks/.

const CAMP_GEAR_POOL: Array[String] = LandmarkLootTables.CAMP_GEAR_POOL
const MEDICAL_LOOT_POOL: Array[String] = LandmarkLootTables.MEDICAL_LOOT_POOL
const CAMPCRAFT_LOOT_POOL: Array[String] = LandmarkLootTables.CAMPCRAFT_LOOT_POOL
const ALPINE_GEAR_POOL: Array[String] = LandmarkLootTables.ALPINE_GEAR_POOL


static func build_landmark(site: Dictionary, sampler: TerrainSampler, assets: CascadeAssetBank) -> Dictionary:
	return CascadeLandmarkFactory.build_landmark(site, sampler, assets)
