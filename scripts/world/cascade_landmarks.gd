class_name CascadeLandmarks
extends RefCounted

const PROPS_BASE: String = "res://assets/models/props/"
const PROPS_HD_BASE: String = "res://assets/models/props_hd/"

const CAMP_GEAR_POOL: Array[String] = [
	"trapper_hat", "thermal_balaclava", "waxed_bush_hat", "trucker_cap",
	"denim_chore_coat", "rain_poncho", "m65_field_jacket", "oilskin_duster", "storm_shell",
	"thermal_henley", "wool_mackinaw", "grid_fleece", "down_mid_vest",
	"carpenter_jeans", "bdu_cargo_pants", "rain_overpants", "softshell_pants",
	"fingerless_wool", "neoprene_gloves", "goretex_gloves",
	"muck_boots", "combat_boots", "trail_runners_gtx",
	"wool_scarf", "snow_gaiters", "microspikes",
]

const MEDICAL_LOOT_POOL: Array[String] = [
	"bandage", "splint", "antibiotics", "electrolytes", "hand_warmer",
]

const CAMPCRAFT_LOOT_POOL: Array[String] = [
	"canned_stew", "trail_mix", "alpine_meal", "purification_tabs", "water_filter", "stove_fuel", "camp_stove", "bivvy_sack", "sleeping_bag",
]

const ALPINE_GEAR_POOL: Array[String] = [
	"alpine_hood", "thermal_balaclava", "alpine_down_parka", "belay_anorak", "storm_shell",
	"merino_base_pro", "grid_fleece", "wool_mackinaw",
	"insulated_bibs", "softshell_pants", "rain_overpants",
	"insulated_mitts", "goretex_gloves", "neoprene_gloves",
	"alpine_boots", "combat_boots", "trail_runners_gtx",
	"steel_crampons", "snow_gaiters", "microspikes",
]
const KENNEY_BASE: String = "res://assets/models/kenney/"
const FOREST_BASE: String = "res://assets/models/forest/"

static var _scene_cache: Dictionary = {}


static func _load_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	var ps: PackedScene = ResourceLoader.load(path) as PackedScene
	if ps != null:
		_scene_cache[path] = ps
	return ps


static func build_landmark(site: Dictionary, sampler: TerrainSampler, assets: CascadeAssetBank) -> Dictionary:
	var root := Node3D.new()
	root.name = String(site["name"])
	var beacons: Array = []
	var swaying: Array = []
	var flickers: Array = []

	var kind: int = int(site["kind"])
	var pos2 := Vector2(float(site["pos"].x), float(site["pos"].z))
	var base_y: float = sampler.get_height(pos2.x, pos2.y)
	var anchor_world := Vector3(pos2.x, base_y, pos2.y)
	root.rotation.y = float(site.get("yaw", 0.0))

	match kind:
		WorldBlueprint.StructureKind.CRASH_SITE:
			_build_crash_site(root, assets, flickers)
		WorldBlueprint.StructureKind.BRIDGE:
			anchor_world = _build_river_bridge(root, site, sampler, assets, swaying, flickers)
		WorldBlueprint.StructureKind.RELAY_TOWER:
			_build_relay_tower_site(root, int(site["id"]), String(site["name"]), assets, beacons, swaying, flickers)
		WorldBlueprint.StructureKind.SAFE_HOUSE:
			var sub_sh: String = String(site.get("subtype", ""))
			_build_safehouse_cabin(root, int(site["id"]), assets, sub_sh == "fire_lookout", swaying, flickers)
		WorldBlueprint.StructureKind.INDUSTRIAL_HUB:
			_build_industrial_hub(root, site, assets, flickers)
		WorldBlueprint.StructureKind.QUARANTINE_GATE:
			_build_quarantine_gate(root, int(site["id"]), assets, flickers, bool(site.get("is_mountain_exit", false)))
		WorldBlueprint.StructureKind.TUNNEL_PORTAL:
			_build_tunnel_portal(root, int(site["id"]), assets, flickers)
		WorldBlueprint.StructureKind.CAMPSITE_OR_DECOY:
			_build_campsite(root, int(site["id"]), assets, beacons, flickers)
		WorldBlueprint.StructureKind.FINALE_CACHE:
			_build_finale_cache(root, assets, beacons, flickers)
		WorldBlueprint.StructureKind.RANGER_OUTPOST:
			_build_ranger_outpost(root, site, assets, swaying, flickers)
		WorldBlueprint.StructureKind.FORESTRY_WORKSITE:
			_build_forestry_worksite(root, site, assets, flickers)
		WorldBlueprint.StructureKind.ABANDONED_VEHICLE:
			_build_abandoned_vehicle(root, site, assets, flickers)
		WorldBlueprint.StructureKind.ROAD_BARRICADE:
			_build_road_barricade(root, site, assets, flickers)
		WorldBlueprint.StructureKind.ISOLATED_DISCOVERY:
			_build_isolated_discovery(root, site, assets, flickers)

	_build_storytelling_vignettes(root, site, anchor_world, sampler, assets)

	return {
		"id": int(site["id"]),
		"node": root,
		"anchor_world": anchor_world,
		"beacons": beacons,
		"swaying": swaying,
		"flickers": flickers,
	}


static func _build_crash_site(root: Node3D, assets: CascadeAssetBank, flickers: Array) -> void:
	# Kilometer 0 Highway Crash Site: real 246-node CC0 cargo_van.glb (CargoVan, forward = -X)
	# skidded across continuous 2-lane HIGHWAY_PAVED corridor (+Z = highway direction, +-5.2m asphalt).
	var mat_cable := ForestMaterials.build_dark_metal_material(Color(0.04, 0.04, 0.05), 0.85, 0.4)
	var mat_hazard := ForestMaterials.build_emissive_material(Color(1.0, 0.42, 0.08), 5.5)

	# 1. Realistic rural Cascade creosote-post & galvanized steel W-beam highway guardrails (+-5.4m), snapped open at right ditch
	_place_hd_highway_guardrail(root, assets)

	# 2. Real InnerScene CC0 Cargo Van resting flush on asphalt/shoulder ditch (tires min_y = 0.0)
	var van := Node3D.new()
	van.name = "WreckedCargoVan"
	van.position = Vector3(2.35, 0.05, -0.8)
	van.rotation = Vector3(-0.015, -PI * 0.5 + 0.34, -0.02) # Nose (-X) skewed toward right guardrail without sinking tires
	root.add_child(van)

	var van_ps: PackedScene = _load_scene("res://assets/models/vehicles/cargo_van.glb")
	if van_ps != null:
		var van_inst := van_ps.instantiate() as Node3D
		van_inst.name = "CargoVanModel"
		van.add_child(van_inst)
		_weather_vehicle(van_inst, Color(0.50, 0.54, 0.50), 0.52)
		_setup_hinged_passenger_door(van, van_inst)
		_attach_box_col(van, Vector3(0.0, 1.35, 0.0), Vector3(5.6, 2.4, 2.1), Vector3.ZERO)
	else:
		_add_box_col(van, Vector3(0.0, 1.1, 0.0), Vector3(5.6, 2.2, 2.1), assets.mat_rusted_iron)

	# Interior cabin markers (van local: forward=-X, driver=+Z, passenger=-Z) for real cab escape sequence
	var mk_eye := Marker3D.new(); mk_eye.name = "DriverEyeMarker"
	mk_eye.transform = Transform3D(Basis.looking_at(Vector3(-4.2, 1.24, 0.12) - Vector3(-1.20, 1.47, 0.47), Vector3.UP), Vector3(-1.20, 1.47, 0.47))
	van.add_child(mk_eye)

	var mk_bag := Marker3D.new(); mk_bag.name = "GrabBagMarker"
	mk_bag.transform = Transform3D(Basis.looking_at(Vector3(-1.32, 1.08, -0.55) - Vector3(-1.28, 1.44, 0.24), Vector3.UP), Vector3(-1.28, 1.44, 0.24))
	van.add_child(mk_bag)

	var mk_crouch := Marker3D.new(); mk_crouch.name = "CrouchDoorMarker"
	mk_crouch.transform = Transform3D(Basis.looking_at(Vector3(-1.55, 1.35, -1.85) - Vector3(-1.42, 1.44, -0.32), Vector3.UP), Vector3(-1.42, 1.44, -0.32))
	van.add_child(mk_crouch)

	var mk_kick := Marker3D.new(); mk_kick.name = "DoorKickMarker"
	mk_kick.transform = Transform3D(Basis.looking_at(Vector3(-1.55, 1.38, -2.20) - Vector3(-1.48, 1.48, -0.45), Vector3.UP), Vector3(-1.48, 1.48, -0.45))
	van.add_child(mk_kick)

	var mk_exit := Marker3D.new(); mk_exit.name = "ExitShoulderMarker"
	mk_exit.position = Vector3(-1.55, 0.0, -2.28)
	van.add_child(mk_exit)

	# Physical Rucksack & Duffel props on Two-person passenger bench seat cushion inside cab!
	var pack_mesh := _make_box(Vector3(0.36, 0.44, 0.28), ForestMaterials.build_canvas_material(Color(0.20, 0.26, 0.16)))
	pack_mesh.name = "CabSeatRucksack"
	pack_mesh.position = Vector3(-1.30, 1.22, -0.34)
	pack_mesh.rotation = Vector3(0.08, 0.3, -0.12)
	van.add_child(pack_mesh)
	var duff_mesh := _make_cyl(0.16, 0.56, ForestMaterials.build_canvas_material(Color(0.28, 0.22, 0.16)))
	duff_mesh.name = "CabSeatDuffel"
	duff_mesh.position = Vector3(-1.32, 1.14, -0.68)
	duff_mesh.rotation = Vector3(0.0, 0.15, PI * 0.5)
	van.add_child(duff_mesh)

	# Moody cool-storm interior dome + crisp green-amber instrument backlight (no neon orange washout)
	var cab_dome := OmniLight3D.new()
	cab_dome.position = Vector3(-1.35, 1.98, 0.0)
	cab_dome.light_color = Color(0.56, 0.68, 0.84)
	cab_dome.light_energy = 0.24
	cab_dome.omni_range = 2.1
	cab_dome.shadow_enabled = false
	van.add_child(cab_dome)

	var dash_strip := _make_box(Vector3(0.025, 0.040, 0.34), ForestMaterials.build_emissive_material(Color(0.28, 0.80, 0.54), 0.65))
	dash_strip.position = Vector3(-1.82, 1.21, 0.46)
	van.add_child(dash_strip)
	var hazard_led := _make_box(Vector3(0.022, 0.020, 0.045), ForestMaterials.build_emissive_material(Color(1.0, 0.22, 0.12), 0.95))
	hazard_led.position = Vector3(-1.82, 1.25, 0.18)
	van.add_child(hazard_led)
	var dash_lt := OmniLight3D.new()
	dash_lt.position = Vector3(-1.75, 1.22, 0.46)
	dash_lt.light_color = Color(0.42, 0.78, 0.62)
	dash_lt.light_energy = 0.14
	dash_lt.omni_range = 0.60
	van.add_child(dash_lt)

	for hz in [-0.72, 0.72]:
		var head_spot := SpotLight3D.new()
		head_spot.position = Vector3(-2.98, 0.72, hz)
		head_spot.rotation_degrees = Vector3(-5.0, 90.0, 0.0) # -X forward!
		head_spot.light_color = Color(1.0, 0.92, 0.76)
		head_spot.light_energy = 7.2
		head_spot.light_volumetric_fog_energy = 4.6
		head_spot.spot_range = 32.0
		head_spot.spot_angle = 34.0
		head_spot.shadow_enabled = false
		van.add_child(head_spot)

	var haz_lt := OmniLight3D.new()
	haz_lt.position = Vector3(3.15, 0.85, 0.0)
	haz_lt.light_color = Color(1.0, 0.40, 0.08)
	haz_lt.light_energy = 1.8
	haz_lt.light_volumetric_fog_energy = 1.6
	haz_lt.omni_range = 3.2
	haz_lt.shadow_enabled = false
	van.add_child(haz_lt)
	flickers.append({"light": haz_lt, "base": 1.8, "speed": 4.2, "phase": 0.4})

	# 3. Fallen pine, solid 360-deg highway shoulder boulders, magnesium road flare & utility line across hood
	_place_gltf(FOREST_BASE + "dead_tree_trunk/dead_tree_trunk.gltf", root, "CrashedFallenPine", Vector3(3.4, 0.08, -4.6), Vector3(0.04, 1.15, 0.08), Vector3.ONE * 1.42)
	_place_gltf(FOREST_BASE + "boulder_01/boulder_01.gltf", root, "HighwayCutRock_L1", Vector3(-6.8, -0.30, -4.2), Vector3(0.08, 0.85, -0.05), Vector3.ONE * 2.4)
	_place_gltf(FOREST_BASE + "boulder_01/boulder_01.gltf", root, "HighwayCutRock_L2", Vector3(-7.4, -0.38, -2.5), Vector3(-0.05, 2.3, 0.10), Vector3.ONE * 1.85)
	_place_gltf(FOREST_BASE + "boulder_01/boulder_01.gltf", root, "HighwayCutRock_R1", Vector3(7.1, -0.32, 3.8), Vector3(0.06, -2.15, 0.04), Vector3.ONE * 2.3)
	_place_gltf(FOREST_BASE + "boulder_01/boulder_01.gltf", root, "HighwayCutRock_R2", Vector3(7.6, -0.40, 1.9), Vector3(-0.08, 1.4, -0.06), Vector3.ONE * 1.75)

	# Active burning magnesium crash flare casting fiery crimson reflections behind van shoulder
	var flare_mesh := _make_cyl(0.025, 0.30, ForestMaterials.build_emissive_material(Color(1.0, 0.14, 0.08), 8.5))
	flare_mesh.position = Vector3(4.85, 0.04, 2.75)
	flare_mesh.rotation = Vector3(PI * 0.5, 0.48, 0.0)
	root.add_child(flare_mesh)
	var flare_lt := OmniLight3D.new()
	flare_lt.position = Vector3(4.85, 0.25, 2.75)
	flare_lt.light_color = Color(1.0, 0.16, 0.08)
	flare_lt.light_energy = 4.2
	flare_lt.light_volumetric_fog_energy = 2.6
	flare_lt.omni_range = 14.0
	flare_lt.shadow_enabled = true
	root.add_child(flare_lt)
	flickers.append({"light": flare_lt, "base": 4.2, "speed": 11.5, "phase": 0.7})

	var pole := Node3D.new()
	pole.name = "SnappedCrashPole"
	pole.position = Vector3(6.3, -0.15, -5.8)
	pole.rotation = Vector3(0.10, -0.3, 0.38)
	root.add_child(pole)
	var hd_pole: ArrayMesh = ForestMaterials.extract_gltf_kit_mesh(PROPS_HD_BASE + "modular_electricity_poles/modular_electricity_poles.gltf", ["preset_03_*"], Vector3(-6.5, 0.0, 0.0), false, true, 0.25)
	if hd_pole != null:
		var p_mi := MeshInstance3D.new(); p_mi.mesh = hd_pole; p_mi.scale = Vector3.ONE * 1.26
		pole.add_child(p_mi)
	else:
		var shaft := _make_cyl(0.15, 7.6, assets.mat_creosote); shaft.position = Vector3(0.0, 3.8, 0.0); pole.add_child(shaft)

	var wire_top: Vector3 = pole.position + (Basis.from_euler(pole.rotation) * Vector3(-0.6, 7.1, 0.0))
	var wire_road: Vector3 = van.position + (Basis.from_euler(van.rotation) * Vector3(-2.35, 1.32, 0.12))
	_add_catenary(root, wire_top, wire_road, 0.85, 12, mat_cable)
	var spark_lt := OmniLight3D.new()
	spark_lt.position = wire_road + Vector3(0.0, 0.20, 0.0)
	spark_lt.light_color = Color(0.58, 0.84, 1.0)
	spark_lt.light_energy = 2.8
	spark_lt.light_volumetric_fog_energy = 3.0
	spark_lt.omni_range = 10.5
	spark_lt.shadow_enabled = false
	root.add_child(spark_lt)
	flickers.append({"light": spark_lt, "base": 2.8, "speed": 14.5, "phase": 1.1})

	# 4. Grounded crash cargo clusters & salvageable gear along passenger shoulder & rear spill
	_place_gltf(PROPS_HD_BASE + "concrete_road_barrier_02/concrete_road_barrier_02.gltf", root, "CrashBarrier_A", Vector3(-3.8, 0.0, 4.6), Vector3(0.0, -0.25, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "concrete_road_barrier_02/concrete_road_barrier_02.gltf", root, "CrashBarrier_B", Vector3(-2.6, 0.0, -6.5), Vector3(0.0, 0.38, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "utility_box_02/utility_box_02.gltf", root, "CrashRoadUtility", Vector3(6.8, 0.0, -4.4), Vector3(0.0, -0.45, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "wooden_crate_02/wooden_crate_02.gltf", root, "CrashSpillCrateA", Vector3(2.8, 0.02, 5.2), Vector3(0.0, 0.62, 0.0), Vector3.ONE * 1.1)
	_place_gltf(PROPS_BASE + "Barrel_01/Barrel_01.gltf", root, "CrashSpillDrum", Vector3(6.2, 0.0, 4.6), Vector3(0.0, -0.45, 0.0), Vector3.ONE * 1.15)
	_place_gltf(PROPS_HD_BASE + "clipboard/clipboard.gltf", root, "CrashRouteLog", Vector3(4.0, 0.04, -2.5), Vector3(0.0, 0.85, 0.0), Vector3.ONE * 1.35)
	_place_gltf(PROPS_HD_BASE + "wooden_military_crate/wooden_military_crate.gltf", root, "SpilledCargoCrate", Vector3(0.4, 0.06, 4.3), Vector3(0.0, 0.42, 0.0), Vector3.ONE * 0.92)
	_tag_interactable(root, Vector3(0.4, 0.25, 4.3), Vector3(1.1, 0.55, 0.6), "pickup", "Salvage Spare Batteries & Flares", {"pickup_id": "crash_crate", "loot_kind": "battery"})
	_place_gltf(PROPS_HD_BASE + "medical_box/medical_box.gltf", root, "CrashTraumaKit", Vector3(-0.9, 0.06, 2.3), Vector3(0.0, -0.55, 0.0), Vector3.ONE * 1.1)
	_tag_interactable(root, Vector3(-0.9, 0.14, 2.3), Vector3(0.55, 0.35, 0.45), "pickup", "Take Emergency Medkit", {"pickup_id": "crash_medkit", "loot_kind": "medkit"})
	_place_gltf(PROPS_HD_BASE + "metal_toolbox/metal_toolbox.gltf", root, "CrashToolbox", Vector3(-1.8, 0.06, 3.2), Vector3(0.0, 0.85, 0.0), Vector3.ONE * 1.1)
	_tag_interactable(root, Vector3(-1.8, 0.15, 3.2), Vector3(0.55, 0.35, 0.45), "pickup", "Search Mechanic Case (Spark Plug)", {"pickup_id": "crash_plug", "loot_kind": "spark_plug"})
	_place_gltf(PROPS_HD_BASE + "metal_jerrycan_green/metal_jerrycan_green.gltf", root, "CrashDieselCan", Vector3(1.3, 0.06, 3.5), Vector3(0.0, -0.25, 0.0), Vector3.ONE)
	_tag_interactable(root, Vector3(1.3, 0.25, 3.5), Vector3(0.5, 0.5, 0.5), "pickup", "Take 5L Diesel Jerrycan", {"pickup_id": "crash_diesel", "loot_kind": "diesel"})
	_place_gltf(PROPS_HD_BASE + "seadogs_compass/seadogs_compass.gltf", root, "CrashCompassPickup", Vector3(-2.9, 0.08, 1.5), Vector3(0.0, 0.7, 0.0), Vector3.ONE * 1.3)
	_tag_interactable(root, Vector3(-2.9, 0.18, 1.5), Vector3(0.55, 0.4, 0.55), "pickup", "Pick Up Dropped Lensatic Compass", {"pickup_id": "crash_compass", "loot_kind": "compass"})
	# Clustered neatly along rear cargo spill & passenger ditch verge
	_spawn_clothing_cache(root, Vector3(2.4, 0.0, 3.8), "crash_gear_1", "trapper_hat", assets, 0.4)
	_spawn_clothing_cache(root, Vector3(3.4, 0.0, 4.4), "crash_gear_2", "grid_fleece", assets, -0.3)
	_spawn_clothing_cache(root, Vector3(1.8, 0.0, 4.9), "crash_gear_3", "microspikes", assets, 0.9)
	_spawn_clothing_cache(root, Vector3(-2.9, 0.0, 2.8), "crash_filter", "water_filter", assets, 0.3)
	_spawn_clothing_cache(root, Vector3(-3.3, 0.0, 3.7), "crash_alpine_meal", "alpine_meal", assets, -0.5)
	_spawn_clothing_cache(root, Vector3(-2.5, 0.0, 0.5), "crash_med_splint", "splint", assets, 0.7)
	_spawn_clothing_cache(root, Vector3(-3.1, 0.0, -3.2), "crash_bivvy", "bivvy_sack", assets, -0.4)
	_dress_highway_shoulders(root, 404)


static func _setup_hinged_passenger_door(van_root: Node3D, van_inst: Node3D) -> void:
	var hinge := Node3D.new()
	hinge.name = "PassengerDoorHinge"
	hinge.position = Vector3(-2.09, 0.50, -1.00) # Exact front hinge seam of CargoVan passenger door
	van_root.add_child(hinge)

	var door_parts: Array[String] = [
		"Passenger cab door",
		"Cab door window glazing_001",
		"Cab door window rubber seal_001",
		"Cab door pull handle_001",
		"Commercial door mirror arm_001",
		"Commercial door mirror glass_001",
		"Commercial door mirror housing_001",
		"Commercial door mirror lower convex divider_001",
	]
	var stack: Array[Node] = [van_inst]
	var found: Array[Node3D] = []
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Node3D and String(cur.name) in door_parts:
			found.append(cur as Node3D)
		for ch in cur.get_children():
			stack.append(ch)
	var rel_xforms: Array[Transform3D] = []
	for dn in found:
		var xf: Transform3D = dn.transform
		var p: Node = dn.get_parent()
		while p != null and p != van_inst:
			if p is Node3D:
				xf = (p as Node3D).transform * xf
			p = p.get_parent()
		rel_xforms.append(xf)
	for i in range(found.size()):
		var dn := found[i]
		dn.owner = null
		dn.get_parent().remove_child(dn)
		hinge.add_child(dn)
		dn.transform = Transform3D(Basis.IDENTITY, -hinge.position) * rel_xforms[i]


static func _build_river_bridge(root: Node3D, site: Dictionary, sampler: TerrainSampler, assets: CascadeAssetBank, swaying: Array, flickers: Array) -> Vector3:
	var px: float = float(site["pos"].x)
	var pz: float = float(site["pos"].z)
	var yaw: float = float(site.get("yaw", 0.0))
	root.rotation.y = yaw

	var dir := Vector2(sin(yaw), cos(yaw))
	var rkind: int = int(site.get("route_kind", WorldBlueprint.RouteKind.LOG_TRAIL_DIRT))
	var mid_sp: Dictionary = sampler.sample_point(px, pz)
	var water_y: float = float(mid_sp["river_water_y"])
	var hw: float = clampf(float(mid_sp["river_half_width"]), 3.2, 11.5)
	var br_w: float = 5.8 if rkind == WorldBlueprint.RouteKind.HIGHWAY_PAVED else 3.8
	var br_l: float = clampf(hw * 2.1 + 3.0, 9.5, 22.0)

	const RAMP_RUN: float = 8.4
	var aft_h: float = sampler.get_height(px - dir.x * (br_l * 0.5 + RAMP_RUN), pz - dir.y * (br_l * 0.5 + RAMP_RUN))
	var fore_h: float = sampler.get_height(px + dir.x * (br_l * 0.5 + RAMP_RUN), pz + dir.y * (br_l * 0.5 + RAMP_RUN))
	var mid_h: float = sampler.get_height(px, pz)
	var avg_bank: float = (aft_h + fore_h) * 0.5
	var deck_y: float = maxf(maxf(water_y + 0.72, mid_h + 0.55), minf(maxf(aft_h, fore_h) + 0.14, avg_bank + 0.24))

	var mat_deck: Material = assets.mat_concrete if rkind == WorldBlueprint.RouteKind.HIGHWAY_PAVED else assets.mat_plank
	var mat_rail: Material = assets.mat_rusted_iron if rkind == WorldBlueprint.RouteKind.RAIL_SPUR else assets.mat_creosote

	_add_box_col(root, Vector3(0.0, -0.14, 0.0), Vector3(br_w, 0.28, br_l), mat_deck)

	for beam_x in [-br_w * 0.40, 0.0, br_w * 0.40]:
		var beam := _make_box(Vector3(0.28, 0.36, br_l + 0.4), assets.mat_creosote)
		beam.position = Vector3(beam_x, -0.44, 0.0)
		root.add_child(beam)

	# Sloped bank approach ramps connecting bridge deck gently down onto road shoulders
	for end_val in [-1.0, 1.0]:
		var end_s: float = float(end_val)
		var bank_p: Vector2 = Vector2(px, pz) + dir * (end_s * (br_l * 0.5 + RAMP_RUN))
		var bank_h: float = sampler.get_height(bank_p.x, bank_p.y) - 0.04
		var local_tip_y: float = bank_h - deck_y
		var ramp_len: float = sqrt(RAMP_RUN * RAMP_RUN + local_tip_y * local_tip_y)
		var slope_pitch: float = atan2(local_tip_y, RAMP_RUN) * (-end_s)
		var r_pos := Vector3(0.0, local_tip_y * 0.5 - 0.14, end_s * (br_l * 0.5 + RAMP_RUN * 0.5))
		var ramp := _make_box(Vector3(br_w, 0.26, ramp_len + 0.35), mat_deck)
		ramp.position = r_pos
		ramp.rotation.x = slope_pitch
		root.add_child(ramp)
		_attach_box_col(root, r_pos, Vector3(br_w, 0.28, ramp_len + 0.35), Vector3(slope_pitch, 0.0, 0.0))

	# Guardrails & water piers
	for side_x in [-br_w * 0.5 + 0.16, br_w * 0.5 - 0.16]:
		var top_r := _make_box(Vector3(0.14, 0.12, br_l), mat_rail)
		top_r.position = Vector3(side_x, 0.96, 0.0)
		root.add_child(top_r)
		_attach_box_col(root, Vector3(side_x, 0.52, 0.0), Vector3(0.24, 1.05, br_l), Vector3.ZERO)

		var step_z: float = br_l * 0.35
		for pz_off in [-step_z, 0.0, step_z]:
			var post := _make_box(Vector3(0.16, 1.05, 0.16), mat_rail)
			post.position = Vector3(side_x, 0.52, pz_off)
			root.add_child(post)
			var pier := _make_cyl(0.22, 5.5, assets.mat_creosote)
			pier.position = Vector3(side_x, -2.9, pz_off)
			root.add_child(pier)

	if rkind == WorldBlueprint.RouteKind.RAIL_SPUR:
		for rx in [-0.72, 0.72]:
			var rail := _make_box(Vector3(0.10, 0.14, br_l + 6.0), assets.mat_rusted_iron)
			rail.position = Vector3(rx, 0.07, 0.0)
			root.add_child(rail)

	# Bridge marker post & swaying storm lantern casting golden ripples across river water
	var lpost := _make_cyl(0.07, 2.5, assets.mat_creosote)
	lpost.position = Vector3(-br_w * 0.5 + 0.16, 1.25, br_l * 0.35)
	root.add_child(lpost)
	var larm := _make_box(Vector3(0.55, 0.09, 0.09), assets.mat_dark_wood)
	larm.position = Vector3(-br_w * 0.5 + 0.40, 2.42, br_l * 0.35)
	root.add_child(larm)
	_attach_swaying_lantern(root, Vector3(-br_w * 0.5 + 0.62, 2.38, br_l * 0.35), assets, swaying, flickers, Color(1.0, 0.62, 0.24), 4.2)

	# Concrete bridge wing abutments + river-edge mossy rock outcrops framing crossing
	for end_s in [-1.0, 1.0]:
		var ab_pos := Vector3(0.0, -1.15, float(end_s) * (br_l * 0.5 + 0.5))
		_add_box_col(root, ab_pos, Vector3(br_w + 1.4, 2.2, 1.6), assets.mat_concrete)
		_place_gltf(FOREST_BASE + "boulder_01/boulder_01.gltf", root, "RiverRock_%d" % int(end_s), Vector3(br_w * 0.68 * float(end_s), -2.85, float(end_s) * (br_l * 0.56)), Vector3(0.05, float(end_s) * 1.1, 0.0), Vector3.ONE * 2.25)

	return Vector3(px, deck_y, pz)


static func _build_relay_tower_site(root: Node3D, site_id: int, site_name: String, assets: CascadeAssetBank, beacons: Array, swaying: Array, flickers: Array) -> void:
	var mat_steel: StandardMaterial3D = ForestMaterials.build_dark_metal_material(Color(0.28, 0.30, 0.31), 0.58, 0.85)
	var mat_red: StandardMaterial3D = ForestMaterials.build_dark_metal_material(Color(0.38, 0.14, 0.12), 0.65, 0.65)
	var mat_cable := ForestMaterials.build_dark_metal_material(Color(0.04, 0.04, 0.05), 0.85, 0.4)

	var tower := Node3D.new()
	tower.position = Vector3(4.2, 0.0, -2.6)
	root.add_child(tower)
	_add_box_col(tower, Vector3(0.0, 0.15, 0.0), Vector3(4.2, 0.5, 4.2), assets.mat_concrete)

	var bays: int = 8
	var tower_h: float = 26.0
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for b in range(bays):
		var t0: float = float(b) / float(bays)
		var t1: float = float(b + 1) / float(bays)
		var y0: float = 0.25 + t0 * tower_h
		var y1: float = 0.25 + t1 * tower_h
		var r0: float = lerpf(1.45, 0.42, t0)
		var r1: float = lerpf(1.45, 0.42, t1)
		var leg_mat: Material = mat_steel if (b % 2 == 0) else mat_red
		for c in range(4):
			var cn: int = (c + 1) % 4
			var p0 := Vector3(corners[c].x * r0, y0, corners[c].y * r0)
			var p1 := Vector3(corners[c].x * r1, y1, corners[c].y * r1)
			var p1_n := Vector3(corners[cn].x * r1, y1, corners[cn].y * r1)
			_add_strut(tower, p0, p1, 0.065, leg_mat)
			_add_strut(tower, p1, p1_n, 0.036, mat_steel)
			_add_strut(tower, p0, p1_n, 0.025, mat_steel)

	var spire := _make_cyl(0.055, 4.0, mat_steel)
	spire.position = Vector3(0.0, tower_h + 2.1, 0.0)
	tower.add_child(spire)

	var mat_beacon: StandardMaterial3D = ForestMaterials.build_emissive_material(Color(1.0, 0.12, 0.08), 11.0)
	var bulb := MeshInstance3D.new()
	var sph := SphereMesh.new(); sph.radius = 0.28; sph.height = 0.56
	bulb.mesh = sph; bulb.material_override = mat_beacon
	bulb.position = Vector3(0.0, tower_h + 4.2, 0.0)
	tower.add_child(bulb)

	var b_lt := OmniLight3D.new()
	b_lt.position = Vector3(0.0, tower_h + 4.3, 0.0)
	b_lt.light_color = Color(1.0, 0.12, 0.08)
	b_lt.light_energy = 9.0
	b_lt.omni_range = 38.0
	b_lt.shadow_enabled = false
	tower.add_child(b_lt)
	beacons.append({"light": b_lt, "mat": mat_beacon, "base": 9.0})

	# Operator maintenance shack beside tower (slab top = +0.10)
	var shack := Node3D.new()
	shack.position = Vector3(-4.2, 0.0, 1.4)
	shack.rotation.y = 0.85
	root.add_child(shack)
	_build_simple_shack_shell(shack, 4.4, 3.6, 2.75, assets, true)

	_place_gltf(PROPS_BASE + "WoodenTable_01/WoodenTable_01.gltf", shack, "Desk", Vector3(0.85, 0.10, 0.1), Vector3.ZERO, Vector3.ONE * 1.22)
	var desk_top_y: float = 0.77
	_place_gltf(PROPS_HD_BASE + "vintage_radio_transceiver/vintage_radio_transceiver.gltf", shack, "RelayTransceiver", Vector3(0.42, desk_top_y, 0.08), Vector3(0.0, -0.35, 0.0), Vector3.ONE * 1.05)
	_tag_interactable(shack, Vector3(0.42, desk_top_y + 0.14, 0.08), Vector3(0.65, 0.42, 0.55), "radio_box", "Toggle Relay Radio Box", {"radio_id": "relay_rad_%d" % site_id, "radio_label": "Relay VHF Transceiver"})
	_place_gltf(PROPS_BASE + "cassette_player/cassette_player.gltf", shack, "RadioDeck", Vector3(1.08, desk_top_y, 0.16), Vector3(0.0, 0.35, 0.0), Vector3.ONE * 1.3)
	_tag_interactable(shack, Vector3(1.08, desk_top_y + 0.14, 0.16), Vector3(0.52, 0.36, 0.45), "radio_box_take", "Pick Up Portable Radio Box", {"radio_id": "relay_deck_%d" % site_id, "radio_label": "Portable Cassette Radio"})
	_place_gltf(PROPS_HD_BASE + "vintage_oil_lamp/vintage_oil_lamp.gltf", shack, "DeskOilLamp", Vector3(0.18, desk_top_y, -0.14), Vector3.ZERO, Vector3.ONE * 0.65)
	_place_gltf(PROPS_BASE + "ammo_box/ammo_box.gltf", shack, "ToolCase", Vector3(1.48, desk_top_y, 0.0), Vector3(0.0, -0.4, 0.0), Vector3.ONE * 1.3)
	_place_gltf(PROPS_BASE + "WoodenChair_01/WoodenChair_01.gltf", shack, "OperatorChair", Vector3(0.82, 0.10, -0.58), Vector3(0.0, 0.25, 0.0), Vector3.ONE * 0.36)
	_place_gltf(PROPS_BASE + "caged_hanging_light/caged_hanging_light.gltf", shack, "ShackCeilingLamp", Vector3(0.0, 2.77, 0.0), Vector3.ZERO, Vector3.ONE * 0.72)

	_place_gltf(PROPS_BASE + "Barrel_01/Barrel_01.gltf", shack, "DieselDrum", Vector3(-2.6, 0.0, -0.5), Vector3.ZERO, Vector3.ONE * 1.1)
	_tag_interactable(shack, Vector3(-2.6, 0.45, -0.5), Vector3(0.7, 0.95, 0.7), "pickup", "Siphon Diesel Fuel", {"pickup_id": "relay_diesel_%d" % site_id, "loot_kind": "diesel"})
	_place_gltf(PROPS_HD_BASE + "portable_generator/portable_generator.gltf", shack, "RelayGenerator", Vector3(-2.9, 0.0, 0.6), Vector3(0.0, 0.7, 0.0), Vector3.ONE * 1.2)
	_tag_interactable(shack, Vector3(-2.9, 0.35, 0.6), Vector3(1.0, 0.75, 0.8), "generator", "Service & Start Relay Generator", {"site_id": site_id})
	_place_gltf(PROPS_HD_BASE + "power_box_01/power_box_01.gltf", shack, "RelayBreakerBox", Vector3(2.33, 1.45, 0.2), Vector3(0.0, PI * 0.5, 0.0), Vector3.ONE * 1.2)
	_tag_interactable(shack, Vector3(2.45, 1.45, 0.2), Vector3(0.55, 0.7, 0.55), "relay_breaker", "Throw Relay Main Breaker", {"site_id": site_id, "site_name": site_name})
	_place_gltf(PROPS_HD_BASE + "wooden_military_crate/wooden_military_crate.gltf", root, "TowerCrate", Vector3(1.5, 0.0, -2.5), Vector3(0.0, -0.45, 0.0), Vector3.ONE * 0.85)
	_tag_interactable(root, Vector3(1.5, 0.25, -2.5), Vector3(1.1, 0.55, 0.6), "pickup", "Loot Supply Crate (Flares)", {"pickup_id": "relay_crate_%d" % site_id, "loot_kind": "flare"})
	var relg1: String = _pick_gear(ALPINE_GEAR_POOL, site_id * 17 + 3)
	var relg2: String = _pick_gear(ALPINE_GEAR_POOL, site_id * 19 + 8)
	_spawn_clothing_cache(root, Vector3(-2.4, 0.0, 2.2), "rel_gear_a_%d" % site_id, relg1, assets, 0.6)
	_spawn_clothing_cache(root, Vector3(2.8, 0.0, 1.9), "rel_gear_b_%d" % site_id, relg2, assets, -0.4)
	_place_gltf(PROPS_HD_BASE + "utility_box_01/utility_box_01.gltf", tower, "TowerUtilityBox", Vector3(-2.3, 0.0, 1.5), Vector3(0.0, 0.65, 0.0), Vector3.ONE)
	var sanc_lt := OmniLight3D.new()
	sanc_lt.position = Vector3(-1.5, 4.2, 2.2)
	sanc_lt.light_color = Color(0.95, 0.90, 0.76)
	sanc_lt.omni_range = 24.0
	sanc_lt.visible = false
	sanc_lt.set_meta("sanctuary_light", true)
	sanc_lt.set_meta("powered_energy", 6.5)
	root.add_child(sanc_lt)
	_place_gltf(PROPS_HD_BASE + "portable_searchlight/portable_searchlight.gltf", root, "TowerSearchlight", Vector3(0.2, 0.0, 4.4), Vector3(0.0, 2.55, 0.0), Vector3.ONE * 1.15)
	_place_gltf(PROPS_HD_BASE + "worn_metal_rack/worn_metal_rack.gltf", shack, "OperatorRack", Vector3(-1.55, 0.10, -1.05), Vector3(0.0, 0.0, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "tool_cart/tool_cart.gltf", tower, "TowerToolCart", Vector3(-2.6, 0.0, -0.8), Vector3(0.0, 0.45, 0.0), Vector3.ONE)
	_place_chainlink_run(root, Vector3(-3.8, 0.0, -5.8), 4, 0.0)
	_place_gltf(PROPS_HD_BASE + "utility_box_02/utility_box_02.gltf", root, "RelaySwitchBox", Vector3(-1.4, 0.0, -4.8), Vector3(0.0, 0.25, 0.0), Vector3.ONE)
	_place_chainlink_run(root, Vector3(1.0, 0.0, -5.6), 4, 0.0)

	# Deep foundation skirt under tower pad & shack so hillside edges never float
	_add_box_col(tower, Vector3(0.0, -0.85, 0.0), Vector3(4.3, 1.8, 4.3), assets.mat_concrete)
	_add_box_col(shack, Vector3(0.0, -0.75, 0.0), Vector3(4.6, 1.5, 3.8), assets.mat_concrete)

	_attach_swaying_lantern(shack, Vector3(-1.55, 2.15, 2.05), assets, swaying, flickers, Color(1.0, 0.62, 0.24), 3.6)
	_add_catenary(root, shack.position + Vector3(1.5, 2.6, 0.0), tower.position + Vector3(-1.2, 2.4, 0.0), 0.55, 8, mat_cable)
	_dress_clearing_perimeter(root, 4.2, 12.5, 26, site_id * 17 + 3, true)


static func _build_safehouse_cabin(root: Node3D, site_id: int, assets: CascadeAssetBank, elevated_lookout: bool, swaying: Array, flickers: Array) -> void:
	var deck_h: float = 4.2 if elevated_lookout else 0.0
	var deck := Node3D.new()
	deck.name = "DeckFloor"
	deck.position = Vector3(0.0, deck_h, 0.0)
	root.add_child(deck)

	if elevated_lookout:
		for sx in [-2.2, 2.2]:
			for sz in [-1.8, 1.8]:
				var stilt := _make_cyl(0.16, deck_h + 1.4, assets.mat_creosote)
				stilt.position = Vector3(sx, -deck_h * 0.5 - 0.5, sz)
				deck.add_child(stilt)
		# Walkable ramp stairs up to elevated lookout porch
		var ramp_pos := Vector3(-1.2, -deck_h * 0.5, 4.4)
		var r_pitch: float = atan2(deck_h, 5.2)
		var ramp_mesh := _make_box(Vector3(1.4, 0.18, 6.6), assets.mat_plank)
		ramp_mesh.position = ramp_pos
		ramp_mesh.rotation.x = r_pitch
		deck.add_child(ramp_mesh)
		_attach_box_col(deck, ramp_pos, Vector3(1.4, 0.20, 6.6), Vector3(r_pitch, 0.0, 0.0))
	else:
		# Grounded cabin pier skirt so corners never overhang sloping clearings
		_add_box_col(deck, Vector3(0.0, -0.85, 0.0), Vector3(5.0, 1.7, 4.2), assets.mat_concrete)

	_build_simple_shack_shell(deck, 4.8, 4.0, 2.85, assets, true)
	var pipe := _make_cyl(0.11, 2.95, assets.mat_rusted_iron)
	pipe.position = Vector3(-1.55, 2.25, -1.15)
	deck.add_child(pipe)

	# Interior Poly Haven barrel_stove woodstove & vintage_day_bed cot (ZERO primitive box props)
	_place_gltf(PROPS_HD_BASE + "barrel_stove/barrel_stove.gltf", deck, "CabinStove", Vector3(-1.55, 0.10, -1.15), Vector3(0.0, 0.45, 0.0), Vector3.ONE)
	_tag_interactable(deck, Vector3(-1.55, 0.52, -1.15), Vector3(0.85, 0.90, 0.85), "stove", "Warm / Boil Water at Woodstove", {"site_id": site_id})
	var stove_glow := _make_box(Vector3(0.24, 0.12, 0.04), ForestMaterials.build_emissive_material(Color(1.0, 0.42, 0.10), 4.5))
	stove_glow.position = Vector3(-1.50, 0.48, -0.84)
	deck.add_child(stove_glow)
	var stove_lt := OmniLight3D.new()
	stove_lt.position = Vector3(-1.45, 0.60, -0.65)
	stove_lt.light_color = Color(1.0, 0.48, 0.14)
	stove_lt.light_energy = 1.65
	stove_lt.omni_range = 3.4
	deck.add_child(stove_lt)

	_place_gltf(PROPS_HD_BASE + "vintage_day_bed/vintage_day_bed.gltf", deck, "CabinCot", Vector3(-1.25, 0.10, 0.78), Vector3(0.0, PI * 0.5, 0.0), Vector3.ONE)
	_tag_interactable(deck, Vector3(-1.25, 0.48, 0.78), Vector3(1.1, 0.75, 2.0), "cot", "Sleep & Recover on Cabin Cot", {"site_id": site_id})

	_place_gltf(PROPS_BASE + "WoodenTable_01/WoodenTable_01.gltf", deck, "CabinTable", Vector3(1.0, 0.10, -0.4), Vector3.ZERO, Vector3.ONE * 1.20)
	var cab_top: float = 0.759
	_place_gltf(PROPS_HD_BASE + "vintage_oil_lamp/vintage_oil_lamp.gltf", deck, "CabinOilLamp", Vector3(1.25, cab_top, -0.42), Vector3.ZERO, Vector3.ONE * 0.65)
	_place_gltf(PROPS_BASE + "cassette_player/cassette_player.gltf", deck, "CabinTape", Vector3(0.68, cab_top, -0.35), Vector3(0.0, 0.35, 0.0), Vector3.ONE * 1.25)
	_tag_interactable(deck, Vector3(0.68, cab_top + 0.12, -0.35), Vector3(0.50, 0.36, 0.45), "radio_box", "Toggle Cabin Cassette Radio", {"radio_id": "cabin_rad_%d" % site_id, "radio_label": "Cabin Cassette Box"})
	_place_gltf(PROPS_HD_BASE + "medical_box/medical_box.gltf", deck, "CabinFirstAid", Vector3(1.42, cab_top, -0.35), Vector3(0.0, 0.4, 0.0), Vector3.ONE)
	_tag_interactable(deck, Vector3(1.42, cab_top + 0.08, -0.35), Vector3(0.55, 0.3, 0.4), "pickup", "Take Cabin Medkit", {"pickup_id": "sh_med_%d" % site_id, "loot_kind": "medkit"})
	_place_gltf(PROPS_HD_BASE + "russian_food_cans_01/russian_food_cans_01.gltf", deck, "CabinCans", Vector3(0.95, cab_top, -0.62), Vector3(0.0, -0.5, 0.0), Vector3.ONE)
	_tag_interactable(deck, Vector3(0.95, cab_top + 0.08, -0.62), Vector3(0.48, 0.28, 0.42), "pickup", "Take Cabin Rations", {"pickup_id": "sh_rat_%d" % site_id, "loot_kind": "ration"})
	_place_gltf(PROPS_HD_BASE + "plastic_bottle_gallon/plastic_bottle_gallon.gltf", deck, "CabinWater", Vector3(1.56, 0.10, 0.35), Vector3(0.0, 0.6, 0.0), Vector3.ONE * 1.15)
	_place_gltf(PROPS_HD_BASE + "metal_jerrycan_green/metal_jerrycan_green.gltf", root, "CabinJerrycan", Vector3(-2.6, 0.0, 0.25), Vector3(0.0, -0.35, 0.0), Vector3.ONE)
	_tag_interactable(root, Vector3(-2.6, 0.25, 0.25), Vector3(0.5, 0.5, 0.5), "pickup", "Take 5L Diesel Jerrycan", {"pickup_id": "sh_diesel_%d" % site_id, "loot_kind": "diesel"})
	var shg1: String = _pick_gear(ALPINE_GEAR_POOL if elevated_lookout else CAMP_GEAR_POOL, site_id * 5 + 2)
	var shg2: String = _pick_gear(ALPINE_GEAR_POOL, site_id * 9 + 7)
	_spawn_clothing_cache(root, Vector3(2.8, 0.0, 1.6), "sh_gear_a_%d" % site_id, shg1, assets, 0.3)
	_spawn_clothing_cache(root, Vector3(-2.8, 0.0, -1.9), "sh_gear_b_%d" % site_id, shg2, assets, -0.6)
	_spawn_clothing_cache(root, Vector3(2.1, 0.0, -2.2), "sh_rep_%d" % site_id, "repair_kit", assets, 0.9)
	_spawn_clothing_cache(deck, Vector3(-1.85, 0.10, 2.55), "sh_food_%d" % site_id, _pick_gear(CAMPCRAFT_LOOT_POOL, site_id * 7 + 1), assets, 0.6)
	_spawn_clothing_cache(deck, Vector3(1.85, 0.10, 2.55), "sh_med_pack_%d" % site_id, _pick_gear(MEDICAL_LOOT_POOL, site_id * 9 + 2), assets, -0.3)
	_place_gltf(PROPS_BASE + "WoodenChair_01/WoodenChair_01.gltf", deck, "CabinChair", Vector3(0.45, 0.10, -0.88), Vector3(0.0, 0.5, 0.0), Vector3.ONE * 0.36)
	_place_gltf(PROPS_BASE + "caged_hanging_light/caged_hanging_light.gltf", deck, "CabinCeilingLamp", Vector3(0.0, 2.87, 0.0), Vector3.ZERO, Vector3.ONE * 0.72)
	_place_gltf(PROPS_HD_BASE + "portable_generator/portable_generator.gltf", root, "CabinGen", Vector3(-3.3, 0.0, 0.8), Vector3(0.0, 0.9, 0.0), Vector3.ONE * 1.15)
	_tag_interactable(root, Vector3(-3.3, 0.35, 0.8), Vector3(1.0, 0.75, 0.8), "generator", "Repair & Fuel Sanctuary Generator", {"site_id": site_id})
	var sh_sanc := OmniLight3D.new()
	sh_sanc.position = Vector3(0.0, deck_h + 2.7, 2.75)
	sh_sanc.light_color = Color(1.0, 0.82, 0.56)
	sh_sanc.omni_range = 14.0
	sh_sanc.visible = false
	sh_sanc.set_meta("sanctuary_light", true)
	sh_sanc.set_meta("powered_energy", 3.2)
	root.add_child(sh_sanc)
	_place_gltf(PROPS_HD_BASE + "wooden_bookshelf_worn/wooden_bookshelf_worn.gltf", deck, "CabinBookshelf", Vector3(1.58, 0.10, -1.76), Vector3.ZERO, Vector3.ONE * 0.85)
	_place_gltf(PROPS_HD_BASE + "binoculars/binoculars.gltf", deck, "CabinBinoculars", Vector3(0.75, cab_top, -0.15), Vector3(0.0, 0.75, 0.0), Vector3.ONE * 1.15)
	_place_gltf(PROPS_HD_BASE + "vintage_flashlight/vintage_flashlight.gltf", deck, "CabinSpareTorch", Vector3(1.38, cab_top, -0.10), Vector3(0.0, -0.4, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "wooden_lantern_01/wooden_lantern_01.gltf", deck, "CabinPorchLantern", Vector3(1.85, 0.92, 2.95), Vector3.ZERO, Vector3.ONE)
	var porch_lt := OmniLight3D.new()
	porch_lt.position = Vector3(1.85, 1.15, 2.95)
	porch_lt.light_color = Color(1.0, 0.62, 0.24)
	porch_lt.light_energy = 1.15
	porch_lt.omni_range = 5.0
	porch_lt.shadow_enabled = false
	deck.add_child(porch_lt)
	_place_gltf(PROPS_HD_BASE + "painted_wooden_bench/painted_wooden_bench.gltf", deck, "CabinPorchBench", Vector3(-1.35, 0.10, 2.18), Vector3.ZERO, Vector3.ONE * 0.78)
	_place_gltf(PROPS_HD_BASE + "long_life_food/long_life_food.gltf", deck, "CabinDryRation", Vector3(1.12, cab_top, -0.58), Vector3(0.0, 0.25, 0.0), Vector3.ONE * 1.15)
	_place_gltf(PROPS_HD_BASE + "modified_thermos/modified_thermos.gltf", deck, "CabinThermos", Vector3(0.55, cab_top, -0.60), Vector3(0.0, -0.4, 0.0), Vector3.ONE * 1.15)
	_place_gltf(PROPS_HD_BASE + "fire_alarm/fire_alarm.gltf", deck, "CabinFireAlarm", Vector3(0.26, 1.55, 2.09), Vector3.ZERO, Vector3.ONE * 1.4)
	_place_gltf(PROPS_HD_BASE + "sledgehammer_01/sledgehammer_01.gltf", root, "CabinSledge", Vector3(2.55, 0.50, 0.95), Vector3(0.12, 0.4, 0.15), Vector3.ONE)
	_place_hd_log_pile(root, "FirewoodStack", Vector3(3.1, 0.05, 0.2), 0.35, assets)
	_attach_swaying_lantern(deck, Vector3(-1.55, 2.20, 2.25), assets, swaying, flickers, Color(1.0, 0.64, 0.28), 3.4)
	_dress_clearing_perimeter(root, 5.0, 10.8, 30, site_id * 23 + 1, true)


static func _build_industrial_hub(root: Node3D, site: Dictionary, assets: CascadeAssetBank, flickers: Array) -> void:
	# Large concrete yard apron (slab top = +0.15, skirt -1.8m so sloping hillside never leaves gaps)
	_add_box_col(root, Vector3(0.0, -0.75, 0.0), Vector3(17.2, 1.80, 15.6), assets.mat_concrete)

	# Warehouse steel/wood bays framed with heavy steel H-columns, trusses & roller shutters
	_add_box_col(root, Vector3(-5.8, 2.6, 0.0), Vector3(0.24, 5.2, 11.5), assets.mat_corrugated)
	_add_box_col(root, Vector3(5.8, 2.6, 0.0), Vector3(0.24, 5.2, 11.5), assets.mat_corrugated)
	_add_box_col(root, Vector3(0.0, 2.6, -5.75), Vector3(11.6, 5.2, 0.24), assets.mat_corrugated)
	for px_c in [-5.8, 5.8]:
		for pz_c in [-5.6, 0.0, 5.6]:
			var col_beam := _make_box(Vector3(0.32, 5.4, 0.32), assets.mat_rusted_iron)
			col_beam.position = Vector3(px_c, 2.7, pz_c)
			root.add_child(col_beam)
	for rz_t in [-3.8, 0.0, 3.8]:
		var truss := _make_box(Vector3(12.2, 0.24, 0.24), assets.mat_rusted_iron)
		truss.position = Vector3(0.0, 5.1, rz_t)
		root.add_child(truss)
	_add_box_col(root, Vector3(0.0, 5.3, 0.0), Vector3(12.6, 0.20, 12.6), assets.mat_corrugated)
	_place_gltf(PROPS_HD_BASE + "rollershutter_door/rollershutter_door.gltf", root, "HubBayShutter", Vector3(-1.45, 0.15, -5.58), Vector3.ZERO, Vector3.ONE * 1.45)
	_place_gltf(PROPS_HD_BASE + "rollershutter_window_01/rollershutter_window_01.gltf", root, "HubBayWindow", Vector3(-5.60, 1.8, 1.25), Vector3(0.0, PI * 0.5, 0.0), Vector3(0.85, 1.0, 1.0))
	_place_gltf(PROPS_HD_BASE + "security_light/security_light.gltf", root, "HubSecLight", Vector3(0.0, 4.9, 5.7), Vector3.ZERO, Vector3.ONE * 1.3)
	_place_gltf(PROPS_HD_BASE + "wooden_ladder/wooden_ladder.gltf", root, "HubLadder", Vector3(5.45, 0.15, 2.6), Vector3(0.0, -PI * 0.5, 0.14), Vector3(0.95, 2.65, 0.95))
	_place_gltf(PROPS_HD_BASE + "wooden_crate_01/wooden_crate_01.gltf", root, "HubWoodCrate", Vector3(3.4, 0.15, 1.2), Vector3(0.0, 0.35, 0.0), Vector3.ONE * 1.15)
	_place_gltf(PROPS_HD_BASE + "plastic_crate_02/plastic_crate_02.gltf", root, "HubPlasticCrate", Vector3(3.6, 0.15, 1.9), Vector3(0.0, -0.5, 0.0), Vector3.ONE * 1.2)

	for lx in [-3.4, 3.4]:
		_place_hd_log_pile(root, "HubLogPile_%d" % int(lx), Vector3(lx, 0.15, -3.0), 0.15, assets)
	_place_gltf(PROPS_BASE + "Barrel_01/Barrel_01.gltf", root, "HubFuel_A", Vector3(-4.4, 0.15, 3.6), Vector3.ZERO, Vector3.ONE * 1.2)
	_place_gltf(PROPS_BASE + "barrel_03/barrel_03.gltf", root, "HubFuel_B", Vector3(-3.6, 0.15, 4.1), Vector3(0.0, 1.2, 0.0), Vector3.ONE * 1.15)
	_place_gltf(PROPS_BASE + "WoodenTable_01/WoodenTable_01.gltf", root, "WorkBench", Vector3(4.1, 0.15, 3.2), Vector3(0.0, -0.4, 0.0), Vector3.ONE * 1.35)
	_place_gltf(PROPS_HD_BASE + "bench_vice_01/bench_vice_01.gltf", root, "HubBenchVice", Vector3(3.75, 0.99, 3.15), Vector3(0.0, -0.4, 0.0), Vector3.ONE * 1.1)
	_place_gltf(PROPS_HD_BASE + "metal_tool_chest/metal_tool_chest.gltf", root, "HubToolChest", Vector3(4.35, 1.08, 3.35), Vector3(0.0, -0.35, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "metal_toolbox/metal_toolbox.gltf", root, "HubToolbox", Vector3(4.2, 0.89, 2.85), Vector3(0.0, 0.2, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "portable_generator/portable_generator.gltf", root, "HubGen", Vector3(-4.2, 0.15, 1.4), Vector3(0.0, 1.1, 0.0), Vector3.ONE * 1.35)
	_place_gltf(PROPS_HD_BASE + "old_military_compressor/old_military_compressor.gltf", root, "HubCompressor", Vector3(-2.4, 0.15, -4.4), Vector3(0.0, 0.4, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "portable_welding_cart/portable_welding_cart.gltf", root, "HubWeldingCart", Vector3(-4.2, 0.15, -1.2), Vector3(0.0, 0.7, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "old_drill_press/old_drill_press.gltf", root, "HubDrillPress", Vector3(4.9, 0.15, 1.8), Vector3(0.0, -PI * 0.5, 0.0), Vector3.ONE * 1.15)
	_place_gltf(PROPS_HD_BASE + "propane_tank/propane_tank.gltf", root, "HubPropane", Vector3(-4.8, 0.15, -4.5), Vector3.ZERO, Vector3.ONE * 1.15)
	_place_gltf(PROPS_HD_BASE + "hand_truck/hand_truck.gltf", root, "HubHandTruck", Vector3(2.4, 0.15, 3.8), Vector3(0.0, 0.5, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "old_tyre/old_tyre.gltf", root, "HubSpareTyre", Vector3(5.3, 0.30, 4.4), Vector3(0.2, 0.8, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "overhead_crane/overhead_crane.gltf", root, "HubGantryCrane", Vector3(0.0, 4.45, -0.6), Vector3.ZERO, Vector3.ONE * 0.78)
	_place_gltf(PROPS_HD_BASE + "modular_industrial_pipes_01/modular_industrial_pipes_01.gltf", root, "HubWallPipes", Vector3(-5.55, 2.2, -3.2), Vector3(0.0, PI * 0.5, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "modular_airduct_circular_01/modular_airduct_circular_01.gltf", root, "HubAirDuct", Vector3(5.35, 3.6, -4.2), Vector3.ZERO, Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "steel_frame_shelves_01/steel_frame_shelves_01.gltf", root, "HubHeavyRack", Vector3(1.8, 0.15, -4.6), Vector3.ZERO, Vector3.ONE * 0.18)
	_place_gltf(PROPS_HD_BASE + "tool_cart/tool_cart.gltf", root, "HubToolCart", Vector3(2.8, 0.15, 2.2), Vector3(0.0, -0.6, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "worn_metal_rack/worn_metal_rack.gltf", root, "HubShelf", Vector3(5.2, 0.15, -1.8), Vector3(0.0, -PI * 0.5, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "wooden_military_crate/wooden_military_crate.gltf", root, "HubCrate", Vector3(4.4, 0.15, 0.4), Vector3(0.0, 1.5, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "utility_box_01/utility_box_01.gltf", root, "HubSwitchgear", Vector3(-5.55, 0.15, -0.8), Vector3(0.0, PI * 0.5, 0.0), Vector3.ONE * 1.1)
	_place_gltf("res://assets/models/vehicles/station_wagon.glb", root, "HubParkedWagon", Vector3(-0.2, 0.15, 4.6), Vector3(0.0, 0.48, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "covered_car/covered_car.gltf", root, "HubCoveredCar", Vector3(7.4, 0.0, 1.6), Vector3(0.0, -0.45, 0.0), Vector3.ONE)
	_place_gltf(PROPS_BASE + "Barrel_01/Barrel_01.gltf", root, "HubBarrels", Vector3(-6.2, 0.15, -3.5), Vector3(0.0, 0.35, 0.0), Vector3.ONE * 1.15)
	_place_gltf(PROPS_HD_BASE + "industrial_pipe_lamp/industrial_pipe_lamp.gltf", root, "HubPipeLamp", Vector3(-5.55, 2.6, 0.2), Vector3(0.0, PI * 0.5, 0.0), Vector3.ONE * 1.35)
	_place_gltf(PROPS_HD_BASE + "lighting_tower.glb", root, "HubLightTower", Vector3(7.2, 0.0, 5.4), Vector3(0.0, -0.65, 0.0), Vector3.ONE)
	var hub_tl := OmniLight3D.new()
	hub_tl.position = Vector3(7.2, 9.2, 5.4)
	hub_tl.light_color = Color(0.95, 0.96, 1.0)
	hub_tl.light_energy = 5.6
	hub_tl.light_volumetric_fog_energy = 3.2
	hub_tl.omni_range = 32.0
	hub_tl.shadow_enabled = false
	root.add_child(hub_tl)

	if str(site["name"]).contains("Rail"):
		# Photorealistic heavy logging flatcar & corrugated freight boxcar on timber-sleeper rail spur
		_place_hd_rail_track(root, "YardRailSpur", Vector3(-10.2, 0.0, -3.5), 25.0, 0.0, assets)
		_place_hd_logging_flatcar(root, "YardLoggingFlatcar", Vector3(-10.2, 0.24, -6.8), Vector3.ZERO, assets)
		_place_hd_freight_boxcar(root, "YardBoxcar", Vector3(-10.2, 0.24, 1.4), Vector3(0.0, 0.04, 0.0), assets)

	var cage := OmniLight3D.new()
	cage.position = Vector3(0.0, 4.7, 0.0)
	cage.light_color = Color(0.88, 0.94, 0.98)
	cage.light_energy = 3.2
	cage.omni_range = 18.0
	cage.shadow_enabled = false
	root.add_child(cage)
	flickers.append({"light": cage, "base": 3.2, "speed": 9.2, "phase": 2.4})
	var h_sid: int = int(site["id"])
	_place_gltf(PROPS_HD_BASE + "metal_jerrycan_green/metal_jerrycan_green.gltf", root, "HubDiesel", Vector3(3.4, 0.0, 2.8), Vector3(0.0, 0.4, 0.0), Vector3.ONE)
	_tag_interactable(root, Vector3(3.4, 0.25, 2.8), Vector3(0.55, 0.55, 0.55), "pickup", "Take 5L Diesel Jerrycan", {"pickup_id": "hub_diesel_%d" % h_sid, "loot_kind": "diesel"})
	_place_gltf(PROPS_HD_BASE + "metal_toolbox/metal_toolbox.gltf", root, "HubPlugBox", Vector3(-3.2, 0.0, 2.4), Vector3(0.0, -0.5, 0.0), Vector3.ONE * 1.1)
	_tag_interactable(root, Vector3(-3.2, 0.18, 2.4), Vector3(0.6, 0.4, 0.45), "pickup", "Search Hub Toolbox (Spark Plug)", {"pickup_id": "hub_plug_%d" % h_sid, "loot_kind": "spark_plug"})
	_place_gltf(PROPS_HD_BASE + "wooden_military_crate/wooden_military_crate.gltf", root, "HubSupplyCrate", Vector3(2.8, 0.0, -3.1), Vector3(0.0, 0.3, 0.0), Vector3.ONE * 0.9)
	_tag_interactable(root, Vector3(2.8, 0.25, -3.1), Vector3(1.1, 0.55, 0.6), "pickup", "Salvage 6V Batteries", {"pickup_id": "hub_batt_%d" % h_sid, "loot_kind": "battery"})
	_place_gltf(PROPS_HD_BASE + "russian_food_cans_01/russian_food_cans_01.gltf", root, "HubRations", Vector3(-2.6, 0.0, -2.5), Vector3(0.0, 0.2, 0.0), Vector3.ONE * 1.15)
	_tag_interactable(root, Vector3(-2.6, 0.16, -2.5), Vector3(0.55, 0.35, 0.55), "pickup", "Loot Hub Rations", {"pickup_id": "hub_rat_%d" % h_sid, "loot_kind": "ration"})
	var hg1: String = _pick_gear(CAMP_GEAR_POOL, h_sid * 5 + 3)
	var hg2: String = _pick_gear(CAMP_GEAR_POOL, h_sid * 13 + 6)
	_spawn_clothing_cache(root, Vector3(4.2, 0.0, -1.6), "hub_gear_a_%d" % h_sid, hg1, assets, 0.7)
	_spawn_clothing_cache(root, Vector3(-4.1, 0.0, 1.1), "hub_gear_b_%d" % h_sid, hg2, assets, -0.5)
	_spawn_clothing_cache(root, Vector3(1.2, 0.0, 3.8), "hub_rep_%d" % h_sid, "repair_kit", assets, 0.1)


static func _build_quarantine_gate(root: Node3D, site_id: int, assets: CascadeAssetBank, flickers: Array, is_mountain_exit: bool = false) -> void:
	# Highway-aligned Quarantine Checkpoint: open 2-lane tarmac runs CLEANLY under checkpoint_barrier.glb gantry!
	# Centered checkpoint_barrier.glb gantry straddling the highway lanes
	var gate_holder := Node3D.new()
	gate_holder.name = "CheckpointGantry"
	gate_holder.position = Vector3(-1.83, 0.02, -0.51)
	root.add_child(gate_holder)
	_place_gltf(PROPS_HD_BASE + "checkpoint_barrier.glb", gate_holder, "CheckpointBarrierModel", Vector3.ZERO, Vector3.ZERO, Vector3.ONE)
	_attach_box_col(root, Vector3(-4.4, 1.6, 0.0), Vector3(1.1, 3.2, 1.1), Vector3.ZERO)
	_attach_box_col(root, Vector3(4.4, 1.6, 0.0), Vector3(1.1, 3.2, 1.1), Vector3.ZERO)

	# Guard Booth + foundation pad angled cleanly on right highway shoulder with warm amber spill
	var booth := Node3D.new()
	booth.name = "GateGuardBooth"
	booth.position = Vector3(6.8, 0.0, -0.5)
	booth.rotation = Vector3(0.0, -0.32, 0.0)
	root.add_child(booth)
	_add_box_col(booth, Vector3(0.0, -0.82, 0.0), Vector3(3.4, 1.75, 3.4), assets.mat_concrete)
	_build_simple_shack_shell(booth, 2.8, 2.5, 2.65, assets, true)
	var booth_int := OmniLight3D.new()
	booth_int.position = Vector3(0.0, 1.9, 0.1)
	booth_int.light_color = Color(1.0, 0.68, 0.32)
	booth_int.light_energy = 1.65
	booth_int.omni_range = 6.0
	booth_int.shadow_enabled = false
	booth.add_child(booth_int)
	_place_gltf(PROPS_HD_BASE + "power_box_01/power_box_01.gltf", booth, "GatePowerBox", Vector3(-1.53, 1.35, 0.0), Vector3(0.0, -PI * 0.5, 0.0), Vector3.ONE * 1.15)

	_place_gltf(PROPS_HD_BASE + "concrete_road_barrier_02/concrete_road_barrier_02.gltf", root, "GateJersey_L", Vector3(-3.0, 0.0, 3.1), Vector3(0.0, 0.18, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "concrete_road_barrier_02/concrete_road_barrier_02.gltf", root, "GateJersey_R", Vector3(2.8, 0.0, 3.3), Vector3(0.0, -0.22, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "concrete_road_barrier_02/concrete_road_barrier_02.gltf", root, "GateJersey_OuterL", Vector3(-5.8, 0.0, 2.2), Vector3(0.0, 0.08, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "utility_box_01/utility_box_01.gltf", root, "GateUtility", Vector3(-5.2, 0.0, 0.4), Vector3.ZERO, Vector3.ONE)
	_place_gltf("res://assets/models/vehicles/station_wagon.glb", root, "GateAbandonedWagon", Vector3(-2.1, 0.0, 6.2), Vector3(0.0, -PI * 0.5 + 0.18, 0.0), Vector3.ONE)
	var wag_spot := SpotLight3D.new()
	wag_spot.position = Vector3(-2.1, 0.72, 4.1)
	wag_spot.rotation_degrees = Vector3(-4.0, 12.0, 0.0) # Shines along abandoned highway through gate mist
	wag_spot.light_color = Color(1.0, 0.88, 0.68)
	wag_spot.light_energy = 4.2
	wag_spot.light_volumetric_fog_energy = 3.8
	wag_spot.spot_range = 24.0
	wag_spot.spot_angle = 32.0
	wag_spot.shadow_enabled = false
	root.add_child(wag_spot)

	_place_gltf(FOREST_BASE + "boulder_01/boulder_01.gltf", root, "GateRockL1", Vector3(-9.5, -0.38, -3.5), Vector3(0.05, 0.65, 0.0), Vector3.ONE * 2.5)
	_place_gltf(FOREST_BASE + "boulder_01/boulder_01.gltf", root, "GateRockL2", Vector3(-10.8, -0.45, -1.6), Vector3(-0.06, 2.1, 0.04), Vector3.ONE * 1.9)
	if is_mountain_exit:
		# Subtle visual marker distinguishing the one outer mountain-pass exit gate from internal forest gates
		_place_gltf(KENNEY_BASE + "sign.glb", root, "OuterPassTrailSign", Vector3(3.4, 0.0, -4.6), Vector3(0.0, PI, 0.0), Vector3.ONE * 1.45)
		var pass_lt := OmniLight3D.new()
		pass_lt.position = Vector3(3.4, 1.85, -4.6)
		pass_lt.light_color = Color(0.56, 0.92, 0.72)
		pass_lt.light_energy = 1.9
		pass_lt.omni_range = 14.0
		pass_lt.shadow_enabled = false
		root.add_child(pass_lt)
		_tag_interactable(root, Vector3(3.4, 1.15, -4.6), Vector3(1.1, 2.1, 1.1), "mountain_exit_gate", "Follow Outer Mountain Pass Out of Basin", {"site_id": site_id})
	_place_gltf(FOREST_BASE + "boulder_01/boulder_01.gltf", root, "GateRockR1", Vector3(10.6, -0.38, -3.2), Vector3(0.04, -1.85, -0.05), Vector3.ONE * 2.4)
	_place_gltf(FOREST_BASE + "boulder_01/boulder_01.gltf", root, "GateRockR2", Vector3(11.4, -0.45, -1.2), Vector3(0.08, 0.9, 0.06), Vector3.ONE * 1.85)
	_place_gltf(PROPS_HD_BASE + "security_light/security_light.gltf", booth, "BoothSecLight", Vector3(-1.45, 2.45, 0.4), Vector3(0.0, -PI * 0.5, 0.0), Vector3.ONE * 1.2)
	_place_gltf(PROPS_HD_BASE + "plastic_crate_02/plastic_crate_02.gltf", root, "GateCrates", Vector3(4.5, 0.0, 4.2), Vector3(0.0, 0.4, 0.0), Vector3.ONE * 1.2)
	_place_gltf(PROPS_HD_BASE + "lighting_tower.glb", root, "GateLightTower", Vector3(-6.4, 0.0, -3.2), Vector3(0.0, 0.75, 0.0), Vector3.ONE)
	var gate_tl := OmniLight3D.new()
	gate_tl.position = Vector3(-6.4, 9.2, -3.2)
	gate_tl.light_color = Color(0.95, 0.96, 1.0)
	gate_tl.light_energy = 5.8
	gate_tl.light_volumetric_fog_energy = 3.4
	gate_tl.omni_range = 34.0
	gate_tl.shadow_enabled = false
	root.add_child(gate_tl)
	_place_chainlink_run(root, Vector3(-11.2, 0.0, 0.4), 3, 0.0)
	_place_chainlink_run(root, Vector3(8.2, 0.0, 0.4), 3, 0.0)
	_place_hd_trail_sign(root, "QuarantineStopSign", Vector3(4.5, 0.0, 2.4), -0.35, assets)
	_place_gltf(PROPS_HD_BASE + "old_tyre/old_tyre.gltf", root, "GateOldTyre", Vector3(-4.4, 0.16, 4.2), Vector3(1.42, 0.5, 0.0), Vector3.ONE)
	_place_gltf(PROPS_BASE + "Barrel_01/Barrel_01.gltf", root, "GateDrum", Vector3(4.6, 0.0, 1.2), Vector3.ZERO, Vector3.ONE * 1.15)

	var amber := OmniLight3D.new()
	amber.position = Vector3(0.0, 3.6, 0.4)
	amber.light_color = Color(1.0, 0.52, 0.14)
	amber.light_energy = 3.2
	amber.omni_range = 16.0
	amber.shadow_enabled = false
	root.add_child(amber)
	flickers.append({"light": amber, "base": 3.2, "speed": 2.4, "phase": 0.9})
	_place_gltf(PROPS_HD_BASE + "wooden_military_crate/wooden_military_crate.gltf", root, "GateFlareCrate", Vector3(4.8, 0.0, -0.6), Vector3(0.0, 0.35, 0.0), Vector3.ONE * 0.85)
	_tag_interactable(root, Vector3(4.8, 0.25, -0.6), Vector3(1.0, 0.55, 0.6), "pickup", "Take Checkpoint Road Flares", {"pickup_id": "qg_flare_%d" % site_id, "loot_kind": "flare"})
	_place_gltf(PROPS_HD_BASE + "medical_box/medical_box.gltf", root, "GateMedkit", Vector3(-5.2, 0.0, 1.4), Vector3(0.0, -0.4, 0.0), Vector3.ONE * 1.05)
	_tag_interactable(root, Vector3(-5.2, 0.18, 1.4), Vector3(0.55, 0.35, 0.45), "pickup", "Take Checkpoint Medkit", {"pickup_id": "qg_med_%d" % site_id, "loot_kind": "medkit"})
	_place_gltf(PROPS_HD_BASE + "metal_toolbox/metal_toolbox.gltf", root, "GateBattBox", Vector3(-4.6, 0.0, -1.6), Vector3(0.0, 0.2, 0.0), Vector3.ONE)
	_tag_interactable(root, Vector3(-4.6, 0.18, -1.6), Vector3(0.55, 0.35, 0.45), "pickup", "Salvage 6V Battery", {"pickup_id": "qg_batt_%d" % site_id, "loot_kind": "battery"})
	var qgg1: String = _pick_gear(ALPINE_GEAR_POOL, site_id * 7 + 2)
	var qgg2: String = _pick_gear(CAMP_GEAR_POOL, site_id * 9 + 4)
	_spawn_clothing_cache(root, Vector3(5.6, 0.0, 1.8), "qg_gear_a_%d" % site_id, qgg1, assets, 0.4)
	_spawn_clothing_cache(root, Vector3(-5.8, 0.0, -2.5), "qg_gear_b_%d" % site_id, qgg2, assets, -0.9)
	_spawn_clothing_cache(root, Vector3(4.2, 0.0, 2.6), "qg_med_pack_%d" % site_id, _pick_gear(MEDICAL_LOOT_POOL, site_id * 5 + 1), assets, 0.4)


static func _build_tunnel_portal(root: Node3D, site_id: int, assets: CascadeAssetBank, flickers: Array) -> void:
	# Hillside-aligned subterranean culvert bunker anchored deep (-2.0m skirt) + rail tracks + maintenance tools
	_add_box_col(root, Vector3(0.0, -0.95, 1.2), Vector3(8.4, 2.0, 7.6), assets.mat_concrete)
	_add_box_col(root, Vector3(-2.6, 2.2, -1.6), Vector3(1.6, 4.6, 3.8), assets.mat_concrete)
	_add_box_col(root, Vector3(2.6, 2.2, -1.6), Vector3(1.6, 4.6, 3.8), assets.mat_concrete)
	_add_box_col(root, Vector3(0.0, 4.0, -1.6), Vector3(7.0, 1.1, 3.8), assets.mat_concrete)
	var recess := _make_box(Vector3(3.6, 3.4, 0.4), ForestMaterials.build_dark_metal_material(Color(0.03, 0.03, 0.04), 0.9, 0.2))
	recess.position = Vector3(0.0, 1.7, 0.02)
	root.add_child(recess)
	_add_box_col(root, Vector3(0.0, 1.7, 0.18), Vector3(3.2, 3.0, 0.20), assets.mat_rusted_iron)
	_place_gltf(PROPS_HD_BASE + "rollershutter_door/rollershutter_door.gltf", root, "TunnelBlastShutter", Vector3(-1.1, 0.05, 0.24), Vector3.ZERO, Vector3(1.1, 1.25, 1.0))
	_place_gltf(FOREST_BASE + "boulder_01/boulder_01.gltf", root, "TunnelCliffL1", Vector3(-4.8, -0.38, -1.8), Vector3(0.05, 0.45, 0.0), Vector3.ONE * 2.8)
	_place_gltf(FOREST_BASE + "boulder_01/boulder_01.gltf", root, "TunnelCliffL2", Vector3(-5.6, 1.4, -2.1), Vector3(0.15, 1.75, -0.1), Vector3.ONE * 2.3)
	_place_gltf(FOREST_BASE + "boulder_01/boulder_01.gltf", root, "TunnelCliffR1", Vector3(4.8, -0.38, -1.6), Vector3(-0.04, -2.15, 0.05), Vector3.ONE * 2.8)
	_place_gltf(FOREST_BASE + "boulder_01/boulder_01.gltf", root, "TunnelCliffR2", Vector3(5.6, 1.4, -2.0), Vector3(0.12, 0.65, 0.08), Vector3.ONE * 2.3)
	_place_gltf(FOREST_BASE + "boulder_01/boulder_01.gltf", root, "TunnelCliffTop", Vector3(0.0, 3.8, -2.2), Vector3(-0.25, 1.2, 0.0), Vector3(3.6, 2.0, 2.6))
	_place_gltf(PROPS_HD_BASE + "security_light/security_light.gltf", root, "TunnelSecLight", Vector3(0.0, 3.55, 0.28), Vector3.ZERO, Vector3.ONE * 1.25)
	_place_hd_rail_track(root, "TunnelRailTrack", Vector3(0.0, 0.05, 2.2), 5.2, 0.0, assets)
	_place_gltf(PROPS_HD_BASE + "bolt_cutters_01/bolt_cutters_01.gltf", root, "TunnelBoltCutters", Vector3(-2.6, 0.45, 1.6), Vector3(0.2, 0.8, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "fire_alarm/fire_alarm.gltf", root, "TunnelAlarm", Vector3(-1.95, 1.65, 0.26), Vector3.ZERO, Vector3.ONE * 1.4)
	_place_gltf(PROPS_HD_BASE + "propane_tank/propane_tank.gltf", root, "TunnelPropane", Vector3(2.4, 0.05, 1.8), Vector3(0.0, 0.4, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "concrete_road_barrier_02/concrete_road_barrier_02.gltf", root, "TunnelBarrier", Vector3(1.5, 0.05, 3.1), Vector3(0.0, -0.25, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "utility_box_01/utility_box_01.gltf", root, "TunnelUtility", Vector3(-3.0, 0.05, 0.8), Vector3.ZERO, Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "water_manhole_cover/water_manhole_cover.gltf", root, "TunnelDrainHatch", Vector3(-0.8, 0.06, 2.6), Vector3.ZERO, Vector3.ONE * 1.4)
	_place_gltf(PROPS_HD_BASE + "worn_metal_rack/worn_metal_rack.gltf", root, "TunnelGearRack", Vector3(2.9, 0.05, 0.6), Vector3(0.0, -PI * 0.5, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "street_lamp_02/street_lamp_02.gltf", root, "TunnelStreetLamp", Vector3(-3.5, 0.05, 3.4), Vector3(0.0, 0.4, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "portable_searchlight/portable_searchlight.gltf", root, "TunnelSearchlight", Vector3(3.1, 0.05, 3.2), Vector3(0.0, 2.55, 0.0), Vector3.ONE * 1.15)

	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.0, 3.2, 0.65)
	lamp.light_color = Color(0.95, 0.48, 0.22)
	lamp.light_energy = 2.1
	lamp.omni_range = 11.5
	lamp.shadow_enabled = false
	root.add_child(lamp)
	flickers.append({"light": lamp, "base": 2.1, "speed": 5.8, "phase": 1.7})
	_tag_interactable(root, Vector3(2.9, 0.65, 0.6), Vector3(0.95, 1.1, 0.75), "pickup", "Take Tunnel Emergency Flares", {"pickup_id": "tun_flare_%d" % site_id, "loot_kind": "flare"})
	_tag_interactable(root, Vector3(-3.0, 0.55, 0.8), Vector3(0.75, 0.9, 0.75), "pickup", "Salvage Tunnel 6V Battery", {"pickup_id": "tun_batt_%d" % site_id, "loot_kind": "battery"})


static func _build_campsite(root: Node3D, site_id: int, assets: CascadeAssetBank, beacons: Array, flickers: Array) -> void:
	_place_hd_expedition_tent(root, "CampTent", Vector3(2.0, 0.0, -1.2), -0.75, assets)
	_place_gltf(FOREST_BASE + "stone_fire_pit/stone_fire_pit.gltf" if false else PROPS_HD_BASE + "stone_fire_pit/stone_fire_pit.gltf", root, "CampStoneFirePit", Vector3(-0.5, 0.08, 0.8), Vector3.ZERO, Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "wooden_picnic_table/wooden_picnic_table.gltf", root, "CampPicnicTable", Vector3(-0.6, 0.0, -2.8), Vector3(0.0, 0.35, 0.0), Vector3.ONE * 0.92)
	_place_gltf(PROPS_HD_BASE + "wooden_lantern_01/wooden_lantern_01.gltf", root, "CampTableLantern", Vector3(-0.5, 0.72, -2.7), Vector3.ZERO, Vector3.ONE)
	var camp_lt := OmniLight3D.new()
	camp_lt.position = Vector3(-0.5, 0.95, -2.7)
	camp_lt.light_color = Color(1.0, 0.62, 0.24)
	camp_lt.light_energy = 1.15
	camp_lt.omni_range = 5.0
	camp_lt.shadow_enabled = false
	root.add_child(camp_lt)
	_place_gltf(PROPS_HD_BASE + "wooden_crate_02/wooden_crate_02.gltf", root, "CampGearCrate", Vector3(-1.8, 0.0, 2.2), Vector3(0.0, 0.55, 0.0), Vector3.ONE * 0.95)
	_tag_interactable(root, Vector3(-1.8, 0.24, 2.2), Vector3(1.1, 0.55, 0.6), "pickup", "Scavenge Lensatic Compass & Rations", {"pickup_id": "camp_compass_%d" % site_id, "loot_kind": "compass"})
	_place_gltf(PROPS_HD_BASE + "medical_box/medical_box.gltf", root, "CampMedBox", Vector3(0.8, 0.02, -0.6), Vector3(0.0, -0.3, 0.0), Vector3.ONE)
	_tag_interactable(root, Vector3(0.8, 0.14, -0.6), Vector3(0.55, 0.35, 0.45), "pickup", "Loot Field Rations", {"pickup_id": "camp_med_%d" % site_id, "loot_kind": "ration"})
	var cg1: String = _pick_gear(CAMP_GEAR_POOL, site_id * 7 + 1)
	var cg2: String = _pick_gear(CAMP_GEAR_POOL, site_id * 11 + 5)
	var cg3: String = _pick_gear(ALPINE_GEAR_POOL, site_id * 13 + 3)
	_spawn_clothing_cache(root, Vector3(2.1, 0.0, 1.4), "camp_gear_a_%d" % site_id, cg1, assets, 0.5)
	_spawn_clothing_cache(root, Vector3(-2.2, 0.0, -1.5), "camp_gear_b_%d" % site_id, cg2, assets, -0.8)
	_spawn_clothing_cache(root, Vector3(0.4, 0.0, 2.7), "camp_gear_c_%d" % site_id, cg3, assets, 1.4)
	_spawn_clothing_cache(root, Vector3(-0.9, 0.0, -2.1), "camp_rep_%d" % site_id, "repair_kit", assets, 0.2)
	_spawn_clothing_cache(root, Vector3(-1.8, 0.0, 0.5), "camp_food_%d" % site_id, _pick_gear(CAMPCRAFT_LOOT_POOL, site_id * 5 + 2), assets, -0.3)
	_place_gltf(PROPS_HD_BASE + "vintage_oil_lamp/vintage_oil_lamp.gltf", root, "CampLamp", Vector3(1.1, 0.02, 0.4), Vector3.ZERO, Vector3.ONE * 0.72)
	_place_gltf(PROPS_BASE + "barrel_03/barrel_03.gltf", root, "CampDrum", Vector3(-2.6, 0.0, -1.2), Vector3.ZERO, Vector3.ONE * 1.1)

	if site_id % 2 == 1:
		var pole := _make_cyl(0.04, 3.8, assets.mat_rusted_iron); pole.position = Vector3(1.1, 1.9, 1.8); root.add_child(pole)
		var mat_led := ForestMaterials.build_emissive_material(Color(1.0, 0.14, 0.10), 7.5)
		var tip := _make_box(Vector3(0.14, 0.14, 0.14), mat_led); tip.position = Vector3(1.1, 3.85, 1.8); root.add_child(tip)
		var lt := OmniLight3D.new(); lt.position = Vector3(1.1, 3.9, 1.8); lt.light_color = Color(1.0, 0.14, 0.10); lt.light_energy = 2.4; lt.omni_range = 14.0; lt.shadow_enabled = false; root.add_child(lt)
		beacons.append({"light": lt, "mat": mat_led, "base": 2.4})
	else:
		var ember := OmniLight3D.new(); ember.position = Vector3(-0.5, 0.4, 0.8); ember.light_color = Color(1.0, 0.45, 0.14); ember.light_energy = 1.6; ember.omni_range = 8.5; ember.shadow_enabled = false; root.add_child(ember)
		flickers.append({"light": ember, "base": 1.6, "speed": 3.5, "phase": float(site_id)})
	_dress_clearing_perimeter(root, 3.8, 7.0, 20, site_id * 31 + 9, false)


static func _build_finale_cache(root: Node3D, assets: CascadeAssetBank, beacons: Array, flickers: Array) -> void:
	# Emergency Forestry HF Survey Cache (>= 10.5km distant finale bunker, deep -1.8m skirt + real equipment)
	_add_box_col(root, Vector3(0.0, -0.725, 0.0), Vector3(8.2, 1.80, 8.2), assets.mat_concrete)
	# Perimeter concrete curb bevel catching grazing light cleanly around bunker pad
	for sx in [-4.1, 4.1]:
		var curb_x := _make_box(Vector3(0.18, 0.24, 8.4), assets.mat_concrete); curb_x.position = Vector3(sx, 0.14, 0.0); root.add_child(curb_x)
	for sz in [-4.1, 4.1]:
		var curb_z := _make_box(Vector3(8.4, 0.24, 0.18), assets.mat_concrete); curb_z.position = Vector3(0.0, 0.14, sz); root.add_child(curb_z)
	var mat_tarp := ForestMaterials.build_canvas_material(Color(0.18, 0.24, 0.16), Vector2(2.4, 2.4))
	for cx in [-2.6, 2.6]:
		for cz in [-2.6, 2.6]:
			var post := _make_cyl(0.09, 3.0, assets.mat_rusted_iron); post.position = Vector3(cx, 1.5, cz); root.add_child(post)
	var roof := _make_box(Vector3(5.8, 0.14, 5.8), mat_tarp); roof.position = Vector3(0.0, 3.05, 0.0); root.add_child(roof)

	_place_gltf(PROPS_BASE + "WoodenTable_01/WoodenTable_01.gltf", root, "HFConsoleDesk", Vector3(0.0, 0.175, -0.8), Vector3.ZERO, Vector3.ONE * 1.4)
	var hf_top: float = 0.944
	_place_gltf(PROPS_HD_BASE + "vintage_radio_transceiver/vintage_radio_transceiver.gltf", root, "HFTransceiver", Vector3(-0.35, hf_top, -0.8), Vector3.ZERO, Vector3.ONE * 1.35)
	_tag_interactable(root, Vector3(-0.35, hf_top + 0.22, -0.8), Vector3(0.85, 0.55, 0.68), "hf_console", "Key Station HF-01 Transceiver", {"site_id": 9999})
	_place_gltf(PROPS_BASE + "cassette_player/cassette_player.gltf", root, "HFRecorder", Vector3(0.55, hf_top, -0.78), Vector3(0.0, -0.35, 0.0), Vector3.ONE * 1.4)
	_place_gltf(PROPS_HD_BASE + "vintage_oil_lamp/vintage_oil_lamp.gltf", root, "HFLamp", Vector3(-1.05, hf_top, -0.88), Vector3.ZERO, Vector3.ONE * 0.72)
	_place_gltf(PROPS_HD_BASE + "portable_generator/portable_generator.gltf", root, "CacheGen", Vector3(-2.4, 0.175, 2.2), Vector3(0.0, 0.4, 0.0), Vector3.ONE * 1.3)
	_place_gltf(PROPS_HD_BASE + "old_military_compressor/old_military_compressor.gltf", root, "CacheCompressor", Vector3(-2.6, 0.175, -0.6), Vector3(0.0, 0.8, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "worn_metal_rack/worn_metal_rack.gltf", root, "CacheRack", Vector3(2.2, 0.175, -0.2), Vector3(0.0, -PI * 0.5, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "water_manhole_cover/water_manhole_cover.gltf", root, "CacheHatch", Vector3(0.0, 0.19, 1.8), Vector3.ZERO, Vector3.ONE * 1.3)
	_tag_interactable(root, Vector3(0.0, 0.28, 1.8), Vector3(1.15, 0.45, 1.15), "hf_hatch", "Inspect 1962 Hatch & Bolts", {"site_id": 9999})
	_place_gltf(PROPS_HD_BASE + "power_box_01/power_box_01.gltf", root, "CachePowerBox", Vector3(2.68, 1.45, -2.6), Vector3(0.0, -PI * 0.5, 0.0), Vector3.ONE * 1.2)
	_place_gltf(PROPS_HD_BASE + "wooden_military_crate/wooden_military_crate.gltf", root, "CacheMilCrate", Vector3(2.1, 0.175, -1.6), Vector3(0.0, 0.35, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "medical_box/medical_box.gltf", root, "CacheMedKit", Vector3(2.2, 0.64, -1.6), Vector3(0.0, -0.4, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "metal_jerrycan_green/metal_jerrycan_green.gltf", root, "CacheJerrycan", Vector3(-1.4, 0.175, 2.2), Vector3(0.0, -0.2, 0.0), Vector3.ONE)
	_place_gltf(PROPS_BASE + "ammo_box/ammo_box.gltf", root, "CacheEquipment", Vector3(1.8, 0.175, 1.4), Vector3.ZERO, Vector3.ONE * 1.5)
	_place_gltf(PROPS_HD_BASE + "lighting_tower.glb", root, "CacheLightTower", Vector3(-5.2, 0.0, 4.4), Vector3(0.0, 0.85, 0.0), Vector3.ONE)
	_place_chainlink_run(root, Vector3(-3.8, 0.0, -4.4), 4, 0.0)

	var mast := _make_cyl(0.07, 11.5, assets.mat_rusted_iron); mast.position = Vector3(2.8, 5.75, -2.6); root.add_child(mast)
	var mat_glow := ForestMaterials.build_emissive_material(Color(0.18, 1.0, 0.65), 10.0)
	var beacon_bulb := _make_box(Vector3(0.25, 0.25, 0.25), mat_glow); beacon_bulb.position = Vector3(2.8, 11.6, -2.6); root.add_child(beacon_bulb)
	var beacon_lt := OmniLight3D.new(); beacon_lt.position = Vector3(2.8, 11.7, -2.6); beacon_lt.light_color = Color(0.18, 1.0, 0.65); beacon_lt.light_energy = 7.5; beacon_lt.omni_range = 32.0; beacon_lt.shadow_enabled = false; root.add_child(beacon_lt)
	beacons.append({"light": beacon_lt, "mat": mat_glow, "base": 7.5})

	var work_lt := OmniLight3D.new()
	work_lt.position = Vector3(0.0, 2.5, 0.0)
	work_lt.light_color = Color(1.0, 0.86, 0.56)
	work_lt.light_energy = 3.2
	work_lt.omni_range = 12.0
	work_lt.shadow_enabled = false
	root.add_child(work_lt)
	flickers.append({"light": work_lt, "base": 3.2, "speed": 2.8, "phase": 0.2})


static func _build_ranger_outpost(root: Node3D, site: Dictionary, assets: CascadeAssetBank, swaying: Array, flickers: Array) -> void:
	var sid: int = int(site["id"])
	var sub: String = String(site.get("subtype", "forestry_station"))

	# Main forestry station cabin on concrete skirt
	var main_cab := Node3D.new()
	main_cab.name = "OutpostMainCabin"
	main_cab.position = Vector3(-3.6, 0.0, -1.2)
	main_cab.rotation.y = 0.25
	root.add_child(main_cab)
	_add_box_col(main_cab, Vector3(0.0, -0.85, 0.0), Vector3(5.6, 1.7, 4.6), assets.mat_concrete)
	_build_simple_shack_shell(main_cab, 5.4, 4.4, 2.9, assets, true)

	# Interior timber desk, log clipboard, medkit & stove matching rustic PNW station
	_place_gltf(PROPS_BASE + "WoodenTable_01/WoodenTable_01.gltf", main_cab, "OutpostDesk", Vector3(1.1, 0.10, -0.5), Vector3.ZERO, Vector3.ONE * 1.25)
	_place_gltf(PROPS_HD_BASE + "vintage_radio_transceiver/vintage_radio_transceiver.gltf", main_cab, "OutpostRadio", Vector3(0.75, 0.78, -0.5), Vector3(0.0, -0.3, 0.0), Vector3.ONE * 1.1)
	_tag_interactable(main_cab, Vector3(0.75, 0.92, -0.5), Vector3(0.65, 0.42, 0.55), "radio_box", "Toggle Outpost Desk Radio", {"radio_id": "outpost_rad_%d" % sid, "radio_label": "Outpost VHF Desk Radio"})
	_place_gltf(PROPS_BASE + "cassette_player/cassette_player.gltf", main_cab, "OutpostTape", Vector3(1.38, 0.78, -0.45), Vector3(0.0, 0.35, 0.0), Vector3.ONE * 1.3)
	_tag_interactable(main_cab, Vector3(1.38, 0.92, -0.45), Vector3(0.52, 0.36, 0.45), "radio_box_take", "Pick Up Portable Radio Box", {"radio_id": "outpost_deck_%d" % sid, "radio_label": "Portable Cassette Radio"})
	_place_gltf(PROPS_HD_BASE + "clipboard/clipboard.gltf", main_cab, "OutpostLogClipboard", Vector3(1.05, 0.78, -0.24), Vector3(0.0, 0.4, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "television_02/television_02.gltf", main_cab, "OutpostCRT", Vector3(0.45, 0.78, -0.64), Vector3(0.0, 0.45, 0.0), Vector3.ONE * 0.88)
	_place_gltf(PROPS_HD_BASE + "service_pistol/service_pistol.gltf", main_cab, "OutpostSidearm", Vector3(1.22, 0.80, -0.26), Vector3(0.0, 0.65, PI * 0.5), Vector3.ONE * 1.1)
	_place_gltf(PROPS_BASE + "WoodenChair_01/WoodenChair_01.gltf", main_cab, "OutpostChair", Vector3(1.05, 0.10, 0.18), Vector3(0.0, 0.25, 0.0), Vector3.ONE * 0.36)
	_place_gltf(PROPS_HD_BASE + "barrel_stove/barrel_stove.gltf", main_cab, "OutpostStove", Vector3(-1.7, 0.10, -1.2), Vector3(0.0, 0.5, 0.0), Vector3.ONE)
	_tag_interactable(main_cab, Vector3(-1.7, 0.52, -1.2), Vector3(0.85, 0.90, 0.85), "stove", "Warm / Boil Water at Outpost Stove", {"site_id": sid})
	_place_gltf(PROPS_HD_BASE + "vintage_day_bed/vintage_day_bed.gltf", main_cab, "OutpostCot", Vector3(-1.4, 0.10, 0.85), Vector3(0.0, PI * 0.5, 0.0), Vector3.ONE)
	_tag_interactable(main_cab, Vector3(-1.4, 0.48, 0.85), Vector3(1.1, 0.75, 2.0), "cot", "Rest on Outpost Cot", {"site_id": sid})
	_place_gltf(PROPS_HD_BASE + "medical_box/medical_box.gltf", main_cab, "OutpostMedkit", Vector3(1.55, 0.78, -0.62), Vector3(0.0, -0.4, 0.0), Vector3.ONE)
	_tag_interactable(main_cab, Vector3(1.55, 0.86, -0.62), Vector3(0.55, 0.35, 0.45), "pickup", "Take Outpost Medkit", {"pickup_id": "ro_med_%d" % sid, "loot_kind": "medkit"})
	_place_gltf(PROPS_HD_BASE + "boombox/boombox.gltf", main_cab, "OutpostBoombox", Vector3(1.55, 0.78, -0.24), Vector3(0.0, -0.35, 0.0), Vector3.ONE * 0.82)
	_place_gltf(PROPS_HD_BASE + "fire_alarm/fire_alarm.gltf", main_cab, "OutpostFireAlarm", Vector3(0.98, 1.55, 2.29), Vector3.ZERO, Vector3.ONE * 1.4)
	_place_gltf(PROPS_HD_BASE + "painted_wooden_bench/painted_wooden_bench.gltf", main_cab, "OutpostPorchBench", Vector3(1.62, 0.10, 2.55), Vector3.ZERO, Vector3.ONE * 0.78)
	_place_gltf(PROPS_HD_BASE + "bolt_action_rifle_7_62/bolt_action_rifle_7_62.gltf", main_cab, "OutpostRifle", Vector3(2.02, 0.52, -1.85), Vector3(1.38, 0.2, 0.0), Vector3.ONE * 1.05)
	_place_gltf(PROPS_HD_BASE + "wooden_bookshelf_worn/wooden_bookshelf_worn.gltf", main_cab, "OutpostBookshelf", Vector3(1.68, 0.10, -1.90), Vector3.ZERO, Vector3.ONE * 0.85)
	_place_gltf(PROPS_HD_BASE + "wooden_picnic_table/wooden_picnic_table.gltf", root, "OutpostPicnicTable", Vector3(2.2, 0.0, -5.2), Vector3(0.0, 0.25, 0.0), Vector3.ONE * 0.95)
	_place_floodlight_stand(root, Vector3(-5.8, 0.0, 4.6), 0.6)
	_place_gltf(PROPS_HD_BASE + "utility_box_02/utility_box_02.gltf", root, "OutpostUtilityBox", Vector3(-6.5, 0.0, -1.6), Vector3(0.0, 0.8, 0.0), Vector3.ONE)
	_place_gltf(PROPS_BASE + "Barrel_01/Barrel_01.gltf", root, "OutpostFuelDrum", Vector3(5.6, 0.0, -3.4), Vector3.ZERO, Vector3.ONE * 1.15)
	_attach_swaying_lantern(main_cab, Vector3(-1.7, 2.20, 2.45), assets, swaying, flickers, Color(1.0, 0.64, 0.28), 3.6)

	# Generator & sanctuary floodlight outside cabin
	_place_gltf(PROPS_HD_BASE + "portable_generator/portable_generator.gltf", root, "OutpostGen", Vector3(-7.2, 0.0, 0.4), Vector3(0.0, 0.8, 0.0), Vector3.ONE * 1.2)
	_tag_interactable(root, Vector3(-7.2, 0.35, 0.4), Vector3(1.0, 0.75, 0.8), "generator", "Service Outpost Generator", {"site_id": sid})
	_place_gltf(PROPS_HD_BASE + "metal_jerrycan_green/metal_jerrycan_green.gltf", root, "OutpostDiesel", Vector3(-6.4, 0.0, 1.5), Vector3(0.0, -0.3, 0.0), Vector3.ONE)
	_tag_interactable(root, Vector3(-6.4, 0.25, 1.5), Vector3(0.5, 0.5, 0.5), "pickup", "Take 5L Diesel Jerrycan", {"pickup_id": "ro_diesel_%d" % sid, "loot_kind": "diesel"})
	_place_gltf(PROPS_HD_BASE + "wooden_military_crate/wooden_military_crate.gltf", root, "OutpostCrate", Vector3(1.8, 0.0, 3.2), Vector3(0.0, 0.5, 0.0), Vector3.ONE * 0.9)
	_tag_interactable(root, Vector3(1.8, 0.25, 3.2), Vector3(1.1, 0.55, 0.6), "pickup", "Loot Outpost Rations", {"pickup_id": "ro_rat_%d" % sid, "loot_kind": "ration"})
	_place_gltf(PROPS_HD_BASE + "metal_toolbox/metal_toolbox.gltf", root, "OutpostBatteryBox", Vector3(2.9, 0.0, 2.4), Vector3(0.0, -0.4, 0.0), Vector3.ONE)
	_tag_interactable(root, Vector3(2.9, 0.18, 2.4), Vector3(0.55, 0.35, 0.45), "pickup", "Take Outpost 6V Battery", {"pickup_id": "ro_batt_%d" % sid, "loot_kind": "battery"})
	var rog1: String = _pick_gear(ALPINE_GEAR_POOL, sid * 3 + 1)
	var rog2: String = _pick_gear(ALPINE_GEAR_POOL, sid * 7 + 4)
	var rog3: String = _pick_gear(CAMP_GEAR_POOL, sid * 11 + 2)
	_spawn_clothing_cache(root, Vector3(4.2, 0.0, 1.2), "ro_gear_a_%d" % sid, rog1, assets, 0.2)
	_spawn_clothing_cache(root, Vector3(-4.5, 0.0, -2.4), "ro_gear_b_%d" % sid, rog2, assets, -1.1)
	_spawn_clothing_cache(root, Vector3(0.5, 0.0, -4.2), "ro_gear_c_%d" % sid, rog3, assets, 0.8)
	_spawn_clothing_cache(root, Vector3(-3.1, 0.0, 3.0), "ro_rep_%d" % sid, "repair_kit", assets, 0.4)
	_spawn_clothing_cache(root, Vector3(3.4, 0.0, -2.8), "ro_food_%d" % sid, _pick_gear(CAMPCRAFT_LOOT_POOL, sid * 11 + 3), assets, -0.7)

	var sanc_lt := OmniLight3D.new()
	sanc_lt.position = Vector3(0.0, 4.4, 1.2)
	sanc_lt.light_color = Color(0.95, 0.90, 0.78)
	sanc_lt.omni_range = 22.0
	sanc_lt.visible = false
	sanc_lt.set_meta("sanctuary_light", true)
	sanc_lt.set_meta("powered_energy", 5.5)
	root.add_child(sanc_lt)

	# Subtype variation: helipad apron, secondary weather shed, or parked ranger wagon
	if sub == "helipad_clearing":
		_add_box_col(root, Vector3(4.8, -0.35, -1.0), Vector3(8.5, 0.90, 8.5), assets.mat_concrete)
		_place_gltf(PROPS_HD_BASE + "lighting_tower.glb", root, "HelipadTower", Vector3(8.2, 0.0, 3.2), Vector3(0.0, -0.9, 0.0), Vector3.ONE)
	elif sub == "weather_post":
		var shed := Node3D.new()
		shed.position = Vector3(4.4, 0.0, -2.0)
		shed.rotation.y = -0.45
		root.add_child(shed)
		_build_simple_shack_shell(shed, 3.0, 2.6, 2.5, assets, true)
		_place_gltf(PROPS_HD_BASE + "utility_box_01/utility_box_01.gltf", root, "WeatherBox", Vector3(3.0, 0.0, 1.4), Vector3.ZERO, Vector3.ONE)
	else:
		_place_gltf("res://assets/models/vehicles/station_wagon.glb", root, "OutpostWagon", Vector3(4.2, 0.0, 1.2), Vector3(0.0, -0.65, 0.0), Vector3.ONE)
		_place_chainlink_run(root, Vector3(-4.2, 0.0, -6.2), 4, 0.0)
	_dress_clearing_perimeter(root, 6.5, 16.0, 34, sid * 19 + 5, true)


static func _build_forestry_worksite(root: Node3D, site: Dictionary, assets: CascadeAssetBank, flickers: Array) -> void:
	var sid: int = int(site["id"])
	var sub: String = String(site.get("subtype", "clearcut_landing"))

	_place_hd_log_pile(root, "WorkLogsA", Vector3(-3.8, 0.0, -2.4), 0.25, assets)
	_place_hd_log_pile(root, "WorkLogsB", Vector3(-3.4, 0.0, 1.8), -0.35, assets)
	_place_gltf("res://assets/models/vehicles/cargo_van.glb", root, "WorkTruck", Vector3(3.6, 0.0, -0.8), Vector3(0.0, -0.55, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "portable_generator/portable_generator.gltf", root, "WorkGen", Vector3(-0.6, 0.0, -3.2), Vector3(0.0, 0.6, 0.0), Vector3.ONE * 1.25)
	_place_gltf(PROPS_HD_BASE + "tool_cart/tool_cart.gltf", root, "WorkCart", Vector3(0.8, 0.0, 1.6), Vector3(0.0, 0.4, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "metal_toolbox/metal_toolbox.gltf", root, "WorkToolbox", Vector3(1.1, 0.04, 2.6), Vector3(0.0, -0.4, 0.0), Vector3.ONE * 1.1)
	_tag_interactable(root, Vector3(1.1, 0.16, 2.6), Vector3(0.55, 0.35, 0.45), "pickup", "Search Worksite Toolbox (Spark Plug)", {"pickup_id": "fw_plug_%d" % sid, "loot_kind": "spark_plug"})
	_place_gltf(PROPS_HD_BASE + "metal_jerrycan_green/metal_jerrycan_green.gltf", root, "WorkDiesel", Vector3(-1.4, 0.0, -2.6), Vector3(0.0, 0.5, 0.0), Vector3.ONE)
	_tag_interactable(root, Vector3(-1.4, 0.25, -2.6), Vector3(0.5, 0.5, 0.5), "pickup", "Take 5L Diesel Jerrycan", {"pickup_id": "fw_diesel_%d" % sid, "loot_kind": "diesel"})
	_spawn_clothing_cache(root, Vector3(2.4, 0.0, -1.8), "fw_gear_%d" % sid, _pick_gear(CAMP_GEAR_POOL, sid * 6 + 1), assets, 0.5)
	_place_gltf(PROPS_HD_BASE + "wooden_axe_03/wooden_axe_03.gltf", root, "WorkAxe", Vector3(-2.1, 0.26, 0.4), Vector3(1.42, 0.8, 0.2), Vector3.ONE * 1.15)
	_place_gltf(PROPS_HD_BASE + "rusted_spade_01/rusted_spade_01.gltf", root, "WorkSpade", Vector3(-2.5, 0.50, 0.9), Vector3(0.22, 0.3, 0.12), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "sledgehammer_01/sledgehammer_01.gltf", root, "WorkSledge", Vector3(-1.8, 0.55, -0.5), Vector3(0.15, -0.4, -0.18), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "hand_truck/hand_truck.gltf", root, "WorkHandTruck", Vector3(1.6, 0.0, 0.8), Vector3(0.0, -0.7, 0.0), Vector3.ONE)
	_place_gltf(PROPS_HD_BASE + "old_tyre/old_tyre.gltf", root, "WorkTyre", Vector3(2.8, 0.16, 1.4), Vector3(1.45, 0.4, 0.0), Vector3.ONE)
	_place_gltf(PROPS_BASE + "Barrel_01/Barrel_01.gltf", root, "WorkDrum", Vector3(-0.4, 0.0, 3.0), Vector3.ZERO, Vector3.ONE * 1.15)

	if sub == "portable_sawmill" or sub == "cable_yarder":
		_place_gltf(PROPS_HD_BASE + "old_military_compressor/old_military_compressor.gltf", root, "WorkCompressor", Vector3(0.4, 0.0, -0.6), Vector3(0.0, 0.9, 0.0), Vector3.ONE)
		_place_floodlight_stand(root, Vector3(2.4, 0.0, 3.8), -0.6)
	else:
		_place_gltf(PROPS_HD_BASE + "wooden_crate_01/wooden_crate_01.gltf", root, "WorkCrate", Vector3(0.4, 0.0, -0.8), Vector3(0.0, 0.3, 0.0), Vector3.ONE * 1.15)
		var work_lt := OmniLight3D.new()
		work_lt.position = Vector3(0.0, 2.6, 0.0)
		work_lt.light_color = Color(1.0, 0.72, 0.36)
		work_lt.light_energy = 2.2
		work_lt.omni_range = 12.0
		work_lt.shadow_enabled = false
		root.add_child(work_lt)
		flickers.append({"light": work_lt, "base": 2.2, "speed": 6.4, "phase": float(sid)})


static func _build_abandoned_vehicle(root: Node3D, site: Dictionary, assets: CascadeAssetBank, flickers: Array) -> void:
	var sid: int = int(site["id"])
	var sub: String = String(site.get("subtype", "station_wagon"))

	if sub == "derailed_boxcar":
		_place_hd_freight_boxcar(root, "DerailedBoxcar", Vector3(0.0, 0.14, 0.0), Vector3(0.06, 0.22, -0.14), assets)
	elif sub == "log_truck":
		_place_gltf("res://assets/models/vehicles/cargo_van.glb", root, "AbandonedLogTruck", Vector3.ZERO, Vector3(0.0, 0.0, 0.04), Vector3.ONE)
		_attach_box_col(root, Vector3(0.0, 1.25, 0.0), Vector3(2.1, 2.3, 5.4), Vector3.ZERO)
	elif sub == "patrol_sedan":
		_place_gltf(PROPS_HD_BASE + "covered_car/covered_car.gltf", root, "AbandonedCoveredCar", Vector3.ZERO, Vector3.ZERO, Vector3.ONE)
		_attach_box_col(root, Vector3(0.0, 0.85, 0.0), Vector3(2.0, 1.6, 4.6), Vector3.ZERO)
	elif sub == "forestry_pickup":
		_place_gltf("res://assets/models/vehicles/cargo_van.glb", root, "AbandonedForestryVan", Vector3.ZERO, Vector3(0.0, PI * 0.5, 0.0), Vector3.ONE)
		_attach_box_col(root, Vector3(0.0, 1.25, 0.0), Vector3(2.1, 2.3, 5.4), Vector3.ZERO)
	else:
		_place_gltf("res://assets/models/vehicles/station_wagon.glb", root, "AbandonedWagon", Vector3.ZERO, Vector3.ZERO, Vector3.ONE)
		_attach_box_col(root, Vector3(0.0, 0.85, 0.0), Vector3(2.0, 1.6, 4.6), Vector3.ZERO)

	# Salvageable trunk/side loot
	var loot_pool: Array[String] = ["battery", "medkit", "diesel", "ration", "flare"]
	var chosen: String = loot_pool[sid % loot_pool.size()]
	var label_map: Dictionary = {
		"battery": "Salvage Spare Battery from Wreck",
		"medkit": "Take First-Aid Kit from Vehicle",
		"diesel": "Siphon 5L Diesel from Tank",
		"ration": "Scavenge Rations from Cab",
		"flare": "Take Road Flares from Trunk",
	}
	_place_gltf(PROPS_HD_BASE + "plastic_crate_02/plastic_crate_02.gltf", root, "VehSalvageCrate", Vector3(1.5, 0.0, 1.2), Vector3(0.0, 0.4, 0.0), Vector3.ONE)
	_tag_interactable(root, Vector3(1.5, 0.25, 1.2), Vector3(0.8, 0.55, 0.8), "pickup", String(label_map[chosen]), {"pickup_id": "veh_loot_%d" % sid, "loot_kind": chosen})
	_spawn_clothing_cache(root, Vector3(-1.9, 0.0, 1.4), "veh_gear_%d" % sid, _pick_gear(CAMP_GEAR_POOL, sid * 13 + 5), assets, -0.4)

	if sid % 3 == 0:
		var haz := OmniLight3D.new()
		haz.position = Vector3(0.0, 0.9, 2.5)
		haz.light_color = Color(1.0, 0.36, 0.08)
		haz.light_energy = 1.6
		haz.omni_range = 6.5
		haz.shadow_enabled = false
		root.add_child(haz)
		flickers.append({"light": haz, "base": 1.6, "speed": 3.8, "phase": float(sid) * 0.7})


static func _build_road_barricade(root: Node3D, site: Dictionary, assets: CascadeAssetBank, flickers: Array) -> void:
	var sid: int = int(site["id"])
	var sub: String = String(site.get("subtype", "jersey_chicane"))

	if sub == "fallen_pole":
		_place_gltf(FOREST_BASE + "dead_tree_trunk/dead_tree_trunk.gltf", root, "BarricadeFallenTree", Vector3(0.0, 0.12, 0.0), Vector3(0.05, 1.45, 0.06), Vector3.ONE * 1.45)
		_place_gltf(PROPS_BASE + "Barrel_01/Barrel_01.gltf", root, "BarricadeDrum", Vector3(2.4, 0.0, 1.2), Vector3.ZERO, Vector3.ONE * 1.1)
	elif sub == "smashed_gate":
		_place_gltf(PROPS_HD_BASE + "concrete_road_barrier/concrete_road_barrier.gltf", root, "SmashedBarrierA", Vector3(-1.8, 0.0, 0.0), Vector3(0.08, 0.25, -0.12), Vector3.ONE)
		_place_gltf(PROPS_HD_BASE + "concrete_road_barrier_02/concrete_road_barrier_02.gltf", root, "SmashedBarrierB", Vector3(2.1, 0.0, 0.6), Vector3(-0.06, -0.45, 0.15), Vector3.ONE)
		_place_hd_trail_sign(root, "BarricadeSign", Vector3(3.4, 0.0, 1.4), -0.4, assets)
	else:
		_place_gltf(PROPS_HD_BASE + "concrete_road_barrier/concrete_road_barrier.gltf", root, "BarJerseyL", Vector3(-1.8, 0.0, -0.8), Vector3(0.0, 0.22, 0.0), Vector3.ONE)
		_place_gltf(PROPS_HD_BASE + "concrete_road_barrier_02/concrete_road_barrier_02.gltf", root, "BarJerseyR", Vector3(1.8, 0.0, 0.9), Vector3(0.0, -0.28, 0.0), Vector3.ONE)
		_place_hd_trail_sign(root, "BarDetourSign", Vector3(3.2, 0.0, 1.6), -0.35, assets)

	var warn := OmniLight3D.new()
	warn.position = Vector3(0.0, 0.55, 0.0)
	warn.light_color = Color(1.0, 0.22, 0.08) if (sid % 2 == 0) else Color(1.0, 0.56, 0.12)
	warn.light_energy = 1.9
	warn.omni_range = 8.0
	warn.shadow_enabled = false
	root.add_child(warn)
	flickers.append({"light": warn, "base": 1.9, "speed": 5.2, "phase": float(sid)})
	var bar_kinds: Array[String] = ["flare", "battery", "ration"]
	var bar_pick: String = bar_kinds[sid % bar_kinds.size()]
	_place_gltf(PROPS_HD_BASE + "plastic_crate_02/plastic_crate_02.gltf", root, "BarricadeSupply", Vector3(2.2, 0.0, -1.3), Vector3(0.0, 0.45, 0.0), Vector3.ONE * 0.9)
	_tag_interactable(root, Vector3(2.2, 0.22, -1.3), Vector3(0.75, 0.50, 0.65), "pickup", "Salvage Barricade Supplies", {"pickup_id": "bar_loot_%d" % sid, "loot_kind": bar_pick})
	_spawn_clothing_cache(root, Vector3(-2.4, 0.0, 1.5), "bar_gear_%d" % sid, _pick_gear(ALPINE_GEAR_POOL, sid * 8 + 3), assets, 0.9)


static func _build_isolated_discovery(root: Node3D, site: Dictionary, assets: CascadeAssetBank, flickers: Array) -> void:
	var sid: int = int(site["id"])
	var sub: String = String(site.get("subtype", "survey_cairn"))

	match sub:
		"survey_cairn":
			_place_gltf(FOREST_BASE + "boulder_01/boulder_01.gltf", root, "CairnBase", Vector3(0.0, -0.15, 0.0), Vector3(0.0, 0.5, 0.0), Vector3.ONE * 1.1)
			_place_hd_trail_sign(root, "SurveyMarkerPost", Vector3(0.8, 0.0, 0.2), 0.6, assets)
			_place_gltf(PROPS_HD_BASE + "seadogs_compass/seadogs_compass.gltf", root, "CairnCompass", Vector3(0.3, 0.12, 0.8), Vector3(0.0, 0.9, 0.0), Vector3.ONE * 1.3)
			_tag_interactable(root, Vector3(0.3, 0.22, 0.8), Vector3(0.55, 0.4, 0.55), "pickup", "Pick Up Survey Compass", {"pickup_id": "iso_comp_%d" % sid, "loot_kind": "compass"})
		"collapsed_shed":
			_add_box_col(root, Vector3(0.0, 0.45, 0.0), Vector3(2.8, 0.16, 2.4), assets.mat_plank)
			_place_gltf(PROPS_HD_BASE + "wooden_crate_01/wooden_crate_01.gltf", root, "ShedCrate", Vector3(1.2, 0.0, 0.8), Vector3(0.0, 0.4, 0.0), Vector3.ONE)
			_place_gltf(PROPS_HD_BASE + "metal_toolbox/metal_toolbox.gltf", root, "ShedToolbox", Vector3(-1.0, 0.05, 0.9), Vector3(0.0, -0.6, 0.0), Vector3.ONE)
			_tag_interactable(root, Vector3(-1.0, 0.16, 0.9), Vector3(0.55, 0.35, 0.45), "pickup", "Salvage Spark Plug", {"pickup_id": "iso_plug_%d" % sid, "loot_kind": "spark_plug"})
			_place_gltf(PROPS_HD_BASE + "wooden_axe_02/wooden_axe_02.gltf", root, "ShedAxe", Vector3(0.5, 0.08, -1.1), Vector3(0.1, 0.2, 1.35), Vector3.ONE)
		"tree_stand":
			for sx in [-0.85, 0.85]:
				for sz in [-0.85, 0.85]:
					var st := _make_cyl(0.09, 3.2, assets.mat_creosote)
					st.position = Vector3(sx, 1.5, sz)
					root.add_child(st)
			_add_box_col(root, Vector3(0.0, 3.05, 0.0), Vector3(2.0, 0.16, 2.0), assets.mat_plank)
			_place_gltf(PROPS_HD_BASE + "wooden_ladder/wooden_ladder.gltf", root, "StandLadder", Vector3(0.0, 0.0, 1.25), Vector3(-0.22, 0.0, 0.0), Vector3(0.85, 2.2, 0.85))
			_place_gltf(PROPS_HD_BASE + "russian_food_cans_01/russian_food_cans_01.gltf", root, "StandCans", Vector3(0.6, 0.04, 1.6), Vector3.ZERO, Vector3.ONE)
			_tag_interactable(root, Vector3(0.6, 0.18, 1.6), Vector3(0.55, 0.35, 0.55), "pickup", "Take Cached Rations", {"pickup_id": "iso_rat_%d" % sid, "loot_kind": "ration"})
		"spring_pump":
			_add_box_col(root, Vector3(0.0, 0.25, 0.0), Vector3(1.8, 0.7, 1.8), assets.mat_concrete)
			_place_gltf(PROPS_HD_BASE + "water_manhole_cover/water_manhole_cover.gltf", root, "SpringCap", Vector3(0.0, 0.62, 0.0), Vector3.ZERO, Vector3.ONE * 1.1)
			_place_gltf(PROPS_HD_BASE + "plastic_bottle_gallon/plastic_bottle_gallon.gltf", root, "SpringJug", Vector3(1.2, 0.02, 0.5), Vector3(0.0, 0.7, 0.0), Vector3.ONE * 1.15)
			_place_gltf(PROPS_BASE + "Barrel_01/Barrel_01.gltf", root, "SpringDrum", Vector3(-1.3, 0.0, -0.4), Vector3.ZERO, Vector3.ONE)
		"dropped_pack":
			_place_gltf(PROPS_HD_BASE + "wooden_military_crate/wooden_military_crate.gltf", root, "DroppedCrate", Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.6, 0.0), Vector3.ONE * 0.78)
			_place_gltf(PROPS_HD_BASE + "medical_box/medical_box.gltf", root, "DroppedMed", Vector3(0.9, 0.04, 0.4), Vector3(0.0, -0.4, 0.0), Vector3.ONE)
			_tag_interactable(root, Vector3(0.9, 0.16, 0.4), Vector3(0.55, 0.35, 0.45), "pickup", "Take Abandoned Medkit", {"pickup_id": "iso_med_%d" % sid, "loot_kind": "medkit"})
			_place_gltf(PROPS_HD_BASE + "clipboard/clipboard.gltf", root, "DroppedLog", Vector3(-0.6, 0.04, 0.7), Vector3(0.0, 1.1, 0.0), Vector3.ONE * 1.25)
		_:
			# burned_radio_crate
			_place_gltf(PROPS_HD_BASE + "stone_fire_pit/stone_fire_pit.gltf", root, "BurnedPit", Vector3(0.0, 0.14, 0.0), Vector3.ZERO, Vector3.ONE)
			_place_gltf(PROPS_HD_BASE + "vintage_radio_transceiver/vintage_radio_transceiver.gltf", root, "BurnedRadio", Vector3(1.1, 0.04, 0.4), Vector3(0.15, 0.8, 0.2), Vector3.ONE)
			_tag_interactable(root, Vector3(1.1, 0.20, 0.4), Vector3(0.65, 0.42, 0.55), "radio_box", "Toggle Scorched Field Radio", {"radio_id": "burned_rad_%d" % sid, "radio_label": "Scorched Field Transceiver"})
			_place_gltf(PROPS_BASE + "ammo_box/ammo_box.gltf", root, "BurnedBattBox", Vector3(-0.9, 0.04, 0.6), Vector3(0.0, 0.3, 0.0), Vector3.ONE * 1.2)
			_tag_interactable(root, Vector3(-0.9, 0.16, 0.6), Vector3(0.55, 0.35, 0.45), "pickup", "Salvage Spare Battery", {"pickup_id": "iso_batt_%d" % sid, "loot_kind": "battery"})
			var emb := OmniLight3D.new()
			emb.position = Vector3(0.0, 0.35, 0.0)
			emb.light_color = Color(1.0, 0.42, 0.14)
			emb.light_energy = 1.2
			emb.omni_range = 6.0
			emb.shadow_enabled = false
			root.add_child(emb)
			flickers.append({"light": emb, "base": 1.2, "speed": 3.4, "phase": float(sid)})


static func _build_simple_shack_shell(parent: Node3D, w: float, d: float, h: float, assets: CascadeAssetBank, open_doorway: bool) -> void:
	# Multi-element architectural forestry cabin / ranger outpost shell with corner timber pilasters,
	# recessed glowing multi-pane frosted windows, overhanging porch deck & posts, fascia roof beams, & exterior sconces.
	_add_box_col(parent, Vector3(0.0, -0.08, 0.35), Vector3(w + 0.6, 0.36, d + 1.5), assets.mat_concrete)
	var wh: float = h + 0.22
	_add_box_col(parent, Vector3(0.0, wh * 0.5, -d * 0.5), Vector3(w, wh, 0.16), assets.mat_plank)
	# Side walls with REAL architectural window cutouts (1.16m x 0.88m open apertures!)
	var win_y0: float = 1.04
	var win_y1: float = 1.92
	var win_z0: float = -0.53
	var win_z1: float = 0.63
	for sx in [-w * 0.5, w * 0.5]:
		# Lower wall below window sill
		_add_box_col(parent, Vector3(sx, win_y0 * 0.5, 0.0), Vector3(0.16, win_y0, d), assets.mat_plank)
		# Upper wall above window lintel
		var top_h: float = maxf(0.25, wh - win_y1)
		_add_box_col(parent, Vector3(sx, win_y1 + top_h * 0.5, 0.0), Vector3(0.16, top_h, d), assets.mat_plank)
		# Rear & front piers flanking the window opening
		var rear_d: float = maxf(0.15, (win_z0 - (-d * 0.5)))
		_add_box_col(parent, Vector3(sx, (win_y0 + win_y1) * 0.5, -d * 0.5 + rear_d * 0.5), Vector3(0.16, win_y1 - win_y0, rear_d), assets.mat_plank)
		var front_d: float = maxf(0.15, (d * 0.5 - win_z1))
		_add_box_col(parent, Vector3(sx, (win_y0 + win_y1) * 0.5, win_z1 + front_d * 0.5), Vector3(0.16, win_y1 - win_y0, front_d), assets.mat_plank)

	# Corner heavy creosote structural timber posts & top fascia girts
	for cx in [-w * 0.5, w * 0.5]:
		for cz in [-d * 0.5, d * 0.5]:
			var post := _make_box(Vector3(0.24, wh + 0.15, 0.24), assets.mat_creosote)
			post.position = Vector3(cx, wh * 0.5, cz)
			parent.add_child(post)

	if open_doorway:
		var door_w: float = minf(1.24, w * 0.30)
		var side_w: float = maxf(0.45, (w - door_w) * 0.5)
		_add_box_col(parent, Vector3(-(door_w * 0.5 + side_w * 0.5), wh * 0.5, d * 0.5), Vector3(side_w, wh, 0.16), assets.mat_plank)
		_add_box_col(parent, Vector3(door_w * 0.5 + side_w * 0.5, wh * 0.5, d * 0.5), Vector3(side_w, wh, 0.16), assets.mat_plank)
		_add_box_col(parent, Vector3(0.0, wh - 0.38, d * 0.5), Vector3(door_w, 0.76, 0.16), assets.mat_plank)
		# Doorway timber jambs & header aligned strictly to wall edges (zero posts inside opening!)
		var jamb_l := _make_box(Vector3(0.10, wh - 0.76, 0.22), assets.mat_creosote)
		jamb_l.position = Vector3(-door_w * 0.5, (wh - 0.76) * 0.5, d * 0.5)
		parent.add_child(jamb_l)
		var jamb_r := _make_box(Vector3(0.10, wh - 0.76, 0.22), assets.mat_creosote)
		jamb_r.position = Vector3(door_w * 0.5, (wh - 0.76) * 0.5, d * 0.5)
		parent.add_child(jamb_r)
		var lintel := _make_box(Vector3(door_w + 0.20, 0.12, 0.24), assets.mat_creosote)
		lintel.position = Vector3(0.0, wh - 0.74, d * 0.5)
		parent.add_child(lintel)
	else:
		_add_box_col(parent, Vector3(0.0, wh * 0.5, d * 0.5), Vector3(w, wh, 0.16), assets.mat_plank)

	# TRUE Transparent Physical Refractive Glass Windows + Hollow Timber Frames + Interior ReflectionProbe & Real Mirror
	var mat_win_glass := StandardMaterial3D.new()
	mat_win_glass.albedo_color = Color(0.76, 0.85, 0.92, 0.18)
	mat_win_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_win_glass.roughness = 0.035
	mat_win_glass.metallic = 0.14
	mat_win_glass.metallic_specular = 0.96
	mat_win_glass.clearcoat_enabled = true
	mat_win_glass.clearcoat = 1.0
	mat_win_glass.clearcoat_roughness = 0.02
	mat_win_glass.refraction_enabled = true
	mat_win_glass.refraction_scale = 0.025
	mat_win_glass.cull_mode = BaseMaterial3D.CULL_DISABLED

	for sx in [-w * 0.5, w * 0.5]:
		var side_sign: float = signf(sx)
		# Hollow 4-piece wooden window casing (top, bottom sill, left jamb, right jamb)
		var sill := _make_box(Vector3(0.26, 0.07, 1.24), assets.mat_creosote)
		sill.position = Vector3(sx, 1.04, 0.05)
		parent.add_child(sill)
		var head_bar := _make_box(Vector3(0.24, 0.07, 1.24), assets.mat_creosote)
		head_bar.position = Vector3(sx, 1.92, 0.05)
		parent.add_child(head_bar)
		var jamb_a := _make_box(Vector3(0.24, 0.92, 0.07), assets.mat_creosote)
		jamb_a.position = Vector3(sx, 1.48, -0.53)
		parent.add_child(jamb_a)
		var jamb_b := _make_box(Vector3(0.24, 0.92, 0.07), assets.mat_creosote)
		jamb_b.position = Vector3(sx, 1.48, 0.63)
		parent.add_child(jamb_b)
		# Real see-through thin glass sheet (lets sun/moonlight & outside rain show right through!)
		var win_pane := _make_box(Vector3(0.025, 0.84, 1.12), mat_win_glass)
		win_pane.position = Vector3(sx, 1.48, 0.05)
		win_pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(win_pane)
		var mullion_v := _make_box(Vector3(0.08, 0.86, 0.05), assets.mat_creosote)
		mullion_v.position = Vector3(sx, 1.48, 0.05)
		parent.add_child(mullion_v)
		var mullion_h := _make_box(Vector3(0.08, 0.05, 1.14), assets.mat_creosote)
		mullion_h.position = Vector3(sx, 1.48, 0.05)
		parent.add_child(mullion_h)
		if open_doorway:
			var win_spill := OmniLight3D.new()
			win_spill.position = Vector3(sx + side_sign * 0.55, 1.48, 0.05)
			win_spill.light_color = Color(1.0, 0.68, 0.30)
			win_spill.light_energy = 0.72
			win_spill.light_volumetric_fog_energy = 1.6
			win_spill.omni_range = 3.6
			win_spill.shadow_enabled = false
			parent.add_child(win_spill)

	# Front overhanging porch deck + porch awning posts & rails for full cabins (w >= 4.0m)
	if w >= 4.0 and open_doorway:
		# True 1:1 Real-Time Cabin Wall Mirror on rear wall (reflects player, flashlight & room!)
		var cabin_mirror := PlanarMirror.new()
		cabin_mirror.name = "CabinWallMirror"
		cabin_mirror.position = Vector3(0.0, 1.54, -d * 0.5 + 0.12)
		parent.add_child(cabin_mirror)
		# Interior Box-Projected ReflectionProbe for realistic glass, woodstove & metal reflections
		var rprobe := ReflectionProbe.new()
		rprobe.position = Vector3(0.0, wh * 0.5, 0.0)
		rprobe.size = Vector3(w + 1.2, wh + 0.8, d + 1.2)
		rprobe.box_projection = true
		rprobe.interior = true
		rprobe.enable_shadows = true
		rprobe.intensity = 1.05
		parent.add_child(rprobe)
		var porch_z: float = d * 0.5 + 0.95
		for px_p in [-w * 0.44, w * 0.44]:
			var ppost := _make_cyl(0.085, h + 0.05, assets.mat_creosote)
			ppost.position = Vector3(px_p, (h + 0.05) * 0.5, porch_z)
			parent.add_child(ppost)
		var porch_gap_half: float = minf(1.24, w * 0.30) * 0.5 + 0.18
		var rail_span: float = maxf(0.40, w * 0.44 - porch_gap_half)
		var rail_cx: float = porch_gap_half + rail_span * 0.5
		var porch_rail_l := _make_box(Vector3(rail_span, 0.08, 0.08), assets.mat_creosote)
		porch_rail_l.position = Vector3(-rail_cx, 0.88, porch_z)
		parent.add_child(porch_rail_l)
		var porch_rail_r := _make_box(Vector3(rail_span, 0.08, 0.08), assets.mat_creosote)
		porch_rail_r.position = Vector3(rail_cx, 0.88, porch_z)
		parent.add_child(porch_rail_r)
		_place_gltf(PROPS_HD_BASE + "wooden_ladder/wooden_ladder.gltf", parent, "CabinWallLadder", Vector3(w * 0.5 + 0.18, 0.0, -1.32), Vector3(0.0, PI * 0.5, -0.18), Vector3(0.88, 2.20, 0.88))

	# Roof rafters, fascia trim & corrugated metal roof sheets
	var roof := _make_box(Vector3(w + 0.95, 0.10, d + 2.15), assets.mat_corrugated)
	roof.position = Vector3(0.0, h + 0.06, 0.42)
	roof.rotation.x = 0.12
	parent.add_child(roof)
	for rf_x in [-w * 0.45, 0.0, w * 0.45]:
		var rafter := _make_box(Vector3(0.10, 0.16, d + 2.0), assets.mat_creosote)
		rafter.position = Vector3(rf_x, h - 0.04, 0.40)
		rafter.rotation.x = 0.12
		parent.add_child(rafter)
	_place_gltf(PROPS_HD_BASE + "industrial_wall_lamp/industrial_wall_lamp.gltf", parent, "DoorSconceLamp", Vector3(w * 0.24, 2.02, d * 0.5 + 0.12), Vector3.ZERO, Vector3.ONE * 1.15)
	if open_doorway:
		var sconce_lt := OmniLight3D.new()
		sconce_lt.position = Vector3(w * 0.24, 1.92, d * 0.5 + 0.36)
		sconce_lt.light_color = Color(1.0, 0.72, 0.36)
		sconce_lt.light_energy = 1.35
		sconce_lt.omni_range = 6.0
		sconce_lt.shadow_enabled = false
		parent.add_child(sconce_lt)


static func _weather_vehicle(n: Node, tint: Color, min_rough: float) -> void:
	for c in n.get_children():
		_weather_vehicle(c, tint, min_rough)
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			if mi.mesh == null:
				continue
			for s in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(s)
				if mat is StandardMaterial3D:
					var m2 := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					if m2.albedo_color.get_luminance() > 0.35:
						m2.albedo_color = m2.albedo_color * tint
					m2.roughness = maxf(m2.roughness, min_rough)
					m2.metallic = maxf(m2.metallic, 0.10)
					m2.clearcoat = 0.36
					m2.clearcoat_roughness = 0.20
					mi.set_surface_override_material(s, m2)


static func _attach_swaying_lantern(parent: Node3D, hook_pos: Vector3, _assets: CascadeAssetBank, swaying: Array, flickers: Array, col: Color, energy: float) -> void:
	var hook := Node3D.new()
	hook.position = hook_pos
	parent.add_child(hook)
	var ps: PackedScene = _load_scene(PROPS_BASE + "Lantern_01/Lantern_01.gltf")
	if ps != null:
		var ln: Node3D = ps.instantiate() as Node3D
		ln.scale = Vector3.ONE * 1.2
		ln.position = Vector3(0.0, -0.35, 0.0)
		var mat_g: StandardMaterial3D = ForestMaterials.build_emissive_material(col, 4.0)
		_glow_lantern_glass(ln, mat_g)
		hook.add_child(ln)
	var lt := OmniLight3D.new()
	lt.position = Vector3(0.0, -0.25, 0.0)
	lt.light_color = col
	lt.light_energy = energy
	lt.light_volumetric_fog_energy = 2.6
	lt.omni_range = 14.0
	lt.shadow_enabled = false
	hook.add_child(lt)
	swaying.append({"node": hook, "speed": 1.25, "amp": 0.05, "phase": hook_pos.x})
	flickers.append({"light": lt, "base": energy, "speed": 5.2, "phase": hook_pos.z})


static func _glow_lantern_glass(n: Node, mat: Material) -> void:
	for c in n.get_children():
		_glow_lantern_glass(c, mat)
		if c is MeshInstance3D and str(c.name).contains("glass"):
			(c as MeshInstance3D).material_override = mat


static func _glow_oil_lamp(n: Node, flame_mat: Material) -> void:
	var clear_glass := StandardMaterial3D.new()
	clear_glass.albedo_color = Color(0.86, 0.90, 0.94, 0.24)
	clear_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear_glass.roughness = 0.08
	clear_glass.metallic_specular = 0.92
	for c in n.get_children():
		_glow_oil_lamp(c, flame_mat)
		if c is MeshInstance3D:
			if str(c.name).contains("flame"):
				(c as MeshInstance3D).material_override = flame_mat
			elif str(c.name).contains("glass"):
				(c as MeshInstance3D).material_override = clear_glass


static func _place_gltf(path: String, parent: Node3D, node_name: String, pos: Vector3, rot: Vector3, sc: Vector3) -> void:
	var ps: PackedScene = _load_scene(path)
	if ps == null:
		return
	var n: Node3D = ps.instantiate() as Node3D
	n.name = node_name
	n.position = pos
	n.rotation = rot
	n.scale = sc
	if path.contains("Barrel_01") or path.contains("barrel_03") or path.contains("Wooden") or path.contains("wooden_bookshelf") or path.contains("wooden_crate") or path.contains("wooden_picnic") or path.contains("wooden_lantern") or path.contains("painted_wooden"):
		_darken_subtree(n, 0.54)
	if path.contains("vintage_oil_lamp"):
		_glow_oil_lamp(n, ForestMaterials.build_emissive_material(Color(1.0, 0.58, 0.16), 7.5))
	parent.add_child(n)


static func _darken_subtree(n: Node, factor: float) -> void:
	for c in n.get_children():
		_darken_subtree(c, factor)
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var src: Material = mi.get_active_material(s)
				if src != null:
					mi.set_surface_override_material(s, ForestMaterials.darken_material_for_night(src, factor, false))


static func _place_kenney(path: String, parent: Node3D, node_name: String, pos: Vector3, rot: Vector3, sc: Vector3, fallback_mat: Material) -> void:
	var ps: PackedScene = _load_scene(path)
	if ps == null:
		return
	var n: Node3D = ps.instantiate() as Node3D
	n.name = node_name
	n.position = pos
	n.rotation = rot
	n.scale = sc
	_apply_fallback_mat(n, fallback_mat)
	parent.add_child(n)


static func _place_kenney_mapped(path: String, parent: Node3D, node_name: String, pos: Vector3, rot: Vector3, sc: Vector3, mat_map: Dictionary) -> void:
	var ps: PackedScene = _load_scene(path)
	if ps == null:
		return
	var n: Node3D = ps.instantiate() as Node3D
	n.name = node_name
	n.position = pos
	n.rotation = rot
	n.scale = sc
	_apply_mapped_mat(n, mat_map)
	parent.add_child(n)


static func _apply_mapped_mat(n: Node, mat_map: Dictionary) -> void:
	for c in n.get_children():
		_apply_mapped_mat(c, mat_map)
		if c is MeshInstance3D:
			var mi: MeshInstance3D = c as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var sname: String = mi.mesh.surface_get_name(s)
					if mat_map.has(sname):
						mi.set_surface_override_material(s, mat_map[sname])


static func _apply_fallback_mat(n: Node, mat: Material) -> void:
	for c in n.get_children():
		_apply_fallback_mat(c, mat)
		if c is MeshInstance3D:
			var mi: MeshInstance3D = c as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					mi.set_surface_override_material(s, mat)


static func _place_chainlink_run(parent: Node3D, start_pos: Vector3, segments: int, yaw: float) -> void:
	var panel_mesh: ArrayMesh = ForestMaterials.extract_gltf_kit_mesh(PROPS_HD_BASE + "modular_chainlink_fence/modular_chainlink_fence.gltf", ["modular_chainlink_fence_double"], Vector3.ZERO, true, true, 0.0)
	if panel_mesh == null:
		return
	var holder := Node3D.new()
	holder.name = "ChainlinkPerimeter"
	holder.position = start_pos
	holder.rotation.y = yaw
	parent.add_child(holder)
	for i in range(segments):
		var mi := MeshInstance3D.new()
		mi.mesh = panel_mesh
		mi.position = Vector3(float(i) * 1.92, 0.0, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		holder.add_child(mi)


static func _place_floodlight_stand(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var holder := Node3D.new()
	holder.name = "YardFloodStand"
	holder.position = pos
	holder.rotation.y = yaw
	parent.add_child(holder)
	var stand_mesh: ArrayMesh = ForestMaterials.extract_gltf_kit_mesh(PROPS_BASE + "flood_lights/flood_lights.gltf", ["flood_lights_standing_double_c_*"], Vector3.ZERO, true, true, 0.0)
	if stand_mesh != null:
		var mi := MeshInstance3D.new()
		mi.mesh = stand_mesh
		holder.add_child(mi)
	var spot := SpotLight3D.new()
	spot.position = Vector3(0.0, 1.48, 0.08)
	spot.rotation_degrees = Vector3(14.0, 180.0, 0.0)
	spot.light_color = Color(0.95, 0.96, 1.0)
	spot.light_energy = 5.5
	spot.spot_range = 24.0
	spot.spot_angle = 46.0
	spot.shadow_enabled = false
	holder.add_child(spot)


static func _tag_interactable(parent: Node3D, pos: Vector3, size: Vector3, itype: String, ilabel: String, extra: Dictionary = {}) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.set_meta("interact_type", itype)
	sb.set_meta("interact_label", ilabel)
	for k in extra.keys():
		sb.set_meta(k, extra[k])
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


static func _make_box(size: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new(); bm.size = size
	var mi := MeshInstance3D.new(); mi.mesh = bm; mi.material_override = mat
	mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	return mi


static func _make_cyl(radius: float, height: float, mat: Material) -> MeshInstance3D:
	var cm := CylinderMesh.new(); cm.top_radius = radius; cm.bottom_radius = radius; cm.height = height; cm.radial_segments = 8
	var mi := MeshInstance3D.new(); mi.mesh = cm; mi.material_override = mat
	mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	return mi


static func _add_box_col(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := _make_box(size, mat)
	mi.position = pos
	parent.add_child(mi)
	_attach_box_col(parent, pos, size, Vector3.ZERO)


static func _attach_box_col(parent: Node3D, pos: Vector3, size: Vector3, rot: Vector3) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = size
	cs.shape = bs; cs.position = pos; cs.rotation = rot
	sb.add_child(cs)
	parent.add_child(sb)


static func _add_strut(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	var diff: Vector3 = b - a
	var length: float = diff.length()
	if length < 0.001:
		return
	var mi := _make_cyl(radius, length, mat)
	mi.position = (a + b) * 0.5
	var up: Vector3 = diff / length
	var ref: Vector3 = Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT
	var right: Vector3 = ref.cross(up).normalized()
	var fwd: Vector3 = right.cross(up).normalized()
	mi.transform.basis = Basis(right, up, fwd)
	parent.add_child(mi)


static func _add_catenary(parent: Node3D, a: Vector3, b: Vector3, sag: float, segments: int, mat: Material) -> void:
	var prev: Vector3 = a
	for i in range(1, segments + 1):
		var t: float = float(i) / float(segments)
		var p: Vector3 = a.lerp(b, t)
		p.y -= 4.0 * sag * t * (1.0 - t)
		_add_strut(parent, prev, p, 0.016, mat)
		prev = p


static func _pick_gear(pool: Array[String], seed_int: int) -> String:
	if pool.is_empty():
		return "storm_shell"
	return pool[abs(seed_int) % pool.size()]


static func _spawn_clothing_cache(parent: Node3D, pos: Vector3, pickup_id: String, gear_id: String, assets: CascadeAssetBank, rot_y: float = 0.35) -> void:
	var prop_path: String = PROPS_HD_BASE + "wooden_crate_01/wooden_crate_01.gltf"
	var p_scale: Vector3 = Vector3(0.58, 0.42, 0.48)
	if gear_id == "repair_kit":
		prop_path = PROPS_HD_BASE + "metal_toolbox/metal_toolbox.gltf"
		p_scale = Vector3(0.75, 0.75, 0.75)
	_place_gltf(prop_path, parent, "Gear_" + pickup_id, pos, Vector3(0.0, rot_y, 0.0), p_scale)
	var label_name: String = ItemRegistry.get_display_name(gear_id)
	var prompt_txt: String = "Take %s" % label_name
	if ItemRegistry.is_clothing(gear_id):
		var gs: Dictionary = ItemRegistry.get_gear_spec(gear_id)
		prompt_txt = "Take %s [%s]" % [label_name, String(gs.get("tier", "GEAR"))]
	_tag_interactable(parent, pos + Vector3(0.0, 0.24, 0.0), Vector3(0.75, 0.55, 0.75), "pickup", prompt_txt, {"pickup_id": pickup_id, "loot_kind": gear_id})


static func _place_hd_expedition_tent(parent: Node3D, node_name: String, pos: Vector3, rot_y: float, assets: CascadeAssetBank) -> void:
	## Realistic timber-pole & waxed-canvas A-frame expedition tent with guy-ropes and groundsheet.
	var tent := Node3D.new()
	tent.name = node_name
	tent.position = pos
	tent.rotation.y = rot_y
	parent.add_child(tent)

	var mat_tarp := ForestMaterials.build_canvas_material(Color(0.20, 0.25, 0.17), Vector2(2.4, 2.4))
	mat_tarp.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mat_pad := ForestMaterials.build_canvas_material(Color(0.14, 0.16, 0.15), Vector2(1.5, 1.5))
	var mat_rope := ForestMaterials.build_dark_metal_material(Color(0.46, 0.42, 0.34), 0.92, 0.0)

	# Groundsheet & rolled wool sleeping pad inside
	_add_box_col(tent, Vector3(0.0, 0.03, 0.0), Vector3(1.85, 0.06, 2.35), mat_pad)
	var bag := _make_box(Vector3(0.78, 0.14, 1.65), ForestMaterials.build_canvas_material(Color(0.28, 0.18, 0.13), Vector2(1.0, 1.0)))
	bag.position = Vector3(-0.32, 0.12, -0.1)
	tent.add_child(bag)

	# Ridge pole + crossed timber A-frame stakes front and rear
	var ridge := _make_cyl(0.038, 2.65, assets.mat_creosote)
	ridge.position = Vector3(0.0, 1.38, 0.0)
	ridge.rotation.x = PI * 0.5
	tent.add_child(ridge)
	for ez in [-1.18, 1.18]:
		_add_strut(tent, Vector3(-0.98, 0.0, ez), Vector3(0.06, 1.44, ez), 0.032, assets.mat_creosote)
		_add_strut(tent, Vector3(0.98, 0.0, ez), Vector3(-0.06, 1.44, ez), 0.032, assets.mat_creosote)

	# Tensioned A-frame canvas panels sloping inward (/ \) from stakes to ridgepole
	var side_w: float = 1.70
	var pitch_ang: float = atan2(1.38, 0.96)
	for sx in [-1.0, 1.0]:
		var flap := _make_box(Vector3(side_w, 0.03, 2.46), mat_tarp)
		flap.position = Vector3(sx * 0.48, 0.69, 0.0)
		flap.rotation.z = -sx * pitch_ang
		tent.add_child(flap)
		_attach_box_col(tent, flap.position, Vector3(side_w, 0.05, 2.46), flap.rotation)
		# Corner guy-lines & stakes
		for gz in [-0.95, 0.95]:
			_add_strut(tent, Vector3(sx * 0.96, 0.10, gz), Vector3(sx * 1.38, 0.0, gz), 0.008, mat_rope)
			var peg := _make_cyl(0.018, 0.24, assets.mat_dark_wood)
			peg.position = Vector3(sx * 1.38, 0.08, gz)
			peg.rotation.z = -sx * 0.28
			tent.add_child(peg)
	var rear_flap := _make_box(Vector3(1.10, 0.88, 0.03), mat_tarp)
	rear_flap.position = Vector3(0.0, 0.44, -1.16)
	tent.add_child(rear_flap)


static func _place_hd_log_pile(parent: Node3D, node_name: String, pos: Vector3, rot_y: float, assets: CascadeAssetBank) -> void:
	## Stacked forestry timber log pile built from photogrammetry bark trunks.
	var pile := Node3D.new()
	pile.name = node_name
	pile.position = pos
	pile.rotation.y = rot_y
	parent.add_child(pile)
	var offsets: Array[Vector3] = [
		Vector3(0.0, 0.04, -0.30), Vector3(0.02, 0.04, 0.0), Vector3(-0.02, 0.04, 0.30),
		Vector3(0.01, 0.26, -0.15), Vector3(-0.01, 0.26, 0.15),
		Vector3(0.0, 0.48, 0.0),
	]
	for idx in range(offsets.size()):
		_place_gltf(FOREST_BASE + "dead_tree_trunk/dead_tree_trunk.gltf", pile, "LogTrunk_%d" % idx, offsets[idx], Vector3(0.0, (0.04 if idx % 2 == 0 else -0.04) + PI * 0.5, 0.0), Vector3(0.68, 0.94, 0.94))
	for sx in [-0.48, 0.48]:
		for sz in [-0.62, 0.62]:
			var stake := _make_cyl(0.038, 0.78, assets.mat_rusted_iron)
			stake.position = Vector3(sx, 0.39, sz)
			pile.add_child(stake)
	_attach_box_col(pile, Vector3(0.0, 0.36, 0.0), Vector3(1.05, 0.75, 2.05), Vector3.ZERO)


static func _place_hd_rail_track(parent: Node3D, node_name: String, pos: Vector3, length_m: float, rot_y: float, assets: CascadeAssetBank) -> void:
	## Heavy weathered creosote sleeper & steel I-rail spur track replacing toy Kenney rail segments.
	var trk := Node3D.new()
	trk.name = node_name
	trk.position = pos
	trk.rotation.y = rot_y
	parent.add_child(trk)
	var bed := _make_box(Vector3(2.8, 0.10, length_m), assets.mat_concrete)
	bed.position = Vector3(0.0, 0.04, 0.0)
	trk.add_child(bed)
	var n_ties := int(maxf(4.0, length_m / 0.65))
	for i in range(n_ties):
		var tz: float = -length_m * 0.5 + (float(i) + 0.5) * (length_m / float(n_ties))
		var tie := _make_box(Vector3(2.45, 0.13, 0.24), assets.mat_creosote)
		tie.position = Vector3(0.0, 0.12, tz)
		trk.add_child(tie)
	for rx in [-0.72, 0.72]:
		var rail_web := _make_box(Vector3(0.08, 0.16, length_m), assets.mat_rusted_iron)
		rail_web.position = Vector3(rx, 0.24, 0.0)
		trk.add_child(rail_web)
		var rail_head := _make_box(Vector3(0.11, 0.05, length_m), assets.mat_rusted_iron)
		rail_head.position = Vector3(rx, 0.31, 0.0)
		trk.add_child(rail_head)


static func _place_hd_logging_flatcar(parent: Node3D, node_name: String, pos: Vector3, rot: Vector3, assets: CascadeAssetBank) -> void:
	## Heavy weathered industrial steel rail flatcar loaded with strapped photogrammetry timber logs.
	var car := Node3D.new()
	car.name = node_name
	car.position = pos
	car.rotation = rot
	parent.add_child(car)
	for bz in [-2.2, 2.2]:
		var bogie := _make_box(Vector3(1.85, 0.32, 1.35), assets.mat_rusted_iron)
		bogie.position = Vector3(0.0, 0.32, bz)
		car.add_child(bogie)
		for wx in [-0.74, 0.74]:
			for az in [-0.42, 0.42]:
				var wh := _make_cyl(0.28, 0.10, assets.mat_rusted_iron)
				wh.position = Vector3(wx, 0.28, bz + az)
				wh.rotation.z = PI * 0.5
				car.add_child(wh)
	_add_box_col(car, Vector3(0.0, 0.62, 0.0), Vector3(2.45, 0.28, 6.8), assets.mat_rusted_iron)
	var deck := _make_box(Vector3(2.38, 0.10, 6.65), assets.mat_creosote)
	deck.position = Vector3(0.0, 0.80, 0.0)
	car.add_child(deck)
	for sx in [-1.14, 1.14]:
		for sz in [-2.8, -1.0, 1.0, 2.8]:
			var st := _make_box(Vector3(0.10, 1.45, 0.10), assets.mat_rusted_iron)
			st.position = Vector3(sx, 1.48, sz)
			car.add_child(st)
	_place_hd_log_pile(car, "FlatcarTimberLoad", Vector3(0.0, 0.86, -1.6), 0.0, assets)
	_place_hd_log_pile(car, "FlatcarTimberLoadB", Vector3(0.0, 0.86, 1.6), 0.04, assets)
	_attach_box_col(car, Vector3(0.0, 1.25, 0.0), Vector3(2.5, 1.8, 6.8), Vector3.ZERO)


static func _place_hd_freight_boxcar(parent: Node3D, node_name: String, pos: Vector3, rot: Vector3, assets: CascadeAssetBank) -> void:
	## Detailed Cascade Railway weathered oxide-red & steel boxcar with ladders, ribs, sliding doors & couplers.
	var box := Node3D.new()
	box.name = node_name
	box.position = pos
	box.rotation = rot
	parent.add_child(box)
	var mat_boxcar := ForestMaterials.build_corrugated_iron_material(Color(0.32, 0.14, 0.12), Vector2(3.0, 1.5), true)
	for bz in [-2.3, 2.3]:
		var bogie := _make_box(Vector3(1.85, 0.34, 1.4), assets.mat_rusted_iron)
		bogie.position = Vector3(0.0, 0.32, bz)
		box.add_child(bogie)
		for wx in [-0.74, 0.74]:
			for az in [-0.42, 0.42]:
				var wh := _make_cyl(0.28, 0.10, assets.mat_rusted_iron)
				wh.position = Vector3(wx, 0.28, bz + az)
				wh.rotation.z = PI * 0.5
				box.add_child(wh)
	for cz in [-3.75, 3.75]:
		var coupler := _make_box(Vector3(0.28, 0.20, 0.45), assets.mat_rusted_iron)
		coupler.position = Vector3(0.0, 0.62, cz)
		box.add_child(coupler)
	_add_box_col(box, Vector3(0.0, 0.62, 0.0), Vector3(2.68, 0.30, 7.2), assets.mat_rusted_iron)
	_add_box_col(box, Vector3(0.0, 1.88, 0.0), Vector3(2.56, 2.25, 6.9), mat_boxcar)
	# Pitched corrugated roof peak & running board walk
	var roof_l := _make_box(Vector3(1.42, 0.10, 7.08), assets.mat_rusted_iron)
	roof_l.position = Vector3(-0.68, 3.06, 0.0); roof_l.rotation.z = 0.14; box.add_child(roof_l)
	var roof_r := _make_box(Vector3(1.42, 0.10, 7.08), assets.mat_rusted_iron)
	roof_r.position = Vector3(0.68, 3.06, 0.0); roof_r.rotation.z = -0.14; box.add_child(roof_r)
	var catwalk := _make_box(Vector3(0.42, 0.05, 7.12), assets.mat_creosote)
	catwalk.position = Vector3(0.0, 3.19, 0.0); box.add_child(catwalk)
	for rx in [-1.29, 1.29]:
		var top_rail := _make_box(Vector3(0.10, 0.10, 6.95), assets.mat_rusted_iron)
		top_rail.position = Vector3(rx, 2.98, 0.0); box.add_child(top_rail)
		for rz in [-3.4, -2.1, -0.9, 0.9, 2.1, 3.4]:
			var rib := _make_box(Vector3(0.08, 2.32, 0.12), assets.mat_rusted_iron)
			rib.position = Vector3(rx, 1.88, rz); box.add_child(rib)
	for sx in [-1.32, 1.32]:
		var door := _make_box(Vector3(0.08, 2.02, 1.75), assets.mat_creosote)
		door.position = Vector3(sx, 1.78, 0.0); box.add_child(door)
		var d_track := _make_box(Vector3(0.12, 0.07, 3.2), assets.mat_rusted_iron)
		d_track.position = Vector3(sx, 2.82, 0.0); box.add_child(d_track)
	# End steel ladder rungs
	for lx in [-0.72, -0.32]:
		var stile := _make_box(Vector3(0.04, 2.55, 0.04), assets.mat_rusted_iron)
		stile.position = Vector3(lx, 1.90, 3.52); box.add_child(stile)
	for ry_i in range(6):
		var rung := _make_box(Vector3(0.42, 0.035, 0.035), assets.mat_rusted_iron)
		rung.position = Vector3(-0.52, 0.85 + float(ry_i) * 0.38, 3.53); box.add_child(rung)


static func _place_hd_trail_sign(parent: Node3D, node_name: String, pos: Vector3, rot_y: float, assets: CascadeAssetBank) -> void:
	## Weathered USFS timber signpost with angled steel/wood placard.
	var sign_root := Node3D.new()
	sign_root.name = node_name
	sign_root.position = pos
	sign_root.rotation.y = rot_y
	parent.add_child(sign_root)
	var post := _make_box(Vector3(0.13, 1.85, 0.13), assets.mat_creosote)
	post.position = Vector3(0.0, 0.92, 0.0)
	sign_root.add_child(post)
	var board := _make_box(Vector3(0.92, 0.46, 0.05), assets.mat_plank)
	board.position = Vector3(0.0, 1.56, 0.09)
	sign_root.add_child(board)
	var strip := _make_box(Vector3(0.84, 0.10, 0.015), ForestMaterials.build_dark_metal_material(Color(0.68, 0.24, 0.14), 0.75, 0.1))
	strip.position = Vector3(0.0, 1.66, 0.12)
	sign_root.add_child(strip)
	_attach_box_col(sign_root, Vector3(0.0, 0.95, 0.0), Vector3(0.95, 1.9, 0.28), Vector3.ZERO)


static func _place_hd_highway_guardrail(root: Node3D, assets: CascadeAssetBank) -> void:
	## Rural Cascade Mountain highway creosote post & galvanized steel W-beam guardrail with crash gap on right ditch.
	var mat_steel := ForestMaterials.build_dark_metal_material(Color(0.46, 0.48, 0.50), 0.45, 0.85)
	var mat_refl := ForestMaterials.build_emissive_material(Color(1.0, 0.62, 0.12), 1.8)
	# Left shoulder unbroken rail (-5.4m)
	for zi in range(-5, 6):
		var gz: float = float(zi) * 2.5
		var post := _make_box(Vector3(0.15, 0.88, 0.15), assets.mat_creosote)
		post.position = Vector3(-5.42, 0.42, gz)
		root.add_child(post)
		if zi % 2 == 0:
			var refl := _make_box(Vector3(0.04, 0.09, 0.05), mat_refl)
			refl.position = Vector3(-5.33, 0.70, gz)
			root.add_child(refl)
	var rail_l := _make_box(Vector3(0.09, 0.26, 26.5), mat_steel)
	rail_l.position = Vector3(-5.30, 0.62, 0.0)
	root.add_child(rail_l)
	_attach_box_col(root, Vector3(-5.35, 0.45, 0.0), Vector3(0.35, 0.90, 26.5), Vector3.ZERO)

	# Right shoulder (+5.4m): intact north/south spans with twisted bent gap around van impact (z in -2.6..+2.6)
	for side_z in [[-12.5, 4], [5.0, 4]]:
		var start_z: float = float(side_z[0])
		var n_posts: int = int(side_z[1])
		for k in range(n_posts):
			var gz: float = start_z + float(k) * 2.5
			var post := _make_box(Vector3(0.15, 0.88, 0.15), assets.mat_creosote)
			post.position = Vector3(5.42, 0.42, gz)
			root.add_child(post)
			if k % 2 == 0:
				var refl := _make_box(Vector3(0.04, 0.09, 0.05), mat_refl)
				refl.position = Vector3(5.33, 0.70, gz)
				root.add_child(refl)
	var rail_r_n := _make_box(Vector3(0.09, 0.26, 8.2), mat_steel)
	rail_r_n.position = Vector3(5.30, 0.62, -8.8)
	root.add_child(rail_r_n)
	var rail_r_s := _make_box(Vector3(0.09, 0.26, 8.2), mat_steel)
	rail_r_s.position = Vector3(5.30, 0.62, 8.8)
	root.add_child(rail_r_s)
	# Snapped & twisted steel rail section hinged cleanly at south rail end (5.30, 0.62, 4.70) into right ditch
	var snapped_post := _make_box(Vector3(0.15, 0.58, 0.15), assets.mat_creosote)
	snapped_post.position = Vector3(5.40, 0.24, 4.55)
	snapped_post.rotation = Vector3(-0.16, 0.08, -0.22)
	root.add_child(snapped_post)
	var bent := _make_box(Vector3(0.09, 0.26, 4.4), mat_steel)
	bent.position = Vector3(5.90, 0.36, 2.58)
	bent.rotation = Vector3(-0.115, -0.28, -0.14)
	root.add_child(bent)
	_attach_box_col(root, Vector3(5.35, 0.45, -8.8), Vector3(0.35, 0.90, 8.2), Vector3.ZERO)
	_attach_box_col(root, Vector3(5.35, 0.45, 8.8), Vector3(0.35, 0.90, 8.2), Vector3.ZERO)


static func _dress_highway_shoulders(root: Node3D, seed_val: int) -> void:
	## Soften highway asphalt verges beyond guardrails with natural PNW ferns, grasses, shrubs & mossy stones.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var flora: Array[String] = [
		FOREST_BASE + "fern_02/fern_02.gltf",
		FOREST_BASE + "grass_medium_01/grass_medium_01.gltf",
		FOREST_BASE + "grass_medium_02/grass_medium_02.gltf",
		FOREST_BASE + "shrub_01/shrub_01.gltf",
		FOREST_BASE + "shrub_03/shrub_03.gltf",
		FOREST_BASE + "bark_debris_01/bark_debris_01.gltf",
		FOREST_BASE + "moss_01/moss_01.gltf",
	]
	for i in range(44):
		var sx: float = -1.0 if (i % 2 == 0) else 1.0
		var px: float = sx * rng.randf_range(6.1, 13.5)
		var pz: float = rng.randf_range(-16.0, 16.0)
		var path: String = flora[rng.randi_range(0, flora.size() - 1)]
		var sc: float = rng.randf_range(0.85, 1.55)
		_place_gltf(path, root, "HwyFlora_%d" % i, Vector3(px, -0.04, pz), Vector3(0.0, rng.randf_range(0.0, TAU), 0.0), Vector3.ONE * sc)


static func _dress_clearing_perimeter(root: Node3D, inner_r: float, outer_r: float, count: int, seed_val: int, keep_front_path: bool) -> void:
	## Organic undergrowth ring (ferns, tall grass, moss, bark litter, shrubs) feathering clearing into forest floor.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var flora: Array[String] = [
		FOREST_BASE + "fern_02/fern_02.gltf",
		FOREST_BASE + "grass_medium_01/grass_medium_01.gltf",
		FOREST_BASE + "grass_medium_02/grass_medium_02.gltf",
		FOREST_BASE + "shrub_01/shrub_01.gltf",
		FOREST_BASE + "shrub_03/shrub_03.gltf",
		FOREST_BASE + "moss_01/moss_01.gltf",
		FOREST_BASE + "bark_debris_01/bark_debris_01.gltf",
	]
	for i in range(count):
		var ang: float = rng.randf_range(0.0, TAU)
		var r: float = rng.randf_range(inner_r, outer_r)
		var px: float = cos(ang) * r
		var pz: float = sin(ang) * r
		if keep_front_path and absf(px) < 2.2 and pz > 1.8 and pz < 9.5:
			continue
		var path: String = flora[rng.randi_range(0, flora.size() - 1)]
		var sc: float = rng.randf_range(0.85, 1.55)
		_place_gltf(path, root, "PermFlora_%d" % i, Vector3(px, -0.05, pz), Vector3(0.0, rng.randf_range(0.0, TAU), 0.0), Vector3.ONE * sc)


static func _local_ground_y(site: Dictionary, anchor_world: Vector3, sampler: TerrainSampler, local_xz: Vector2) -> float:
	var yaw: float = float(site.get("yaw", 0.0))
	var w_off: Vector3 = Basis(Vector3.UP, yaw) * Vector3(local_xz.x, 0.0, local_xz.y)
	var wx: float = float(site["pos"].x) + w_off.x
	var wz: float = float(site["pos"].z) + w_off.z
	return sampler.get_height(wx, wz) - anchor_world.y


static func _build_storytelling_vignettes(root: Node3D, site: Dictionary, anchor_world: Vector3, sampler: TerrainSampler, _assets: CascadeAssetBank) -> void:
	var sid: int = int(site.get("id", -1))
	var kind: int = int(site.get("kind", -1))
	var sub: String = String(site.get("subtype", ""))

	# 1. Authored Field Note / Clipboard / Binder linked cleanly to StoryLoreRegistry (radial Act I/II/III tiering)
	var crash_p: Vector3 = sampler.blueprint.crash_site_pos if sampler != null and sampler.blueprint != null else Vector3.ZERO
	var doc: Dictionary = StoryLoreRegistry.get_document_for_site(site, crash_p)
	if not doc.is_empty():
		var note_parent: Node3D = root
		var note_pos: Vector3 = Vector3.ZERO
		var use_binder: bool = (sid % 2 == 0)
		var spawn_prop: bool = true

		match kind:
			WorldBlueprint.StructureKind.CRASH_SITE:
				note_pos = Vector3(4.0, 0.06, -2.5)
				spawn_prop = false # Attaches cleanly onto existing CrashRouteLog clipboard
			WorldBlueprint.StructureKind.RANGER_OUTPOST:
				var cab := root.get_node_or_null("OutpostMainCabin") as Node3D
				if cab != null:
					note_parent = cab
					note_pos = Vector3(1.05, 0.80, -0.24)
					spawn_prop = false # Attaches cleanly onto existing OutpostLogClipboard
			WorldBlueprint.StructureKind.RELAY_TOWER:
				var shack := _find_direct_child_containing(root, "RelayGenerator")
				if shack != null:
					note_parent = shack
					note_pos = Vector3(0.76, 0.78, 0.28)
			WorldBlueprint.StructureKind.SAFE_HOUSE:
				var deck := root.get_node_or_null("DeckFloor") as Node3D
				if deck != null:
					note_parent = deck
					note_pos = Vector3(1.12, 0.765, -0.18)
			WorldBlueprint.StructureKind.FINALE_CACHE:
				note_pos = Vector3(0.25, 0.948, -0.82)
			WorldBlueprint.StructureKind.QUARANTINE_GATE:
				var booth := root.get_node_or_null("GateGuardBooth") as Node3D
				if booth != null:
					note_parent = booth
					_place_gltf(PROPS_HD_BASE + "wooden_crate_01/wooden_crate_01.gltf", booth, "BoothNoteCrate", Vector3(0.55, 0.10, -0.45), Vector3(0.0, 0.3, 0.0), Vector3(0.55, 0.45, 0.45))
					note_pos = Vector3(0.55, 0.56, -0.45)
			WorldBlueprint.StructureKind.CAMPSITE_OR_DECOY:
				note_pos = Vector3(-0.18, 0.725, -2.55)
			WorldBlueprint.StructureKind.INDUSTRIAL_HUB:
				_place_gltf(PROPS_HD_BASE + "wooden_crate_01/wooden_crate_01.gltf", root, "SiteNoteCrate_%d" % sid, Vector3(1.25, 0.15, 1.65), Vector3(0.0, 0.45, 0.0), Vector3(0.52, 0.38, 0.44))
				note_pos = Vector3(1.25, 0.54, 1.65)
			WorldBlueprint.StructureKind.FORESTRY_WORKSITE:
				var gy_fw: float = _local_ground_y(site, anchor_world, sampler, Vector2(2.15, 2.55))
				_place_gltf(PROPS_HD_BASE + "wooden_crate_01/wooden_crate_01.gltf", root, "SiteNoteCrate_%d" % sid, Vector3(2.15, gy_fw, 2.55), Vector3(0.0, 0.35, 0.0), Vector3(0.52, 0.38, 0.44))
				note_pos = Vector3(2.15, gy_fw + 0.39, 2.55)
			_:
				var lx: float = -0.85 if kind == WorldBlueprint.StructureKind.TUNNEL_PORTAL else 1.25
				var lz: float = 1.95 if kind == WorldBlueprint.StructureKind.TUNNEL_PORTAL else 1.65
				var gy: float = _local_ground_y(site, anchor_world, sampler, Vector2(lx, lz))
				if kind == WorldBlueprint.StructureKind.TUNNEL_PORTAL:
					gy = maxf(0.05, gy)
				_place_gltf(PROPS_HD_BASE + "wooden_crate_01/wooden_crate_01.gltf", root, "SiteNoteCrate_%d" % sid, Vector3(lx, gy, lz), Vector3(0.0, 0.45, 0.0), Vector3(0.52, 0.38, 0.44))
				note_pos = Vector3(lx, gy + 0.39, lz)

		if spawn_prop:
			var model_rel: String = "binder_notebook/binder_notebook.gltf" if use_binder else "clipboard/clipboard.gltf"
			_place_gltf(PROPS_HD_BASE + model_rel, note_parent, "LoreNoteProp_%d" % sid, note_pos, Vector3(0.0, 0.38, 0.0), Vector3.ONE * 1.15)
		_tag_interactable(note_parent, note_pos + Vector3(0.0, 0.08, 0.0), Vector3(0.58, 0.42, 0.58), "field_note", "Read " + String(doc.get("medium", "Field Note")), {
			"clue_key": String(doc["clue_key"]),
			"doc_id": String(doc["doc_id"]),
			"site_id": sid,
		})

	# 2. Sparingly composed CC0 Posed Bodies + Damaged Gear
	var bv: Dictionary = StoryLoreRegistry.get_body_vignette_for_site(site)
	if not bv.is_empty():
		var body_parent: Node3D = root
		var body_pos: Vector3 = Vector3.ZERO
		var body_yaw: float = 0.0
		match kind:
			WorldBlueprint.StructureKind.RANGER_OUTPOST:
				var cab := root.get_node_or_null("OutpostMainCabin") as Node3D
				if cab != null:
					body_parent = cab
					body_pos = Vector3(1.05, 0.12, 0.14)
					body_yaw = PI # slumped facing desk (-Z)
					_place_gltf(PROPS_HD_BASE + "vintage_flashlight/vintage_flashlight.gltf", cab, "FallenTorch_%d" % sid, Vector3(0.62, 0.12, 0.25), Vector3(0.0, 0.85, PI * 0.5), Vector3.ONE)
			WorldBlueprint.StructureKind.RELAY_TOWER:
				var gy := _local_ground_y(site, anchor_world, sampler, Vector2(-1.95, -4.25))
				body_pos = Vector3(-1.95, gy, -4.25)
				body_yaw = 0.15
				_place_gltf(PROPS_HD_BASE + "adjustable_wrench/adjustable_wrench.gltf", root, "LinemanWrench_%d" % sid, Vector3(-1.55, gy + 0.04, -3.95), Vector3(0.0, 0.5, 0.0), Vector3.ONE)
			WorldBlueprint.StructureKind.ABANDONED_VEHICLE:
				var v_off := Vector2(-1.55, 2.35) if sub == "forestry_pickup" else Vector2(-1.65, 0.45)
				var gy := _local_ground_y(site, anchor_world, sampler, v_off)
				body_pos = Vector3(v_off.x, gy, v_off.y)
				body_yaw = -1.2
				_place_gltf(PROPS_HD_BASE + "vintage_flashlight/vintage_flashlight.gltf", root, "DriverTorch_%d" % sid, Vector3(v_off.x - 0.35, gy + 0.03, v_off.y + 0.30), Vector3(0.0, 0.4, PI * 0.5), Vector3.ONE)
			WorldBlueprint.StructureKind.SAFE_HOUSE:
				var gy := _local_ground_y(site, anchor_world, sampler, Vector2(2.35, 3.85))
				body_pos = Vector3(2.35, gy, 3.85)
				body_yaw = 0.25
			WorldBlueprint.StructureKind.FORESTRY_WORKSITE:
				var gy := _local_ground_y(site, anchor_world, sampler, Vector2(-1.55, 1.35))
				body_pos = Vector3(-1.55, gy, 1.35)
				body_yaw = 0.85
				_place_gltf(PROPS_HD_BASE + "clipboard/clipboard.gltf", root, "SurveyorClip_%d" % sid, Vector3(-1.25, gy + 0.03, 1.05), Vector3(0.0, 0.45, 0.0), Vector3.ONE)
			WorldBlueprint.StructureKind.TUNNEL_PORTAL:
				var gy := maxf(0.05, _local_ground_y(site, anchor_world, sampler, Vector2(-2.0, 3.35)))
				body_pos = Vector3(-2.0, gy, 3.35)
				body_yaw = -0.35
				_place_gltf(PROPS_HD_BASE + "vintage_flashlight/vintage_flashlight.gltf", root, "SurveyorTorch_%d" % sid, Vector3(-1.62, gy + 0.03, 3.05), Vector3(0.0, 1.1, PI * 0.5), Vector3.ONE)
			_:
				var gy := _local_ground_y(site, anchor_world, sampler, Vector2(1.75, 2.35))
				body_pos = Vector3(1.75, gy, 2.35)
				body_yaw = 2.45 # facing away into dark timber
				_place_gltf(PROPS_HD_BASE + "seadogs_compass/seadogs_compass.gltf", root, "SmashedCompass_%d" % sid, Vector3(1.45, gy + 0.03, 2.05), Vector3(0.18, 1.2, 0.0), Vector3.ONE * 1.2)
		_spawn_posed_body_vignette(body_parent, body_pos, body_yaw, bv, sid)


static func _find_direct_child_containing(root: Node3D, grand_name: String) -> Node3D:
	for ch in root.get_children():
		if ch is Node3D and ch.get_node_or_null(grand_name) != null:
			return ch as Node3D
	return null


static func _spawn_posed_body_vignette(parent: Node3D, pos: Vector3, yaw_rad: float, bv: Dictionary, sid: int) -> void:
	var body_ps: PackedScene = _load_scene("res://assets/characters/base_body_anim.glb")
	if body_ps == null:
		return
	var holder := Node3D.new()
	holder.name = "FallenBody_%s_%d" % [String(bv["id"]), sid]
	holder.position = pos
	holder.rotation.y = yaw_rad
	parent.add_child(holder)

	var inst: Node3D = body_ps.instantiate() as Node3D
	inst.rotation.y = PI
	holder.add_child(inst)

	# Sample natural relaxed human 'idle' stance first so arms hang beside ribs, then remove AnimationPlayer
	for ap_node in inst.find_children("*", "AnimationPlayer", true, false):
		var ap := ap_node as AnimationPlayer
		if ap.has_animation("idle"):
			ap.play("idle")
			ap.seek(0.1, true)
			ap.stop(true)
		else:
			ap.stop(true)
		ap.free()

	var skel_arr := inst.find_children("*", "Skeleton3D", true, false)
	if not skel_arr.is_empty():
		var skel := skel_arr[0] as Skeleton3D
		for pf in ["clothing_shirt.glb", "clothing_jeans.glb", "clothing_boots.glb", "clothing_jacket.glb", "hair_short04.glb"]:
			var cps: PackedScene = _load_scene("res://assets/characters/" + pf)
			if cps == null:
				continue
			var ci := cps.instantiate()
			for mi in ci.find_children("*", "MeshInstance3D", true, false):
				var dup := (mi as MeshInstance3D).duplicate() as MeshInstance3D
				dup.skin = (mi as MeshInstance3D).skin
				dup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				skel.add_child(dup)
				dup.skeleton = NodePath("..")
			ci.free()

		# Weather-worn frost/olive outfit palette per role
		var outfit: String = String(bv.get("outfit", "camper"))
		var coat_col := Color(0.20, 0.25, 0.19) if outfit == "ranger" else (Color(0.42, 0.34, 0.16) if outfit == "lineman" else (Color(0.26, 0.30, 0.35) if outfit == "soils" else Color(0.32, 0.20, 0.18)))
		for mi_node in skel.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_node as MeshInstance3D
			if mi.mesh == null:
				continue
			for s in range(mi.mesh.get_surface_count()):
				var src := mi.get_active_material(s)
				if not (src is StandardMaterial3D):
					continue
				var mat := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
				var mn := String(mi.name)
				if mn == "Cloth_jacket":
					mat.albedo_color = coat_col; mat.roughness = 0.72
				elif mn == "Cloth_jeans":
					mat.albedo_color = Color(0.18, 0.21, 0.26); mat.roughness = 0.85
				elif mn == "Cloth_boots":
					mat.albedo_color = Color(0.14, 0.11, 0.09); mat.roughness = 0.65
				elif String(mat.resource_name).begins_with("Skin"):
					mat.albedo_color = Color(0.62, 0.59, 0.56); mat.roughness = 0.78
				mi.set_surface_override_material(s, mat)

		_pose_corpse_skeleton(inst, skel, String(bv.get("pose", "collapsed_wall")))

	_tag_interactable(holder, Vector3(0.0, 0.45, 0.0), Vector3(0.95, 0.95, 0.95), "body_inspect", String(bv.get("tag", "Inspect Body")), {
		"pickup_id": String(bv["pickup_id"]),
		"loot_kind": String(bv["loot"]),
		"obs_text": String(bv["obs"]),
		"body_title": String(bv["tag"]).to_upper(),
	})


static func _pose_corpse_skeleton(inst: Node3D, skel: Skeleton3D, pose_kind: String) -> void:
	var add_delta := func(bname: String, axis: Vector3, deg: float) -> void:
		var bi := skel.find_bone(bname)
		if bi >= 0:
			var cur := skel.get_bone_pose_rotation(bi)
			skel.set_bone_pose_rotation(bi, cur * Quaternion(axis.normalized(), deg_to_rad(deg)))

	match pose_kind:
		"seated_slump":
			inst.position.y = -0.36
			add_delta.call("thigh_l", Vector3.LEFT, 78.0)
			add_delta.call("thigh_r", Vector3.LEFT, 78.0)
			add_delta.call("calf_l", Vector3.RIGHT, 74.0)
			add_delta.call("calf_r", Vector3.RIGHT, 74.0)
			add_delta.call("spine_01", Vector3.LEFT, 26.0)
			add_delta.call("spine_02", Vector3.LEFT, 18.0)
			add_delta.call("head", Vector3.LEFT, 30.0)
			add_delta.call("upperarm_l", Vector3.LEFT, 28.0)
			add_delta.call("upperarm_r", Vector3.LEFT, 34.0)
			add_delta.call("lowerarm_l", Vector3.LEFT, 35.0)
			add_delta.call("lowerarm_r", Vector3.LEFT, 42.0)
		"curled_ground":
			inst.position.y = 0.16
			inst.rotation.z = deg_to_rad(86.0)
			add_delta.call("thigh_l", Vector3.LEFT, 70.0)
			add_delta.call("thigh_r", Vector3.LEFT, 62.0)
			add_delta.call("calf_l", Vector3.RIGHT, 88.0)
			add_delta.call("calf_r", Vector3.RIGHT, 82.0)
			add_delta.call("spine_01", Vector3.LEFT, 22.0)
			add_delta.call("head", Vector3.LEFT, 24.0)
			add_delta.call("upperarm_l", Vector3.LEFT, 38.0)
			add_delta.call("upperarm_r", Vector3.LEFT, 30.0)
			add_delta.call("lowerarm_l", Vector3.LEFT, 58.0)
			add_delta.call("lowerarm_r", Vector3.LEFT, 48.0)
		_:
			# collapsed_wall (hips flush on ground, back slumped, legs outstretched forward)
			inst.position.y = -0.72
			add_delta.call("thigh_l", Vector3.LEFT, 82.0)
			add_delta.call("thigh_r", Vector3.LEFT, 78.0)
			add_delta.call("calf_l", Vector3.RIGHT, 14.0)
			add_delta.call("calf_r", Vector3.RIGHT, 22.0)
			add_delta.call("spine_01", Vector3.RIGHT, 14.0)
			add_delta.call("spine_03", Vector3.LEFT, 16.0)
			add_delta.call("head", Vector3.LEFT, 28.0)
			add_delta.call("head", Vector3.FORWARD, 18.0)
			add_delta.call("upperarm_l", Vector3.LEFT, 16.0)
			add_delta.call("upperarm_r", Vector3.LEFT, 18.0)
			add_delta.call("lowerarm_l", Vector3.LEFT, 22.0)
			add_delta.call("lowerarm_r", Vector3.LEFT, 18.0)
	skel.force_update_all_bone_transforms()


