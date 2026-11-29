class_name BiomeRegistry
extends RefCounted

enum Family {
	SUNKEN_TIMBER = 0,
	ASH_DEADWOOD = 1,
	INDUSTRIAL_RAIL = 2,
	HIGH_RIDGE = 3,
	QUARANTINE_SUBSURFACE = 4,
}

enum Id {
	# Original 20 biomes (indices 0..19 preserved)
	HEMLOCK_HOLLOW = 0,
	CEDAR_FOG_BOTTOM = 1,
	ALDER_SLOUGH = 2,
	MOSS_CREEK_BASIN = 3,
	BURN_SCAR = 4,
	MYCORRHIZAL_SINKHOLE = 5,
	PALE_BONEWOOD = 6,
	SULFUR_RAVINE = 7,
	LUMBER_MILL_GROUNDS = 8,
	RAIL_SPUR_YARD = 9,
	QUARRY_CUT = 10,
	LOGGING_DEPOT = 11,
	GRANITE_ESCARPMENT = 12,
	WINDFALL_SADDLE = 13,
	SUBALPINE_CREST = 14,
	LOOKOUT_RIDGE = 15,
	QUARANTINE_PERIMETER = 16,
	TELEMETRY_SWATH = 17,
	CULVERT_DRAIN = 18,
	GREEN_ISLAND = 19,
	# Phase 1 expansion: 12 new biomes (indices 20..31)
	OLD_GROWTH_CATHEDRAL = 20,
	BEAVER_BACKWATER = 21,
	COBBLE_GRAVEL_BAR = 22,
	FERN_RAVINE = 23,
	ASH_DUST_FLATS = 24,
	PETRIFIED_TIMBER_STAND = 25,
	FISSURE_SCAR = 26,
	TALUS_SCREE_SLOPE = 27,
	FROST_MEADOW = 28,
	BASALT_RIM_CLIFF = 29,
	CLEARCUT_STUMPFIELD = 30,
	CHEMICAL_RETENTION_BASIN = 31,
}

const COUNT: int = 32

# Default tree species cumulative weights: [threshold, bucket_name]
const _TREES_DEFAULT: Array = [[0.72, "pine"], [0.86, "normal"], [0.93, "birch"], [1.0, "dead"]]
const _TREES_BURN: Array = [[0.76, "dead_char"], [0.92, "quiver"], [1.0, "dead"]]
const _TREES_PALE: Array = [[0.78, "dead_pale"], [0.90, "dead"], [1.0, "birch"]]
const _TREES_ROT: Array = [[0.46, "quiver"], [0.80, "dead"], [1.0, "dead_pale"]]
const _TREES_SLOUGH: Array = [[0.42, "normal"], [0.72, "quiver"], [0.88, "dead"], [1.0, "birch"]]
const _TREES_WINDFALL: Array = [[0.40, "pine"], [0.82, "dead"], [1.0, "normal"]]
const _TREES_RIDGE: Array = [[0.62, "pine"], [0.82, "birch"], [1.0, "dead"]]
const _TREES_GREEN: Array = [[0.78, "pine"], [0.92, "birch"], [1.0, "normal"]]
const _TREES_CATHEDRAL: Array = [[0.84, "pine"], [0.95, "normal"], [1.0, "birch"]]
const _TREES_ASH_FLATS: Array = [[0.62, "dead_char"], [0.88, "dead_pale"], [1.0, "dead"]]
const _TREES_PETRIFIED: Array = [[0.82, "dead_pale"], [0.96, "dead"], [1.0, "dead_char"]]
const _TREES_CLEARCUT: Array = [[0.45, "dead"], [0.75, "birch"], [1.0, "pine"]]

# Immutable specs table initialized once on owner thread (safe for WorkerThreadPool reads)
# splat order: [mud, leaf, rock, wet, ash, myco, asphalt, gravel]
static var _SPECS: Array[Dictionary] = []


static func _make_spec(
	p_id: int,
	p_family: int,
	p_code: String,
	p_name: String,
	p_color: Color,
	p_tree: float,
	p_deadwood: float,
	p_undergrowth: float,
	p_anomaly: float,
	p_elev: float,
	p_moist: float,
	p_blight: float,
	p_splat: Array,
	p_trees: Array,
	p_rock_prob: float = 0.24,
	p_stump_bias: float = 0.28,
	p_dry_infected: bool = false,
	p_radio_bonus: float = 0.0,
	p_surface_tag: String = "forest"
) -> Dictionary:
	return {
		"id": p_id,
		"family": p_family,
		"code": p_code,
		"name": p_name,
		"color": p_color,
		"tree_density": p_tree,
		"deadwood": p_deadwood,
		"undergrowth": p_undergrowth,
		"anomaly": p_anomaly,
		"elev": p_elev,
		"moist": p_moist,
		"blight": p_blight,
		"splat": p_splat,
		"tree_weights": p_trees,
		"rock_prob": p_rock_prob,
		"stump_bias": p_stump_bias,
		"is_dry_infected": p_dry_infected,
		"radio_bonus": p_radio_bonus,
		"surface_tag": p_surface_tag,
	}


static func _ensure_init() -> void:
	if not _SPECS.is_empty():
		return
	_SPECS = [
		# 0..3: Sunken Timberlands
		_make_spec(Id.HEMLOCK_HOLLOW, Family.SUNKEN_TIMBER, "hemlock_hollow", "Deep Hemlock Hollow", Color(0.11, 0.27, 0.16), 1.0, 0.12, 0.90, 0.05, 0.35, 0.58, 0.12, [0.08, 0.34, 0.05, 0.38, 0.0, 0.0, 0.0, 0.0], _TREES_DEFAULT, 0.24, 0.28, false, 0.0, "forest"),
		_make_spec(Id.CEDAR_FOG_BOTTOM, Family.SUNKEN_TIMBER, "cedar_fog_bottom", "Fog Cedar Bottom", Color(0.08, 0.23, 0.18), 0.92, 0.18, 1.0, 0.10, 0.22, 0.78, 0.18, [0.22, 0.56, 0.05, 0.52, 0.0, 0.0, 0.0, 0.0], _TREES_DEFAULT, 0.24, 0.28, false, -0.05, "forest"),
		_make_spec(Id.ALDER_SLOUGH, Family.SUNKEN_TIMBER, "alder_slough", "Flooded Alder Slough", Color(0.14, 0.29, 0.25), 0.55, 0.36, 0.85, 0.18, 0.14, 0.92, 0.22, [0.68, 0.24, 0.05, 0.85, 0.0, 0.0, 0.0, 0.0], _TREES_SLOUGH, 0.24, 0.28, false, -0.05, "mud"),
		_make_spec(Id.MOSS_CREEK_BASIN, Family.SUNKEN_TIMBER, "moss_creek_basin", "Moss-Choked Creek Basin", Color(0.15, 0.34, 0.20), 0.85, 0.15, 0.95, 0.08, 0.26, 0.72, 0.10, [0.22, 0.56, 0.05, 0.52, 0.0, 0.0, 0.0, 0.0], _TREES_DEFAULT, 0.24, 0.28, false, 0.0, "forest"),

		# 4..7: Ash & Deadwood Barrens
		_make_spec(Id.BURN_SCAR, Family.ASH_DEADWOOD, "burn_scar", "Blackened Burn Scar", Color(0.24, 0.20, 0.19), 0.38, 0.96, 0.14, 0.62, 0.42, 0.28, 0.80, [0.38, 0.12, 0.05, 0.14, 0.90, 0.0, 0.0, 0.0], _TREES_BURN, 0.28, 0.42, true, -0.10, "ash"),
		_make_spec(Id.MYCORRHIZAL_SINKHOLE, Family.ASH_DEADWOOD, "mycorrhizal_sinkhole", "Mycorrhizal Rot Sinkhole", Color(0.36, 0.21, 0.27), 0.30, 0.92, 0.22, 0.95, 0.20, 0.66, 0.96, [0.72, 0.18, 0.05, 0.78, 0.25, 0.92, 0.0, 0.0], _TREES_ROT, 0.24, 0.30, false, -0.35, "mud"),
		_make_spec(Id.PALE_BONEWOOD, Family.ASH_DEADWOOD, "pale_bonewood", "Pale Stripped Bonewood", Color(0.45, 0.43, 0.39), 0.52, 0.90, 0.18, 0.74, 0.50, 0.38, 0.76, [0.26, 0.20, 0.16, 0.12, 0.74, 0.0, 0.0, 0.0], _TREES_PALE, 0.30, 0.32, true, -0.15, "ash"),
		_make_spec(Id.SULFUR_RAVINE, Family.ASH_DEADWOOD, "sulfur_ravine", "Sulfur Drainage Ravine", Color(0.42, 0.38, 0.20), 0.26, 0.94, 0.12, 0.88, 0.18, 0.82, 0.90, [0.65, 0.10, 0.22, 0.84, 0.0, 0.80, 0.0, 0.0], _TREES_ROT, 0.34, 0.28, false, -0.25, "mud"),

		# 8..11: Industrial & Rail Corridors
		_make_spec(Id.LUMBER_MILL_GROUNDS, Family.INDUSTRIAL_RAIL, "lumber_mill", "Overgrown Lumber Mill", Color(0.42, 0.31, 0.22), 0.22, 0.40, 0.48, 0.25, 0.28, 0.48, 0.35, [0.42, 0.16, 0.38, 0.46, 0.0, 0.0, 0.0, 0.55], _TREES_DEFAULT, 0.24, 0.45, false, 0.0, "gravel"),
		_make_spec(Id.RAIL_SPUR_YARD, Family.INDUSTRIAL_RAIL, "rail_spur_yard", "Rusted Spur Rail Yard", Color(0.37, 0.33, 0.31), 0.28, 0.35, 0.52, 0.20, 0.30, 0.45, 0.30, [0.42, 0.16, 0.38, 0.46, 0.0, 0.0, 0.0, 0.55], _TREES_DEFAULT, 0.28, 0.28, false, 0.0, "gravel"),
		_make_spec(Id.QUARRY_CUT, Family.INDUSTRIAL_RAIL, "quarry_cut", "Gravel Quarry Cut", Color(0.48, 0.48, 0.46), 0.12, 0.45, 0.20, 0.30, 0.44, 0.24, 0.32, [0.12, 0.06, 0.84, 0.32, 0.0, 0.0, 0.0, 0.45], _TREES_DEFAULT, 0.72, 0.20, false, 0.10, "rock"),
		_make_spec(Id.LOGGING_DEPOT, Family.INDUSTRIAL_RAIL, "logging_depot", "Abandoned Logging Depot", Color(0.36, 0.27, 0.19), 0.34, 0.30, 0.55, 0.15, 0.36, 0.46, 0.24, [0.42, 0.16, 0.38, 0.46, 0.0, 0.0, 0.0, 0.55], _TREES_DEFAULT, 0.24, 0.45, false, 0.05, "gravel"),

		# 12..15: High Ridge & Watch Chain
		_make_spec(Id.GRANITE_ESCARPMENT, Family.HIGH_RIDGE, "granite_escarpment", "Granitic Escarpment", Color(0.39, 0.42, 0.45), 0.24, 0.38, 0.22, 0.18, 0.84, 0.22, 0.20, [0.12, 0.06, 0.84, 0.32, 0.0, 0.0, 0.0, 0.0], _TREES_RIDGE, 0.72, 0.20, false, 0.20, "rock"),
		_make_spec(Id.WINDFALL_SADDLE, Family.HIGH_RIDGE, "windfall_saddle", "Windfall Saddle", Color(0.24, 0.32, 0.22), 0.58, 0.56, 0.62, 0.22, 0.64, 0.44, 0.34, [0.22, 0.66, 0.12, 0.36, 0.0, 0.0, 0.0, 0.0], _TREES_WINDFALL, 0.28, 0.36, false, 0.10, "forest"),
		_make_spec(Id.SUBALPINE_CREST, Family.HIGH_RIDGE, "subalpine_crest", "Sub-Alpine Scrub Crest", Color(0.30, 0.39, 0.34), 0.42, 0.40, 0.45, 0.15, 0.92, 0.34, 0.16, [0.16, 0.32, 0.46, 0.28, 0.0, 0.0, 0.0, 0.0], _TREES_RIDGE, 0.44, 0.24, false, 0.25, "rock"),
		_make_spec(Id.LOOKOUT_RIDGE, Family.HIGH_RIDGE, "lookout_ridge", "Fire-Lookout Ridge", Color(0.27, 0.38, 0.26), 0.66, 0.25, 0.56, 0.12, 0.74, 0.36, 0.18, [0.16, 0.32, 0.46, 0.28, 0.0, 0.0, 0.0, 0.0], _TREES_RIDGE, 0.34, 0.28, false, 0.25, "forest"),

		# 16..19: Quarantine, Utility & Enclave Zones
		_make_spec(Id.QUARANTINE_PERIMETER, Family.QUARANTINE_SUBSURFACE, "quarantine_perimeter", "Breached Quarantine Perimeter", Color(0.45, 0.28, 0.18), 0.45, 0.42, 0.50, 0.40, 0.38, 0.42, 0.42, [0.46, 0.14, 0.44, 0.52, 0.0, 0.0, 0.25, 0.0], _TREES_DEFAULT, 0.32, 0.28, false, -0.05, "gravel"),
		_make_spec(Id.TELEMETRY_SWATH, Family.QUARANTINE_SUBSURFACE, "telemetry_swath", "Telemetry Power-Line Swath", Color(0.22, 0.32, 0.24), 0.20, 0.35, 0.80, 0.46, 0.48, 0.46, 0.38, [0.36, 0.44, 0.18, 0.42, 0.0, 0.18, 0.0, 0.0], _TREES_DEFAULT, 0.24, 0.34, false, 0.05, "forest"),
		_make_spec(Id.CULVERT_DRAIN, Family.QUARANTINE_SUBSURFACE, "culvert_drain", "Collapsed Culvert Drain", Color(0.27, 0.30, 0.33), 0.48, 0.52, 0.64, 0.58, 0.28, 0.68, 0.54, [0.74, 0.16, 0.22, 0.88, 0.0, 0.26, 0.0, 0.0], _TREES_SLOUGH, 0.36, 0.28, false, -0.20, "mud"),
		_make_spec(Id.GREEN_ISLAND, Family.QUARANTINE_SUBSURFACE, "green_island", "Protected Green Island Enclave", Color(0.16, 0.48, 0.22), 0.96, 0.04, 0.96, 0.0, 0.44, 0.64, 0.0, [0.08, 0.34, 0.05, 0.38, 0.0, 0.0, 0.0, 0.0], _TREES_GREEN, 0.18, 0.18, false, 0.15, "forest"),

		# 20..23: New Sunken Timber & Waterlands
		_make_spec(Id.OLD_GROWTH_CATHEDRAL, Family.SUNKEN_TIMBER, "old_growth_cathedral", "Old-Growth Spruce Cathedral", Color(0.07, 0.22, 0.13), 0.72, 0.08, 0.32, 0.14, 0.34, 0.62, 0.08, [0.10, 0.64, 0.04, 0.46, 0.0, 0.0, 0.0, 0.0], _TREES_CATHEDRAL, 0.16, 0.20, false, -0.05, "forest"),
		_make_spec(Id.BEAVER_BACKWATER, Family.SUNKEN_TIMBER, "beaver_backwater", "Flooded Beaver Backwater", Color(0.12, 0.32, 0.30), 0.40, 0.54, 0.78, 0.16, 0.12, 0.96, 0.18, [0.80, 0.22, 0.04, 0.94, 0.0, 0.0, 0.0, 0.0], _TREES_SLOUGH, 0.22, 0.38, false, 0.0, "water"),
		_make_spec(Id.COBBLE_GRAVEL_BAR, Family.SUNKEN_TIMBER, "cobble_gravel_bar", "Braided River Gravel Bar", Color(0.46, 0.48, 0.47), 0.14, 0.26, 0.18, 0.06, 0.16, 0.76, 0.08, [0.18, 0.05, 0.56, 0.62, 0.0, 0.0, 0.0, 0.82], _TREES_SLOUGH, 0.62, 0.22, false, 0.25, "gravel"),
		_make_spec(Id.FERN_RAVINE, Family.SUNKEN_TIMBER, "fern_ravine", "Wet Sword-Fern Ravine", Color(0.10, 0.33, 0.16), 0.86, 0.24, 1.0, 0.12, 0.28, 0.84, 0.14, [0.34, 0.68, 0.18, 0.74, 0.0, 0.0, 0.0, 0.0], _TREES_DEFAULT, 0.38, 0.28, false, -0.10, "forest"),

		# 24..26: New Dry Blight & Fault Barrens (Primary Phase 10 Tendril Habitats)
		_make_spec(Id.ASH_DUST_FLATS, Family.ASH_DEADWOOD, "ash_dust_flats", "Desiccated Ash Flats", Color(0.32, 0.30, 0.29), 0.16, 0.98, 0.04, 0.82, 0.36, 0.16, 0.92, [0.18, 0.04, 0.14, 0.06, 0.96, 0.08, 0.0, 0.18], _TREES_ASH_FLATS, 0.26, 0.54, true, -0.18, "ash"),
		_make_spec(Id.PETRIFIED_TIMBER_STAND, Family.ASH_DEADWOOD, "petrified_timber_stand", "Brittle Petrified Stand", Color(0.52, 0.50, 0.45), 0.74, 0.96, 0.08, 0.78, 0.48, 0.22, 0.86, [0.16, 0.10, 0.28, 0.08, 0.84, 0.06, 0.0, 0.14], _TREES_PETRIFIED, 0.32, 0.34, true, -0.15, "ash"),
		_make_spec(Id.FISSURE_SCAR, Family.ASH_DEADWOOD, "fissure_scar", "Geothermic Fault Fissure", Color(0.28, 0.18, 0.22), 0.18, 0.95, 0.08, 0.96, 0.42, 0.40, 0.98, [0.32, 0.04, 0.68, 0.36, 0.72, 0.65, 0.0, 0.0], _TREES_ROT, 0.58, 0.24, false, -0.35, "rock"),

		# 27..29: New High Country & Alpine Rim
		_make_spec(Id.TALUS_SCREE_SLOPE, Family.HIGH_RIDGE, "talus_scree_slope", "Loose Basalt Talus Slope", Color(0.42, 0.43, 0.46), 0.08, 0.20, 0.10, 0.16, 0.82, 0.20, 0.14, [0.08, 0.04, 0.92, 0.24, 0.0, 0.0, 0.0, 0.64], _TREES_RIDGE, 0.78, 0.12, false, 0.20, "rock"),
		_make_spec(Id.FROST_MEADOW, Family.HIGH_RIDGE, "frost_meadow", "Sub-Alpine Frost Meadow", Color(0.36, 0.45, 0.38), 0.18, 0.16, 0.76, 0.10, 0.88, 0.42, 0.10, [0.14, 0.48, 0.24, 0.34, 0.0, 0.0, 0.0, 0.0], _TREES_RIDGE, 0.26, 0.16, false, 0.35, "forest"),
		_make_spec(Id.BASALT_RIM_CLIFF, Family.HIGH_RIDGE, "basalt_rim_cliff", "Cascade Rim Escarpment", Color(0.24, 0.26, 0.30), 0.06, 0.28, 0.08, 0.12, 0.96, 0.24, 0.10, [0.06, 0.04, 0.96, 0.30, 0.0, 0.0, 0.0, 0.18], _TREES_RIDGE, 0.80, 0.10, false, 0.25, "rock"),

		# 30..31: New Human-Scarred & Exclusion Zones
		_make_spec(Id.CLEARCUT_STUMPFIELD, Family.INDUSTRIAL_RAIL, "clearcut_stumpfield", "Abandoned Clearcut", Color(0.38, 0.32, 0.22), 0.14, 0.88, 0.54, 0.24, 0.40, 0.44, 0.30, [0.46, 0.36, 0.18, 0.48, 0.08, 0.0, 0.0, 0.22], _TREES_CLEARCUT, 0.26, 0.78, false, 0.10, "mud"),
		_make_spec(Id.CHEMICAL_RETENTION_BASIN, Family.QUARANTINE_SUBSURFACE, "chemical_retention_basin", "Decommissioned Settling Pond", Color(0.30, 0.34, 0.24), 0.16, 0.68, 0.22, 0.62, 0.22, 0.86, 0.68, [0.76, 0.08, 0.36, 0.92, 0.14, 0.52, 0.16, 0.32], _TREES_ROT, 0.34, 0.24, false, -0.15, "water"),
	]


static func get_spec(biome_id: int) -> Dictionary:
	_ensure_init()
	var idx: int = clampi(biome_id, 0, _SPECS.size() - 1)
	return _SPECS[idx]


static func get_all_specs() -> Array[Dictionary]:
	_ensure_init()
	return _SPECS


static func classify_base_biome(
	elev_norm: float,
	moist: float,
	blight: float,
	human: float,
	region: float = 0.5,
	rim_factor: float = 0.0
) -> int:
	_ensure_init()

	# Authored rule: outer 64km Cascade boundary rim seals the basin in sheer basalt cliffs
	if rim_factor > 0.42:
		return Id.BASALT_RIM_CLIFF

	# Blight & Fault Barrens (region splits dry tendril habitats vs wet rot/fissures)
	if blight > 0.62:
		if blight > 0.86 and region > 0.68:
			return Id.FISSURE_SCAR
		if moist > 0.72 and elev_norm < 0.38:
			return Id.SULFUR_RAVINE
		if moist > 0.55 and elev_norm < 0.44:
			return Id.MYCORRHIZAL_SINKHOLE
		if moist < 0.34:
			return Id.ASH_DUST_FLATS if region < 0.52 else Id.BURN_SCAR
		if elev_norm > 0.48:
			return Id.PETRIFIED_TIMBER_STAND if region > 0.52 else Id.PALE_BONEWOOD
		return Id.BURN_SCAR

	# High Country & Alpine Ridges
	if elev_norm > 0.68:
		if elev_norm > 0.85:
			return Id.FROST_MEADOW if (moist > 0.38 and region > 0.48) else Id.SUBALPINE_CREST
		if human > 0.56 and elev_norm < 0.78:
			return Id.LOOKOUT_RIDGE
		if moist < 0.28 and region < 0.46:
			return Id.TALUS_SCREE_SLOPE
		if moist > 0.48:
			return Id.WINDFALL_SADDLE
		return Id.GRANITE_ESCARPMENT

	# Human-Scarred & Industrial Corridors
	if human > 0.66 and elev_norm < 0.56:
		if blight > 0.48 and moist > 0.62:
			return Id.CHEMICAL_RETENTION_BASIN
		if blight > 0.42:
			return Id.QUARANTINE_PERIMETER
		if elev_norm > 0.40 and moist < 0.34:
			return Id.QUARRY_CUT
		if region > 0.60:
			return Id.CLEARCUT_STUMPFIELD
		if moist < 0.48:
			return Id.LOGGING_DEPOT
		return Id.LUMBER_MILL_GROUNDS

	if elev_norm > 0.54:
		if blight > 0.44:
			return Id.WINDFALL_SADDLE
		return Id.LOOKOUT_RIDGE if human > 0.45 else Id.HEMLOCK_HOLLOW

	# Low/Mid Valley Sunken Timberlands & Waterlands (varied by regional noise)
	if moist > 0.84 and elev_norm < 0.28:
		return Id.BEAVER_BACKWATER if region > 0.48 else Id.ALDER_SLOUGH
	if moist > 0.72 and elev_norm < 0.24 and region < 0.32:
		return Id.COBBLE_GRAVEL_BAR
	if moist > 0.66:
		if elev_norm < 0.34:
			return Id.FERN_RAVINE if region > 0.56 else Id.CEDAR_FOG_BOTTOM
		return Id.MOSS_CREEK_BASIN
	if moist > 0.52 and elev_norm < 0.42:
		return Id.OLD_GROWTH_CATHEDRAL if region > 0.54 else Id.MOSS_CREEK_BASIN
	return Id.OLD_GROWTH_CATHEDRAL if region > 0.66 else Id.HEMLOCK_HOLLOW


## Weighted enclave selector for WorldBlueprint._generate_enclaves() (Step 2)
static func pick_enclave_profile(blight: float, elev: float, moist: float, rng: RandomNumberGenerator) -> Dictionary:
	_ensure_init()
	if blight > 0.56:
		# Guaranteed Green Island sanctuaries inside heavy blight
		return {
			"biome_id": Id.GREEN_ISLAND,
			"rad_a": rng.randf_range(160.0, 480.0),
			"height_delta": rng.randf_range(2.5, 9.0),
			"anomaly_delta": -1.0,
		}
	if elev > 0.68:
		var r_hi: float = rng.randf()
		if r_hi < 0.34:
			return {"biome_id": Id.TALUS_SCREE_SLOPE, "rad_a": rng.randf_range(110.0, 340.0), "height_delta": rng.randf_range(-4.0, 3.0), "anomaly_delta": 0.12}
		if r_hi < 0.66:
			return {"biome_id": Id.PETRIFIED_TIMBER_STAND, "rad_a": rng.randf_range(110.0, 360.0), "height_delta": rng.randf_range(-2.0, 4.0), "anomaly_delta": 0.68}
		return {"biome_id": Id.WINDFALL_SADDLE, "rad_a": rng.randf_range(100.0, 340.0), "height_delta": rng.randf_range(-4.0, 4.0), "anomaly_delta": 0.15}

	var roll: float = rng.randf()
	if roll < 0.18:
		return {"biome_id": Id.MYCORRHIZAL_SINKHOLE, "rad_a": rng.randf_range(120.0, 460.0), "height_delta": rng.randf_range(-14.0, -5.5), "anomaly_delta": 0.92}
	if roll < 0.33:
		return {"biome_id": Id.ASH_DUST_FLATS, "rad_a": rng.randf_range(140.0, 520.0), "height_delta": rng.randf_range(-3.0, 1.5), "anomaly_delta": 0.78}
	if roll < 0.46:
		return {"biome_id": Id.BURN_SCAR, "rad_a": rng.randf_range(130.0, 480.0), "height_delta": rng.randf_range(-3.0, 1.5), "anomaly_delta": 0.60}
	if roll < 0.58:
		return {"biome_id": Id.PALE_BONEWOOD, "rad_a": rng.randf_range(130.0, 440.0), "height_delta": rng.randf_range(-2.0, 5.0), "anomaly_delta": 0.75}
	if roll < 0.68:
		return {"biome_id": Id.FISSURE_SCAR, "rad_a": rng.randf_range(95.0, 310.0), "height_delta": rng.randf_range(-12.0, -4.5), "anomaly_delta": 0.95}
	if roll < 0.78:
		return {"biome_id": Id.CLEARCUT_STUMPFIELD, "rad_a": rng.randf_range(160.0, 540.0), "height_delta": rng.randf_range(-1.5, 2.0), "anomaly_delta": 0.18}
	if roll < 0.88 and moist > 0.42:
		return {"biome_id": Id.BEAVER_BACKWATER if rng.randf() < 0.5 else Id.ALDER_SLOUGH, "rad_a": rng.randf_range(120.0, 420.0), "height_delta": rng.randf_range(-6.5, -2.5), "anomaly_delta": 0.20}
	if roll < 0.94:
		return {"biome_id": Id.CHEMICAL_RETENTION_BASIN, "rad_a": rng.randf_range(90.0, 260.0), "height_delta": rng.randf_range(-6.0, -2.0), "anomaly_delta": 0.62}
	return {"biome_id": Id.CULVERT_DRAIN, "rad_a": rng.randf_range(80.0, 220.0), "height_delta": rng.randf_range(-7.0, -2.0), "anomaly_delta": 0.65}