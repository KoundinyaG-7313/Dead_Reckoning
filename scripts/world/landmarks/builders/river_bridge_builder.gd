class_name RiverBridgeBuilder
extends RefCounted

# Builds highway, rail spur, and logging trail river bridges with sloped bank approaches and abutments.


static func build(root: Node3D, site: Dictionary, sampler: TerrainSampler, assets: CascadeAssetBank, swaying: Array, flickers: Array) -> Vector3:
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

	LandmarkCollision.add_box_col(root, Vector3(0.0, -0.14, 0.0), Vector3(br_w, 0.28, br_l), mat_deck)

	for beam_x in [-br_w * 0.40, 0.0, br_w * 0.40]:
		var beam := LandmarkGeometry.make_box(Vector3(0.28, 0.36, br_l + 0.4), assets.mat_creosote)
		beam.position = Vector3(beam_x, -0.44, 0.0)
		root.add_child(beam)

	for end_val in [-1.0, 1.0]:
		var end_s: float = float(end_val)
		var bank_p: Vector2 = Vector2(px, pz) + dir * (end_s * (br_l * 0.5 + RAMP_RUN))
		var bank_h: float = sampler.get_height(bank_p.x, bank_p.y) - 0.04
		var local_tip_y: float = bank_h - deck_y
		var ramp_len: float = sqrt(RAMP_RUN * RAMP_RUN + local_tip_y * local_tip_y)
		var slope_pitch: float = atan2(local_tip_y, RAMP_RUN) * (-end_s)
		var r_pos := Vector3(0.0, local_tip_y * 0.5 - 0.14, end_s * (br_l * 0.5 + RAMP_RUN * 0.5))
		var ramp := LandmarkGeometry.make_box(Vector3(br_w, 0.26, ramp_len + 0.35), mat_deck)
		ramp.position = r_pos
		ramp.rotation.x = slope_pitch
		root.add_child(ramp)
		LandmarkCollision.attach_box_col(root, r_pos, Vector3(br_w, 0.28, ramp_len + 0.35), Vector3(slope_pitch, 0.0, 0.0))

	for side_x in [-br_w * 0.5 + 0.16, br_w * 0.5 - 0.16]:
		var top_r := LandmarkGeometry.make_box(Vector3(0.14, 0.12, br_l), mat_rail)
		top_r.position = Vector3(side_x, 0.96, 0.0)
		root.add_child(top_r)
		var mid_r := LandmarkGeometry.make_box(Vector3(0.10, 0.08, br_l), mat_rail)
		mid_r.position = Vector3(side_x, 0.50, 0.0)
		root.add_child(mid_r)
		var curb := LandmarkGeometry.make_box(Vector3(0.22, 0.18, br_l + 0.2), assets.mat_creosote)
		curb.position = Vector3(side_x, 0.09, 0.0)
		root.add_child(curb)
		LandmarkCollision.attach_box_col(root, Vector3(side_x, 0.52, 0.0), Vector3(0.24, 1.05, br_l), Vector3.ZERO)

		var step_z: float = br_l * 0.35
		for pz_off in [-step_z, 0.0, step_z]:
			var post := LandmarkGeometry.make_box(Vector3(0.16, 1.05, 0.16), mat_rail)
			post.position = Vector3(side_x, 0.52, pz_off)
			root.add_child(post)
			var pier := LandmarkGeometry.make_cyl(0.22, 5.5, assets.mat_creosote)
			pier.position = Vector3(side_x, -2.9, pz_off)
			root.add_child(pier)
			LandmarkCollision.attach_box_col(root, pier.position, Vector3(0.46, 5.5, 0.46), Vector3.ZERO)

	if rkind == WorldBlueprint.RouteKind.RAIL_SPUR:
		for rx in [-0.72, 0.72]:
			var rail := LandmarkGeometry.make_box(Vector3(0.10, 0.14, br_l + 6.0), assets.mat_rusted_iron)
			rail.position = Vector3(rx, 0.07, 0.0)
			root.add_child(rail)

	var lpost := LandmarkGeometry.make_cyl(0.07, 2.5, assets.mat_creosote)
	lpost.position = Vector3(-br_w * 0.5 + 0.16, 1.25, br_l * 0.35)
	root.add_child(lpost)
	LandmarkCollision.attach_box_col(root, lpost.position, Vector3(0.18, 2.5, 0.18), Vector3.ZERO)
	var larm := LandmarkGeometry.make_box(Vector3(0.55, 0.09, 0.09), assets.mat_dark_wood)
	larm.position = Vector3(-br_w * 0.5 + 0.40, 2.42, br_l * 0.35)
	root.add_child(larm)
	EnvironmentalDressing.attach_swaying_lantern(root, Vector3(-br_w * 0.5 + 0.62, 2.38, br_l * 0.35), assets, swaying, flickers, Color(1.0, 0.62, 0.24), 4.2)

	for end_s in [-1.0, 1.0]:
		var ab_pos := Vector3(0.0, -1.15, float(end_s) * (br_l * 0.5 + 0.5))
		LandmarkCollision.add_box_col(root, ab_pos, Vector3(br_w + 1.4, 2.2, 1.6), assets.mat_concrete)
		AssetPlacement.place_gltf(AssetPlacement.FOREST_BASE + "boulder_01/boulder_01.gltf", root, "RiverRock_%d" % int(end_s), Vector3(br_w * 0.68 * float(end_s), -2.85, float(end_s) * (br_l * 0.56)), Vector3(0.05, float(end_s) * 1.1, 0.0), Vector3.ONE * 2.25)

	return Vector3(px, deck_y, pz)
