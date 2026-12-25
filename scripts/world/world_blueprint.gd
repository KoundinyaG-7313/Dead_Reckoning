class_name WorldBlueprint
extends RefCounted

## Seeded 64 km x 64 km macro world layout generator and read-only spatial index.
## Pipeline order in _init():
##   1. Configure 11 immutable FastNoiseLite fields (domain warp, macro/ridge/detail height,
##      moisture, blight, fault vein, human activity, micro breakup, region split).
##   2. Trace 12 meandering rivers via gradient descent + flow bias and register segments.
##   3. Scatter up to 960 warped elliptical biome enclaves (including Green Islands).
##   4. Place major/minor structures (crash site, 10 gates with 1 northern mountain exit,
##      8 industrial hubs, 28 relays, 16 outposts, 24 worksites, 32 tunnel portals,
##      90 safe houses, 200 field camps, and Station HF-01 >= 21.8 km from Km 0).
##   5. Route paved highway, rail spur, dirt trails, and power lines via 250 m grid A* + MST.
##   6. Detect road/river intersections for bridges, then place corridor discoveries.
## Spatial buckets cover 512 m x 512 m cells; every feature is inserted into all overlapped
## cells padded beyond its maximum query reach so single-bucket point queries remain exact.

const WORLD_SIZE: float = 64000.0
const HALF_WORLD: float = WORLD_SIZE * 0.5
const CHUNK_SIZE: float = 128.0
const GRID_CHUNKS: int = int(WORLD_SIZE / CHUNK_SIZE) # 500x500 chunks
const BUCKET_SIZE: float = 512.0
const ROUTER_GRID: int = 256 # 250m cells over 64km (65,536 cells)
const RIM_START: float = HALF_WORLD * 0.87 # 27,840m
const RIM_WIDTH: float = HALF_WORLD - RIM_START # 4,160m

enum StructureKind {
	CRASH_SITE = 0,
	RELAY_TOWER = 1,
	INDUSTRIAL_HUB = 2,
	SAFE_HOUSE = 3,
	TUNNEL_PORTAL = 4,
	QUARANTINE_GATE = 5,
	CAMPSITE_OR_DECOY = 6,
	FINALE_CACHE = 7,
	BRIDGE = 8,
	# Expanded structures
	RANGER_OUTPOST = 9,
	FORESTRY_WORKSITE = 10,
	ABANDONED_VEHICLE = 11,
	ROAD_BARRICADE = 12,
	ISOLATED_DISCOVERY = 13,
}

enum SiteTier {
	MAJOR = 0,
	MINOR = 1,
}

enum RouteKind {
	HIGHWAY_PAVED,
	LOG_TRAIL_DIRT,
	RAIL_SPUR,
	POWER_LINE,
}

var world_seed: int = 4041994
var generation_ms: int = 0

# Thread-safe immutable noise fields configured during _init()
var noise_warp_x: FastNoiseLite
var noise_warp_z: FastNoiseLite
var noise_elev_macro: FastNoiseLite
var noise_elev_ridge: FastNoiseLite
var noise_elev_detail: FastNoiseLite
var noise_moisture: FastNoiseLite
var noise_blight: FastNoiseLite
var noise_fault_vein: FastNoiseLite
var noise_human: FastNoiseLite
var noise_micro: FastNoiseLite
var noise_region: FastNoiseLite

# Stored macro features
var enclaves: Array[Dictionary] = []
var structures: Array[Dictionary] = []
var routes: Array[Dictionary] = []
var river_paths: Array[Array] = []

# O(1) spatial hash buckets keyed by Vector2i(floor(x / BUCKET_SIZE), floor(z / BUCKET_SIZE))
var enclave_buckets: Dictionary = {}
var site_buckets: Dictionary = {}
var road_buckets: Dictionary = {}
var river_buckets: Dictionary = {}

var crash_site_pos: Vector3 = Vector3.ZERO
var finale_cache_pos: Vector3 = Vector3.ZERO
var secret_exit_gate_id: int = -1
var secret_exit_gate_pos: Vector3 = Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _astar_g := PackedFloat32Array()
var _astar_came := PackedInt32Array()
var _astar_stamp := PackedInt32Array()
var _astar_cur_stamp: int = 0


func _init(seed_val: int = 4041994) -> void:
	var t0: int = Time.get_ticks_msec()
	world_seed = seed_val
	_rng.seed = seed_val
	_setup_noises()
	_generate_rivers()
	_generate_enclaves()
	_place_structures()
	_route_networks()
	_detect_river_bridges()
	_place_corridor_discoveries()
	generation_ms = Time.get_ticks_msec() - t0


func _setup_noises() -> void:
	noise_warp_x = _make_noise(world_seed + 11, 0.00014, 2, FastNoiseLite.FRACTAL_FBM)
	noise_warp_z = _make_noise(world_seed + 29, 0.00014, 2, FastNoiseLite.FRACTAL_FBM)
	noise_elev_macro = _make_noise(world_seed + 47, 0.00009, 4, FastNoiseLite.FRACTAL_FBM)
	noise_elev_ridge = _make_noise(world_seed + 83, 0.00013, 4, FastNoiseLite.FRACTAL_RIDGED)
	noise_elev_detail = _make_noise(world_seed + 131, 0.0014, 3, FastNoiseLite.FRACTAL_FBM)
	noise_moisture = _make_noise(world_seed + 193, 0.00018, 3, FastNoiseLite.FRACTAL_FBM)
	noise_blight = _make_noise(world_seed + 257, 0.00020, 4, FastNoiseLite.FRACTAL_FBM)
	noise_fault_vein = _make_noise(world_seed + 311, 0.00032, 3, FastNoiseLite.FRACTAL_RIDGED)
	noise_human = _make_noise(world_seed + 401, 0.00024, 3, FastNoiseLite.FRACTAL_FBM)
	noise_micro = _make_noise(world_seed + 503, 0.0065, 2, FastNoiseLite.FRACTAL_FBM)
	noise_region = _make_noise(world_seed + 613, 0.000085, 3, FastNoiseLite.FRACTAL_FBM)


func _make_noise(s: int, freq: float, octaves: int, ftype: FastNoiseLite.FractalType) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = s
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_type = ftype
	n.fractal_octaves = octaves
	n.fractal_lacunarity = 2.05
	n.fractal_gain = 0.50
	return n


func get_bucket_key(x: float, z: float) -> Vector2i:
	return Vector2i(int(floor(x / BUCKET_SIZE)), int(floor(z / BUCKET_SIZE)))


func _warp_coords(x: float, z: float) -> Vector2:
	var wx: float = x + noise_warp_x.get_noise_2d(x, z) * 1650.0
	var wz: float = z + noise_warp_z.get_noise_2d(x + 4100.0, z - 3700.0) * 1650.0
	return Vector2(wx, wz)


func _eval_rim_factor(x: float, z: float, w: Vector2) -> float:
	var edge_d: float = maxf(absf(x + (w.x - x) * 0.42), absf(z + (w.y - z) * 0.42))
	if edge_d <= RIM_START:
		return 0.0
	return clampf((edge_d - RIM_START) / maxf(1.0, RIM_WIDTH), 0.0, 1.0)


func eval_macro_height(x: float, z: float) -> float:
	var w: Vector2 = _warp_coords(x, z)
	var macro_n: float = noise_elev_macro.get_noise_2d(w.x, w.y)
	var ridge_n: float = maxf(0.0, noise_elev_ridge.get_noise_2d(w.x * 1.12, w.y * 1.12))
	var basin_h: float = (macro_n * 0.5 + 0.5) * 95.0 + pow(ridge_n, 1.45) * 195.0

	# Natural Cascade boundary mountains sealing the 64km valley rim
	var t: float = _eval_rim_factor(x, z, w)
	if t > 0.0:
		basin_h += t * t * 280.0

	return basin_h


func eval_climate_fields(x: float, z: float) -> Dictionary:
	var w: Vector2 = _warp_coords(x, z)
	var rim_factor: float = _eval_rim_factor(x, z, w)
	var macro_h: float = eval_macro_height(x, z)
	var elev_norm: float = clampf(macro_h / 270.0, 0.0, 1.0)

	var moist: float = clampf(noise_moisture.get_noise_2d(w.x, w.y) * 0.65 + 0.5, 0.0, 1.0)
	moist = clampf(moist + (1.0 - elev_norm) * 0.22 - 0.10, 0.0, 1.0)

	var blight_patch: float = clampf(noise_blight.get_noise_2d(w.x * 1.25, w.y * 1.25) * 0.76 + 0.48, 0.0, 1.0)
	var vein_raw: float = clampf(noise_fault_vein.get_noise_2d(w.x, w.y), 0.0, 1.0)
	var vein_tendril: float = smoothstep(0.66, 0.92, vein_raw) * 0.74
	var blight: float = clampf(maxf(blight_patch, vein_tendril), 0.0, 1.0)

	var human: float = clampf(noise_human.get_noise_2d(w.x, w.y) * 0.72 + 0.42, 0.0, 1.0)
	var micro: float = noise_micro.get_noise_2d(x, z)
	var region: float = clampf(noise_region.get_noise_2d(w.x, w.y) * 0.75 + 0.5, 0.0, 1.0)

	return {
		"elev_norm": elev_norm,
		"moist": moist,
		"blight": blight,
		"human": human,
		"micro": micro,
		"region": region,
		"rim_factor": rim_factor,
	}


func _generate_rivers() -> void:
	# Trace 12 meandering rivers draining across the 64km basin
	var river_count: int = 12
	var bound_cut: float = HALF_WORLD * 0.92
	for i in range(river_count):
		var a_start: float = (float(i) / float(river_count)) * TAU + _rng.randf_range(-0.22, 0.22)
		var start_r: float = _rng.randf_range(HALF_WORLD * 0.68, HALF_WORLD * 0.84)
		var cur := Vector2(cos(a_start) * start_r, sin(a_start) * start_r)
		var a_out: float = a_start + PI + _rng.randf_range(-0.55, 0.55)
		var out_target := Vector2(cos(a_out) * (HALF_WORLD * 0.91), sin(a_out) * (HALF_WORLD * 0.91))
		var flow_bias: Vector2 = (out_target - cur).normalized()
		var dir: Vector2 = flow_bias
		var pts: Array[Vector2] = [cur]
		var step_len: float = 420.0

		for s in range(125):
			var eps: float = 260.0
			var gx: float = eval_macro_height(cur.x + eps, cur.y) - eval_macro_height(cur.x - eps, cur.y)
			var gz: float = eval_macro_height(cur.x, cur.y + eps) - eval_macro_height(cur.x, cur.y - eps)
			var descent := Vector2(-gx, -gz)
			if descent.length_squared() > 0.01:
				descent = descent.normalized()
			else:
				descent = flow_bias

			if descent.dot(flow_bias) < 0.15:
				descent = (descent + flow_bias * 1.4).normalized()

			var meander: float = sin(float(s) * 0.34 + float(i) * 2.1) * 0.42 + noise_micro.get_noise_2d(cur.x * 0.12, cur.y * 0.12) * 0.32
			var steered: Vector2 = (flow_bias * 0.52 + dir * 0.26 + descent * 0.22).normalized().rotated(meander * 0.45)
			if steered.dot(flow_bias) < 0.32:
				steered = (steered + flow_bias).normalized()
			dir = steered

			var next_p: Vector2 = cur + dir * step_len
			if absf(next_p.x) > bound_cut or absf(next_p.y) > bound_cut:
				pts.append(next_p)
				break
			pts.append(next_p)
			cur = next_p

		if pts.size() >= 6:
			var smooth_pts: Array[Vector2] = _smooth_polyline(pts, 2)
			river_paths.append(smooth_pts)
			for k in range(smooth_pts.size() - 1):
				var progress: float = float(k) / float(smooth_pts.size())
				var half_w: float = lerpf(3.4, 13.5, progress)
				_register_segment_in_buckets(river_buckets, {
					"a": smooth_pts[k],
					"b": smooth_pts[k + 1],
					"half_width": half_w,
					"river_id": i,
				})


func _generate_enclaves() -> void:
	# Scatter ~960 non-circular warped enclaves, Green Islands, Ash Flats, Sinkholes & pockets
	var eid: int = 0
	var max_b: float = HALF_WORLD * 0.86

	for _attempt in range(3400):
		if enclaves.size() >= 960:
			break
		var x: float = _rng.randf_range(-max_b, max_b)
		var z: float = _rng.randf_range(-max_b, max_b)
		var cf: Dictionary = eval_climate_fields(x, z)
		var prof: Dictionary = BiomeRegistry.pick_enclave_profile(
			float(cf["blight"]), float(cf["elev_norm"]), float(cf["moist"]), _rng
		)

		var rad_a: float = float(prof["rad_a"])
		var rad_b: float = rad_a * _rng.randf_range(0.45, 0.92)
		var min_gap: float = maxf(rad_a * 0.95, 240.0)
		var cand := Vector2(x, z)
		if not _is_clear_in_enclave_buckets(cand, min_gap):
			continue

		var ang: float = _rng.randf_range(0.0, TAU)
		var enc: Dictionary = {
			"id": eid,
			"biome_id": int(prof["biome_id"]),
			"center": cand,
			"rad_a": rad_a,
			"rad_b": rad_b,
			"cos_a": cos(ang),
			"sin_a": sin(ang),
			"lobe_a": float(_rng.randi_range(2, 5)),
			"lobe_b": float(_rng.randi_range(3, 7)),
			"phase_a": _rng.randf_range(0.0, TAU),
			"phase_b": _rng.randf_range(0.0, TAU),
			"warp_amp": _rng.randf_range(0.26, 0.44),
			"height_delta": float(prof["height_delta"]),
			"anomaly_delta": float(prof["anomaly_delta"]),
			"max_reach": rad_a * 1.65,
		}
		enclaves.append(enc)
		_register_circle_in_buckets(enclave_buckets, cand, enc["max_reach"], enc)
		eid += 1


func _place_structures() -> void:
	# 1. Cold-Open Crash Site (south-central valley perimeter corridor)
	var crash_x: float = _rng.randf_range(-3200.0, 3200.0)
	var crash_z: float = _rng.randf_range(HALF_WORLD * 0.47, HALF_WORLD * 0.61)
	crash_site_pos = _add_structure(StructureKind.CRASH_SITE, "Kilometer0_CrashSite", Vector2(crash_x, crash_z), 28.0, 1.0, -1, -1, "van_wreck", SiteTier.MAJOR)

	# 2. 10 Outer Quarantine Perimeter Gates around the 64km basin rim
	# Exactly one mountain-facing northern pass gate serves as the true exit out of the basin.
	var gate_subtypes: Array[String] = ["highway_gantry", "rail_blockade", "mountain_pass"]
	var gate_indices: Array[int] = []
	for i in range(10):
		var a: float = (float(i) / 10.0) * TAU + _rng.randf_range(-0.16, 0.16)
		var r: float = _rng.randf_range(HALF_WORLD * 0.76, HALF_WORLD * 0.84)
		_add_structure(StructureKind.QUARANTINE_GATE, "QuarantineGate_%02d" % (i + 1), Vector2(cos(a) * r, sin(a) * r), 34.0, 1.0, -1, -1, gate_subtypes[i % gate_subtypes.size()], SiteTier.MAJOR)
		gate_indices.append(structures.size() - 1)
	var best_exit_idx: int = -1
	var best_exit_score: float = -1e12
	for g_idx in gate_indices:
		var gs: Dictionary = structures[g_idx]
		gs["is_mountain_exit"] = false
		if String(gs.get("subtype", "")) == "mountain_pass":
			var gp: Vector3 = gs["pos"]
			var rim_dist: float = maxf(absf(gp.x), absf(gp.z))
			var score: float = -gp.z + rim_dist * 0.25 # Favor northernmost outer mountain pass
			if score > best_exit_score:
				best_exit_score = score
				best_exit_idx = g_idx
	if best_exit_idx >= 0:
		structures[best_exit_idx]["is_mountain_exit"] = true
		secret_exit_gate_id = int(structures[best_exit_idx]["id"])
		secret_exit_gate_pos = structures[best_exit_idx]["pos"]

	# 3. 8 Major Industrial Hubs
	var hub_specs: Array[Dictionary] = [
		{"name": "Old_Lumber_Mill", "biome": BiomeRegistry.Id.LUMBER_MILL_GROUNDS, "sub": "lumber_mill"},
		{"name": "Rusted_Rail_Yard", "biome": BiomeRegistry.Id.RAIL_SPUR_YARD, "sub": "rail_yard"},
		{"name": "Gravel_Quarry_Cut", "biome": BiomeRegistry.Id.QUARRY_CUT, "sub": "quarry"},
		{"name": "Logging_Dispatch_Depot", "biome": BiomeRegistry.Id.LOGGING_DEPOT, "sub": "logging_depot"},
		{"name": "Hydro_Pump_Station", "biome": BiomeRegistry.Id.CHEMICAL_RETENTION_BASIN, "sub": "hydro_pump"},
		{"name": "Fuel_Tank_Farm", "biome": BiomeRegistry.Id.LOGGING_DEPOT, "sub": "fuel_farm"},
		{"name": "Timber_Sorting_Yard", "biome": BiomeRegistry.Id.CLEARCUT_STUMPFIELD, "sub": "timber_yard"},
		{"name": "Basin_Substation", "biome": BiomeRegistry.Id.QUARANTINE_PERIMETER, "sub": "substation"},
	]
	for i in range(hub_specs.size()):
		var hs: Dictionary = hub_specs[i]
		var p: Vector2 = _sample_site_pos(HALF_WORLD * 0.78, 8200.0, 0.05, 0.56, i == 2)
		_add_structure(StructureKind.INDUSTRIAL_HUB, String(hs["name"]), p, 64.0, 2.5, int(hs["biome"]), -1, String(hs["sub"]), SiteTier.MAJOR)

	# 4. 28 Regional Relay Towers (ridge-biased for sightline & radio triangulation)
	var relay_subs: Array[String] = ["ridge_lattice", "cliff_dish", "bunkered_repeater"]
	for i in range(28):
		var best_p: Vector2 = _sample_site_pos(HALF_WORLD * 0.84, 5200.0, 0.42, 0.88, true)
		_add_structure(StructureKind.RELAY_TOWER, "Relay_Tower_%02d" % (i + 1), best_p, 15.0, 0.5, -1, -1, relay_subs[i % relay_subs.size()], SiteTier.MAJOR)

	# 5. 16 Ranger Outposts (mid-tier forestry stations, helipads, weather posts)
	var outpost_subs: Array[String] = ["forestry_station", "helipad_clearing", "weather_post"]
	for i in range(16):
		var op: Vector2 = _sample_site_pos(HALF_WORLD * 0.82, 4600.0, 0.22, 0.78, i % 2 == 0)
		_add_structure(StructureKind.RANGER_OUTPOST, "RangerOutpost_%02d" % (i + 1), op, 17.0, 0.6, -1, -1, outpost_subs[i % outpost_subs.size()], SiteTier.MAJOR)

	# 6. 24 Forestry Worksites (clearcut landings, portable sawmills, cable yarders)
	var work_subs: Array[String] = ["clearcut_landing", "portable_sawmill", "cable_yarder", "culvert_crew"]
	for i in range(24):
		var wp: Vector2 = _sample_site_pos(HALF_WORLD * 0.82, 3400.0, 0.14, 0.66, false)
		_add_structure(StructureKind.FORESTRY_WORKSITE, "ForestryWorksite_%02d" % (i + 1), wp, 15.0, 0.4, BiomeRegistry.Id.CLEARCUT_STUMPFIELD if (i % 2 == 0) else -1, -1, work_subs[i % work_subs.size()], SiteTier.MAJOR)

	# 7. 8 Sub-Surface Tunnel Networks (4 linked portals each = 32 portals)
	var tunnel_subs: Array[String] = ["culvert_bunker", "rail_bore", "utility_hatch"]
	var t_clamp: float = HALF_WORLD * 0.86
	for net_id in range(8):
		var anchor: Vector2 = _sample_site_pos(HALF_WORLD * 0.75, 3500.0, 0.15, 0.72, false)
		for sub in range(4):
			var ang: float = (float(sub) / 4.0) * TAU + _rng.randf_range(-0.4, 0.4)
			var dist: float = _rng.randf_range(380.0, 960.0)
			var hp := Vector2(clampf(anchor.x + cos(ang) * dist, -t_clamp, t_clamp), clampf(anchor.y + sin(ang) * dist, -t_clamp, t_clamp))
			_add_structure(StructureKind.TUNNEL_PORTAL, "Tunnel_%d_%d" % [net_id + 1, sub + 1], hp, 18.0, -1.5, -1, net_id, tunnel_subs[net_id % tunnel_subs.size()], SiteTier.MAJOR)

	# 8. 90 Safe-Houses (including 18 guaranteed on Green Island sanctuaries)
	var sh_subs: Array[String] = ["ground_cabin", "fire_lookout", "stone_shelter"]
	var green_islands: Array[Dictionary] = []
	for enc in enclaves:
		if int(enc["biome_id"]) == BiomeRegistry.Id.GREEN_ISLAND:
			green_islands.append(enc)
	var gi_used: int = 0
	for i in range(90):
		var sp: Vector2
		var sub_name: String = sh_subs[i % sh_subs.size()]
		if i < 18 and gi_used < green_islands.size():
			var idx: int = (gi_used * 5 + 1) % green_islands.size()
			sp = green_islands[idx]["center"]
			sub_name = "green_island_sanctuary"
			gi_used += 1
		else:
			sp = _sample_site_pos(HALF_WORLD * 0.84, 2200.0, 0.12, 0.85, i % 3 == 0)
		_add_structure(StructureKind.SAFE_HOUSE, "SafeHouse_%03d" % (i + 1), sp, 10.5, 0.4, -1, -1, sub_name, SiteTier.MAJOR)

	# 9. 200 Campsites, Decoy Transmitters & Survey Outposts
	var camp_subs: Array[String] = ["survey_tent", "decoy_beacon", "hunter_leanto", "evac_camp"]
	for i in range(200):
		var cp: Vector2 = _sample_site_pos(HALF_WORLD * 0.85, 1100.0, 0.05, 0.78, false)
		_add_structure(StructureKind.CAMPSITE_OR_DECOY, "FieldCamp_%03d" % (i + 1), cp, 8.5, 0.0, -1, -1, camp_subs[i % camp_subs.size()], SiteTier.MINOR)

	# 10. Hidden Emergency Survey Cache (Finale) >= 22km from crash site in high-anomaly sector
	var fin_best := Vector2(-crash_x, -crash_z * 0.9)
	var fin_score: float = -1e9
	var fin_bound: float = HALF_WORLD * 0.79
	var min_fin_dist: float = HALF_WORLD * 0.68 # ~21.8km
	for _k in range(180):
		var cx: float = _rng.randf_range(-fin_bound, fin_bound)
		var cz: float = _rng.randf_range(-fin_bound, fin_bound)
		var d_crash: float = Vector2(cx, cz).distance_to(Vector2(crash_x, crash_z))
		if d_crash < min_fin_dist:
			continue
		var cf: Dictionary = eval_climate_fields(cx, cz)
		var sc: float = float(cf["blight"]) * 2.0 + (d_crash / HALF_WORLD) - float(cf["human"])
		if sc > fin_score:
			fin_score = sc
			fin_best = Vector2(cx, cz)
	finale_cache_pos = _add_structure(StructureKind.FINALE_CACHE, "Emergency_HF_Cache", fin_best, 16.0, 0.2, -1, -1, "hf_bunker", SiteTier.MAJOR)


func _sample_site_pos(max_bound: float, min_dist: float, min_elev: float, max_elev: float, prefer_high: bool) -> Vector2:
	var best := Vector2(_rng.randf_range(-max_bound, max_bound), _rng.randf_range(-max_bound, max_bound))
	var best_score: float = -1e9

	for _a in range(64):
		var px: float = _rng.randf_range(-max_bound, max_bound)
		var pz: float = _rng.randf_range(-max_bound, max_bound)
		var cand := Vector2(px, pz)
		if not _is_clear_in_site_buckets(cand, min_dist):
			continue
		var cf: Dictionary = eval_climate_fields(px, pz)
		var e: float = float(cf["elev_norm"])
		if e < min_elev or e > max_elev:
			continue
		var sc: float = e if prefer_high else (1.0 - absf(e - 0.35))
		if sc > best_score:
			best_score = sc
			best = cand
	return best


func _is_clear_in_site_buckets(pos: Vector2, min_dist: float) -> bool:
	var min_sq: float = min_dist * min_dist
	var min_bx: int = int(floor((pos.x - min_dist) / BUCKET_SIZE))
	var max_bx: int = int(floor((pos.x + min_dist) / BUCKET_SIZE))
	var min_bz: int = int(floor((pos.y - min_dist) / BUCKET_SIZE))
	var max_bz: int = int(floor((pos.y + min_dist) / BUCKET_SIZE))
	for bz in range(min_bz, max_bz + 1):
		for bx in range(min_bx, max_bx + 1):
			for s in site_buckets.get(Vector2i(bx, bz), []):
				var sp := Vector2(float(s["pos"].x), float(s["pos"].z))
				if sp.distance_squared_to(pos) < min_sq:
					return false
	return true


func _is_clear_in_enclave_buckets(pos: Vector2, min_dist: float) -> bool:
	var min_sq: float = min_dist * min_dist
	var min_bx: int = int(floor((pos.x - min_dist) / BUCKET_SIZE))
	var max_bx: int = int(floor((pos.x + min_dist) / BUCKET_SIZE))
	var min_bz: int = int(floor((pos.y - min_dist) / BUCKET_SIZE))
	var max_bz: int = int(floor((pos.y + min_dist) / BUCKET_SIZE))
	for bz in range(min_bz, max_bz + 1):
		for bx in range(min_bx, max_bx + 1):
			for enc in enclave_buckets.get(Vector2i(bx, bz), []):
				if (enc["center"] as Vector2).distance_squared_to(pos) < min_sq:
					return false
	return true


func eval_surface_height_base(x: float, z: float) -> float:
	var h: float = eval_macro_height(x, z)
	if noise_elev_detail != null:
		h += float(noise_elev_detail.get_noise_2d(x, z)) * 4.2
	return h


func _add_structure(
	kind: int,
	sname: String,
	xz: Vector2,
	pad_radius: float,
	y_bias: float,
	forced_biome: int = -1,
	tunnel_network: int = -1,
	subtype: String = "default",
	tier: int = SiteTier.MAJOR
) -> Vector3:
	var h: float = eval_surface_height_base(xz.x, xz.y) + y_bias
	var pos := Vector3(xz.x, h, xz.y)
	var site := {
		"id": structures.size(),
		"kind": kind,
		"name": sname,
		"pos": pos,
		"yaw": _rng.randf_range(0.0, TAU),
		"radius": pad_radius,
		"forced_biome": forced_biome,
		"tunnel_network": tunnel_network,
		"subtype": subtype,
		"tier": tier,
	}
	structures.append(site)
	_register_circle_in_buckets(site_buckets, xz, pad_radius * 2.1, site)
	return pos


func _route_networks() -> void:
	var cell_size: float = WORLD_SIZE / float(ROUTER_GRID)
	var edge_cut: float = HALF_WORLD * 0.88
	var costs := PackedFloat32Array()
	costs.resize(ROUTER_GRID * ROUTER_GRID)
	for gz in range(ROUTER_GRID):
		var wz: float = -HALF_WORLD + (float(gz) + 0.5) * cell_size
		for gx in range(ROUTER_GRID):
			var wx: float = -HALF_WORLD + (float(gx) + 0.5) * cell_size
			var h: float = eval_macro_height(wx, wz)
			var hx: float = eval_macro_height(wx + 90.0, wz)
			var hz: float = eval_macro_height(wx, wz + 90.0)
			var slope: float = sqrt((hx - h) * (hx - h) + (hz - h) * (hz - h)) / 90.0
			var edge_pen: float = 35.0 if maxf(absf(wx), absf(wz)) > edge_cut else 0.0
			costs[gz * ROUTER_GRID + gx] = 1.0 + slope * 18.0 + maxf(0.0, h - 135.0) * 0.04 + edge_pen

	var crash_2d := Vector2(crash_site_pos.x, crash_site_pos.z)
	var gates: Array[Vector2] = []
	var hubs: Array[Vector2] = []
	var relays: Array[Vector2] = []
	var outposts: Array[Vector2] = []
	var worksites: Array[Vector2] = []
	var safehouses: Array[Vector2] = []

	for s in structures:
		var p2 := Vector2(float(s["pos"].x), float(s["pos"].z))
		match int(s["kind"]):
			StructureKind.QUARANTINE_GATE: gates.append(p2)
			StructureKind.INDUSTRIAL_HUB: hubs.append(p2)
			StructureKind.RELAY_TOWER: relays.append(p2)
			StructureKind.RANGER_OUTPOST: outposts.append(p2)
			StructureKind.FORESTRY_WORKSITE: worksites.append(p2)
			StructureKind.SAFE_HOUSE: safehouses.append(p2)

	# 1. Continuous 2-Lane State Highway trunk: South Perimeter -> CRASH_SITE -> Nearest Hub -> Hubs/Gates MST
	var nearest_hub: Vector2 = _find_nearest_point(crash_2d, hubs) if not hubs.is_empty() else Vector2(crash_2d.x, crash_2d.y - 9000.0)
	var south_entry := Vector2(
		clampf(crash_2d.x + _rng.randf_range(-640.0, 640.0), -HALF_WORLD * 0.84, HALF_WORLD * 0.84),
		clampf(crash_2d.y + 7500.0, HALF_WORLD * 0.68, HALF_WORLD * 0.91)
	)
	var entry_to_crash: Array[Vector2] = _astar_2d(south_entry, crash_2d, costs, cell_size)
	var crash_to_hub: Array[Vector2] = _astar_2d(crash_2d, nearest_hub, costs, cell_size)
	if entry_to_crash.size() >= 2 and crash_to_hub.size() >= 2:
		var trunk_pts: Array[Vector2] = entry_to_crash.duplicate()
		for ti in range(1, crash_to_hub.size()):
			trunk_pts.append(crash_to_hub[ti])
		var smooth_trunk: Array[Vector2] = _smooth_polyline(trunk_pts, 1)
		var best_vi: int = 0
		var best_d: float = 1e20
		for vi in range(smooth_trunk.size()):
			var dv: float = smooth_trunk[vi].distance_squared_to(crash_2d)
			if dv < best_d:
				best_d = dv; best_vi = vi
		smooth_trunk[best_vi] = crash_2d
		routes.append({"kind": RouteKind.HIGHWAY_PAVED, "points": smooth_trunk, "half_width": 5.2})
		for si in range(smooth_trunk.size() - 1):
			_register_segment_in_buckets(road_buckets, {
				"a": smooth_trunk[si],
				"b": smooth_trunk[si + 1],
				"half_width": 5.2,
				"kind": RouteKind.HIGHWAY_PAVED,
			})
	else:
		_carve_route(south_entry, crash_2d, RouteKind.HIGHWAY_PAVED, 5.2, costs, cell_size)
		_carve_route(crash_2d, nearest_hub, RouteKind.HIGHWAY_PAVED, 5.2, costs, cell_size)

	var highway_nodes: Array[Vector2] = []
	highway_nodes.append_array(hubs)
	highway_nodes.append_array(gates)
	for edge in _build_mst_edges(highway_nodes):
		_carve_route(highway_nodes[edge.x], highway_nodes[edge.y], RouteKind.HIGHWAY_PAVED, 5.0, costs, cell_size)

	# 2. Rusted Rail Spur linking the Industrial Hubs + 2 outer gate exits
	if hubs.size() >= 2:
		var rail_nodes: Array[Vector2] = hubs.duplicate()
		if gates.size() > 0:
			rail_nodes.append(gates[0])
		if gates.size() > 5:
			rail_nodes.append(gates[5])
		for edge in _build_mst_edges(rail_nodes):
			_carve_route(rail_nodes[edge.x], rail_nodes[edge.y], RouteKind.RAIL_SPUR, 3.0, costs, cell_size)

	# 3. Dirt Logging Trails linking Relays, Outposts, Worksites & ~75% of SafeHouses
	var branch_anchors: Array[Vector2] = [crash_2d]
	branch_anchors.append_array(highway_nodes)
	for r_pos in relays:
		_carve_route(r_pos, _find_nearest_point(r_pos, branch_anchors), RouteKind.LOG_TRAIL_DIRT, 2.4, costs, cell_size)
	for o_pos in outposts:
		_carve_route(o_pos, _find_nearest_point(o_pos, branch_anchors), RouteKind.LOG_TRAIL_DIRT, 2.5, costs, cell_size)
	for w_pos in worksites:
		_carve_route(w_pos, _find_nearest_point(w_pos, branch_anchors), RouteKind.LOG_TRAIL_DIRT, 2.3, costs, cell_size)
	for i in range(safehouses.size()):
		if i % 4 == 0:
			continue # Keep ~25% of cabins strictly off-trail for compass dead reckoning
		_carve_route(safehouses[i], _find_nearest_point(safehouses[i], branch_anchors), RouteKind.LOG_TRAIL_DIRT, 2.1, costs, cell_size)

	# 4. Telemetry Power-Line Corridor linking Relay Towers + Crash Site
	var pwr_nodes: Array[Vector2] = [crash_2d]
	pwr_nodes.append_array(relays)
	for edge in _build_mst_edges(pwr_nodes):
		_carve_direct_corridor(pwr_nodes[edge.x], pwr_nodes[edge.y], RouteKind.POWER_LINE, 5.5)

	_align_structures_to_terrain_and_roads()


func _place_corridor_discoveries() -> void:
	# Post-routing pass: densely populate the 64x64km routes and wilderness so long hikes
	# stay tense and descriptively guided by trails, mileposts, fallen patrols, logs & notes.
	var veh_subs_road: Array[String] = ["forestry_pickup", "station_wagon", "log_truck", "patrol_sedan"]
	var bar_subs: Array[String] = ["smashed_gate", "jersey_chicane", "fallen_pole", "washout_detour"]
	var crumb_subs: Array[String] = ["trail_cairn", "milepost_sign", "fallen_patrol", "log_pile_marker", "road_flare_remnant"]
	var iso_subs: Array[String] = [
		"survey_cairn", "collapsed_shed", "tree_stand", "spring_pump", "dropped_pack", "burned_radio_crate",
		"trail_cairn", "fallen_patrol", "log_pile_marker", "milepost_sign", "road_flare_remnant",
	]

	var guide_targets: Array[Vector2] = []
	for st in structures:
		var k: int = int(st.get("kind", -1))
		if k in [StructureKind.RELAY_TOWER, StructureKind.INDUSTRIAL_HUB, StructureKind.RANGER_OUTPOST, StructureKind.QUARANTINE_GATE, StructureKind.FINALE_CACHE]:
			var sp: Vector3 = st["pos"]
			guide_targets.append(Vector2(sp.x, sp.z))

	var veh_placed: int = 0
	var bar_placed: int = 0
	var crumb_placed: int = 0

	# 1. Abandoned Vehicles (220), Barricades (120), and Guiding Route Breadcrumbs (360)
	for r in routes:
		var rkind: int = int(r["kind"])
		var pts: Array = r["points"]
		if pts.size() < 4:
			continue
		var hw: float = float(r["half_width"])
		var step_i: int = 2 if rkind != RouteKind.POWER_LINE else 1
		for i in range(1, pts.size() - 1, step_i):
			var p0: Vector2 = pts[i]
			var p1: Vector2 = pts[i + 1]
			var seg_v: Vector2 = p1 - p0
			if seg_v.length_squared() < 64.0:
				continue
			var dir: Vector2 = seg_v.normalized()
			var perp := Vector2(-dir.y, dir.x)
			var mid: Vector2 = (p0 + p1) * 0.5

			if rkind != RouteKind.POWER_LINE and veh_placed < 220 and _rng.randf() < (0.34 if rkind == RouteKind.HIGHWAY_PAVED else 0.22):
				var side: float = -1.0 if _rng.randf() < 0.5 else 1.0
				var pos2: Vector2 = mid + perp * (side * (hw * 0.55 + 1.2))
				if _is_clear_in_site_buckets(pos2, 165.0):
					var sub: String = "derailed_boxcar" if rkind == RouteKind.RAIL_SPUR else veh_subs_road[veh_placed % veh_subs_road.size()]
					_add_structure(StructureKind.ABANDONED_VEHICLE, "AbandonedVeh_%03d" % (veh_placed + 1), pos2, 7.5, 0.0, -1, -1, sub, SiteTier.MINOR)
					structures[-1]["yaw"] = atan2(dir.x, dir.y) + _rng.randf_range(-0.35, 0.35)
					_sync_single_site_y(structures[-1])
					veh_placed += 1
					continue
			if rkind != RouteKind.POWER_LINE and rkind != RouteKind.RAIL_SPUR and bar_placed < 120 and _rng.randf() < 0.14:
				if _is_clear_in_site_buckets(mid, 220.0):
					_add_structure(StructureKind.ROAD_BARRICADE, "RoadBarricade_%03d" % (bar_placed + 1), mid, 9.0, 0.0, -1, -1, bar_subs[bar_placed % bar_subs.size()], SiteTier.MINOR)
					structures[-1]["yaw"] = atan2(dir.x, dir.y)
					_sync_single_site_y(structures[-1])
					bar_placed += 1
					continue
			if crumb_placed < 360 and _rng.randf() < 0.55:
				var side_c: float = -1.0 if _rng.randf() < 0.5 else 1.0
				var cpos2: Vector2 = mid + perp * (side_c * (hw * 0.72 + _rng.randf_range(0.8, 3.2)))
				if _is_clear_in_site_buckets(cpos2, 180.0):
					var csub: String = crumb_subs[crumb_placed % crumb_subs.size()]
					_add_structure(StructureKind.ISOLATED_DISCOVERY, "TrailMarker_%03d" % (crumb_placed + 1), cpos2, 5.5, 0.0, -1, -1, csub, SiteTier.MINOR)
					var aim_dir: Vector2 = dir
					if not guide_targets.is_empty():
						var near_t := _find_nearest_point(cpos2, guide_targets)
						if near_t.distance_squared_to(cpos2) > 900.0:
							aim_dir = (near_t - cpos2).normalized()
					structures[-1]["yaw"] = atan2(aim_dir.x, aim_dir.y)
					_sync_single_site_y(structures[-1])
					crumb_placed += 1

	# 2. 440 Isolated Wilderness Discoveries (cairns, fallen patrols, logs, sheds, springs, flares)
	var iso_bound: float = HALF_WORLD * 0.85
	for i in range(440):
		var ip: Vector2 = _sample_site_pos(iso_bound, 480.0, 0.05, 0.84, false)
		_add_structure(StructureKind.ISOLATED_DISCOVERY, "Discovery_%03d" % (i + 1), ip, 6.5, 0.0, -1, -1, iso_subs[i % iso_subs.size()], SiteTier.MINOR)
		if not guide_targets.is_empty():
			var nt := _find_nearest_point(ip, guide_targets)
			var d_vec := nt - ip
			if d_vec.length_squared() > 100.0:
				structures[-1]["yaw"] = atan2(d_vec.x, d_vec.y)
		_sync_single_site_y(structures[-1])


func _sync_single_site_y(site: Dictionary) -> void:
	var xz := Vector2(float(site["pos"].x), float(site["pos"].z))
	var bk: Vector2i = get_bucket_key(xz.x, xz.y)
	var y_base: float = eval_surface_height_base(xz.x, xz.y)
	var enc_best_w: float = 0.0
	var enc_delta: float = 0.0
	for e_var in enclave_buckets.get(bk, []):
		var enc: Dictionary = e_var
		var d_e: float = xz.distance_to(enc["center"])
		var mr: float = float(enc["max_reach"])
		if d_e < mr:
			var w_e: float = 1.0 - smoothstep(float(enc["rad_a"]) * 0.45, mr, d_e)
			if w_e > enc_best_w:
				enc_best_w = w_e
				enc_delta = float(enc["height_delta"]) * w_e
	site["pos"].y = y_base + enc_delta


func _align_structures_to_terrain_and_roads() -> void:
	for site in structures:
		var xz := Vector2(float(site["pos"].x), float(site["pos"].z))
		var skind: int = int(site["kind"])
		var bk: Vector2i = get_bucket_key(xz.x, xz.y)
		if skind == StructureKind.CRASH_SITE or skind == StructureKind.QUARANTINE_GATE or skind == StructureKind.INDUSTRIAL_HUB:
			var best_d: float = 1e9
			var best_dir := Vector2(0.0, -1.0)
			for s_var in road_buckets.get(bk, []):
				var seg: Dictionary = s_var
				if int(seg["kind"]) != RouteKind.HIGHWAY_PAVED:
					continue
				var cp: Vector2 = Geometry2D.get_closest_point_to_segment(xz, seg["a"], seg["b"])
				var d: float = xz.distance_squared_to(cp)
				if d < best_d:
					var ab: Vector2 = seg["b"] - seg["a"]
					if ab.length_squared() > 0.01:
						best_d = d
						best_dir = ab.normalized()
			if best_d < 40000.0:
				site["yaw"] = atan2(best_dir.x, best_dir.y)
		elif skind == StructureKind.TUNNEL_PORTAL:
			var gx: float = eval_surface_height_base(xz.x + 8.0, xz.y) - eval_surface_height_base(xz.x - 8.0, xz.y)
			var gz: float = eval_surface_height_base(xz.x, xz.y + 8.0) - eval_surface_height_base(xz.x, xz.y - 8.0)
			if absf(gx) + absf(gz) > 0.05:
				site["yaw"] = atan2(-gx, -gz)

		_sync_single_site_y(site)
		if skind == StructureKind.CRASH_SITE:
			crash_site_pos = site["pos"]
		elif skind == StructureKind.FINALE_CACHE:
			finale_cache_pos = site["pos"]
		elif skind == StructureKind.QUARANTINE_GATE and bool(site.get("is_mountain_exit", false)):
			secret_exit_gate_pos = site["pos"]


func _carve_route(a: Vector2, b: Vector2, kind: int, half_w: float, costs: PackedFloat32Array, cell_size: float) -> void:
	var path: Array[Vector2] = _astar_2d(a, b, costs, cell_size)
	if path.size() < 2:
		path = [a, b]
	var smoothed: Array[Vector2] = _smooth_polyline(path, 2)
	routes.append({"kind": kind, "points": smoothed, "half_width": half_w})
	for i in range(smoothed.size() - 1):
		_register_segment_in_buckets(road_buckets, {
			"a": smoothed[i],
			"b": smoothed[i + 1],
			"half_width": half_w,
			"kind": kind,
		})


func _carve_direct_corridor(a: Vector2, b: Vector2, kind: int, half_w: float) -> void:
	var pts: Array[Vector2] = []
	var steps: int = maxi(2, int(ceil(a.distance_to(b) / 380.0)))
	var perp := Vector2(-(b.y - a.y), b.x - a.x).normalized()
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var p: Vector2 = a.lerp(b, t)
		if i > 0 and i < steps:
			p += perp * _rng.randf_range(-42.0, 42.0)
		pts.append(p)
	routes.append({"kind": kind, "points": pts, "half_width": half_w})
	for i in range(pts.size() - 1):
		_register_segment_in_buckets(road_buckets, {
			"a": pts[i],
			"b": pts[i + 1],
			"half_width": half_w,
			"kind": kind,
		})


func _detect_river_bridges() -> void:
	var placed_bridges: Array[Vector2] = []
	for r in routes:
		var rkind: int = int(r["kind"])
		if rkind == RouteKind.POWER_LINE:
			continue
		var pts: Array = r["points"]
		for i in range(pts.size() - 1):
			var p0: Vector2 = pts[i]
			var p1: Vector2 = pts[i + 1]
			var cand_buckets: Array[Vector2i] = []
			for pt in [p0, (p0 + p1) * 0.5, p1]:
				var bk: Vector2i = get_bucket_key(pt.x, pt.y)
				if not cand_buckets.has(bk):
					cand_buckets.append(bk)
			for bk in cand_buckets:
				if not river_buckets.has(bk):
					continue
				for rseg in river_buckets[bk]:
					var ix = Geometry2D.segment_intersects_segment(p0, p1, rseg["a"], rseg["b"])
					if ix is Vector2:
						var skip: bool = false
						for pb in placed_bridges:
							if pb.distance_squared_to(ix) < 120.0 * 120.0:
								skip = true
								break
						if not skip:
							placed_bridges.append(ix)
							var st: Dictionary = {
								"id": structures.size(),
								"kind": StructureKind.BRIDGE,
								"name": "RiverBridge_%d" % placed_bridges.size(),
								"pos": Vector3(ix.x, eval_macro_height(ix.x, ix.y), ix.y),
								"yaw": atan2(p1.x - p0.x, p1.y - p0.y),
								"radius": 14.0,
								"route_kind": rkind,
								"subtype": "bridge",
								"tier": SiteTier.MAJOR,
							}
							structures.append(st)
							_register_circle_in_buckets(site_buckets, ix, 24.0, st)


func _smooth_polyline(pts: Array[Vector2], iterations: int) -> Array[Vector2]:
	var cur: Array[Vector2] = pts.duplicate()
	for _it in range(iterations):
		if cur.size() < 3:
			break
		var next: Array[Vector2] = [cur[0]]
		for i in range(cur.size() - 1):
			next.append(cur[i].lerp(cur[i + 1], 0.25))
			next.append(cur[i].lerp(cur[i + 1], 0.75))
		next.append(cur[cur.size() - 1])
		cur = next
	return cur


func _astar_2d(a: Vector2, b: Vector2, costs: PackedFloat32Array, cell_size: float) -> Array[Vector2]:
	var sx: int = clampi(int((a.x + HALF_WORLD) / cell_size), 0, ROUTER_GRID - 1)
	var sz: int = clampi(int((a.y + HALF_WORLD) / cell_size), 0, ROUTER_GRID - 1)
	var gx: int = clampi(int((b.x + HALF_WORLD) / cell_size), 0, ROUTER_GRID - 1)
	var gz: int = clampi(int((b.y + HALF_WORLD) / cell_size), 0, ROUTER_GRID - 1)

	var start_idx: int = sz * ROUTER_GRID + sx
	var goal_idx: int = gz * ROUTER_GRID + gx
	if start_idx == goal_idx:
		return [a, b]

	var total_cells: int = ROUTER_GRID * ROUTER_GRID
	if _astar_stamp.size() != total_cells:
		_astar_g.resize(total_cells)
		_astar_came.resize(total_cells)
		_astar_stamp.resize(total_cells)
	_astar_cur_stamp += 1
	var seen_stamp: int = _astar_cur_stamp * 2 - 1
	var closed_stamp: int = _astar_cur_stamp * 2

	var heap_nodes := PackedInt32Array()
	var heap_f := PackedFloat32Array()
	_astar_g[start_idx] = 0.0
	_astar_came[start_idx] = -1
	_astar_stamp[start_idx] = seen_stamp
	_heap_push(heap_nodes, heap_f, start_idx, float(absi(gx - sx) + absi(gz - sz)))

	const DIRS: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
	]

	var found: bool = false
	while heap_nodes.size() > 0:
		var cur: int = _heap_pop(heap_nodes, heap_f)
		if cur == goal_idx:
			found = true
			break
		if _astar_stamp[cur] == closed_stamp:
			continue
		_astar_stamp[cur] = closed_stamp

		var cx: int = cur % ROUTER_GRID
		var cz: int = cur / ROUTER_GRID
		for d in DIRS:
			var nx: int = cx + d.x
			var nz: int = cz + d.y
			if nx < 0 or nx >= ROUTER_GRID or nz < 0 or nz >= ROUTER_GRID:
				continue
			var nidx: int = nz * ROUTER_GRID + nx
			if _astar_stamp[nidx] == closed_stamp:
				continue
			var step_mult: float = 1.4142 if (d.x != 0 and d.y != 0) else 1.0
			var tent_g: float = _astar_g[cur] + step_mult * costs[nidx]
			if _astar_stamp[nidx] < seen_stamp or tent_g < _astar_g[nidx]:
				_astar_g[nidx] = tent_g
				_astar_came[nidx] = cur
				_astar_stamp[nidx] = seen_stamp
				var h_est: float = sqrt(float((gx - nx) * (gx - nx) + (gz - nz) * (gz - nz)))
				_heap_push(heap_nodes, heap_f, nidx, tent_g + h_est)

	if not found:
		return [a, b]

	var rev: Array[Vector2] = [b]
	var trace: int = _astar_came[goal_idx]
	while trace != -1 and trace != start_idx:
		var tx: int = trace % ROUTER_GRID
		var tz: int = trace / ROUTER_GRID
		var wx: float = -HALF_WORLD + (float(tx) + 0.5) * cell_size
		var wz: float = -HALF_WORLD + (float(tz) + 0.5) * cell_size
		rev.append(Vector2(wx, wz))
		trace = _astar_came[trace]
	rev.append(a)
	rev.reverse()
	return rev


func _heap_push(nodes: PackedInt32Array, fvals: PackedFloat32Array, node: int, fval: float) -> void:
	nodes.append(node)
	fvals.append(fval)
	var i: int = nodes.size() - 1
	while i > 0:
		var p: int = (i - 1) >> 1
		if fvals[i] < fvals[p]:
			var tn: int = nodes[p]; nodes[p] = nodes[i]; nodes[i] = tn
			var tf: float = fvals[p]; fvals[p] = fvals[i]; fvals[i] = tf
			i = p
		else:
			break


func _heap_pop(nodes: PackedInt32Array, fvals: PackedFloat32Array) -> int:
	var top: int = nodes[0]
	var last_i: int = nodes.size() - 1
	nodes[0] = nodes[last_i]
	fvals[0] = fvals[last_i]
	nodes.resize(last_i)
	fvals.resize(last_i)
	var n: int = nodes.size()
	var i: int = 0
	while true:
		var smallest: int = i
		var l: int = i * 2 + 1
		var r: int = l + 1
		if l < n and fvals[l] < fvals[smallest]:
			smallest = l
		if r < n and fvals[r] < fvals[smallest]:
			smallest = r
		if smallest != i:
			var tn: int = nodes[smallest]; nodes[smallest] = nodes[i]; nodes[i] = tn
			var tf: float = fvals[smallest]; fvals[smallest] = fvals[i]; fvals[i] = tf
			i = smallest
		else:
			break
	return top


func _build_mst_edges(pts: Array[Vector2]) -> Array[Vector2i]:
	var edges: Array[Vector2i] = []
	if pts.size() < 2:
		return edges
	var in_tree := PackedByteArray()
	in_tree.resize(pts.size())
	in_tree[0] = 1
	for _step in range(pts.size() - 1):
		var best_u: int = -1
		var best_v: int = -1
		var best_d2: float = 1e20
		for u in range(pts.size()):
			if in_tree[u] == 0:
				continue
			for v in range(pts.size()):
				if in_tree[v] != 0:
					continue
				var d2: float = pts[u].distance_squared_to(pts[v])
				if d2 < best_d2:
					best_d2 = d2
					best_u = u
					best_v = v
		if best_v != -1:
			in_tree[best_v] = 1
			edges.append(Vector2i(best_u, best_v))
	return edges


func _find_nearest_point(p: Vector2, candidates: Array[Vector2]) -> Vector2:
	var best: Vector2 = candidates[0]
	var best_d2: float = p.distance_squared_to(best)
	for c in candidates:
		var d2: float = p.distance_squared_to(c)
		if d2 < best_d2:
			best_d2 = d2
			best = c
	return best


func _register_circle_in_buckets(buckets: Dictionary, center: Vector2, reach: float, item: Dictionary) -> void:
	var min_bx: int = int(floor((center.x - reach) / BUCKET_SIZE))
	var max_bx: int = int(floor((center.x + reach) / BUCKET_SIZE))
	var min_bz: int = int(floor((center.y - reach) / BUCKET_SIZE))
	var max_bz: int = int(floor((center.y + reach) / BUCKET_SIZE))
	for bz in range(min_bz, max_bz + 1):
		for bx in range(min_bx, max_bx + 1):
			var k := Vector2i(bx, bz)
			if not buckets.has(k):
				buckets[k] = [item]
			else:
				buckets[k].append(item)


func _register_segment_in_buckets(buckets: Dictionary, seg: Dictionary) -> void:
	var a: Vector2 = seg["a"]
	var b: Vector2 = seg["b"]
	var pad: float = float(seg.get("half_width", 4.0)) + 24.0
	var min_bx: int = int(floor((minf(a.x, b.x) - pad) / BUCKET_SIZE))
	var max_bx: int = int(floor((maxf(a.x, b.x) + pad) / BUCKET_SIZE))
	var min_bz: int = int(floor((minf(a.y, b.y) - pad) / BUCKET_SIZE))
	var max_bz: int = int(floor((maxf(a.y, b.y) + pad) / BUCKET_SIZE))
	for bz in range(min_bz, max_bz + 1):
		for bx in range(min_bx, max_bx + 1):
			var k := Vector2i(bx, bz)
			if not buckets.has(k):
				buckets[k] = [seg]
			else:
				buckets[k].append(seg)