class_name UsgsMapController
extends Control

## High-Resolution, Multi-Tile Zoomable 64x64 km USGS Topographic Map.
## - Fast PackedByteArray async 512x512 base overview (pre-rendered in background on boot)
## - On-demand 256x256 detail tiles (8x8 grid -> 2048x2048 relief) when zoomed >= 2.2x
## - Infinitely sharp native vector roads, rivers, UTM grid, pre-printed survey landmarks,
## compass rose, dynamic scale bar, and world-space saved player routes & markers.

signal status_text_changed(text: String)
signal toast_requested(msg: String)

enum ToolMode {
	PAN,
	TRACE_ROUTE,
	PLACE_MARK,
	ERASE,
}

const BASE_RES: int = 512
const TILE_GRID: int = 8           # 8x8 tiles -> 8km x 8km per tile
const TILE_RES: int = 256          # 256px per 8km tile -> 31.25 m/px relief + infinite vector overlay
const MAX_CACHED_TILES: int = 20
const MAX_INFLIGHT_TILES: int = 2
const MIN_ZOOM: float = 1.0
const MAX_ZOOM: float = 12.0

const PENCIL_COLORS: Array[Color] = [
	Color(0.84, 0.16, 0.14, 0.94), # Red
	Color(0.14, 0.36, 0.84, 0.94), # Blue
	Color(0.90, 0.68, 0.12, 0.94), # Yellow
]

const UTM_COLS: String = "ABCDEFGHIJKLMNOP"

var _blueprint: WorldBlueprint
var _sampler: TerrainSampler
var _delta_store: ChunkDeltaStore
var _player: ThirdPersonPlayer
var _origin: FloatingOrigin
var _inventory: SurvivalInventory

var zoom: float = 2.2
var center_uv: Vector2 = Vector2(0.5, 0.5)

var tool_mode: int = ToolMode.PAN
var active_color_idx: int = 0
var active_stamp: String = "X"

var _panning: bool = false
var _drawing_route: bool = false
var _last_mouse_pos: Vector2 = Vector2.ZERO
var _hover_mouse_pos: Vector2 = Vector2(-1.0, -1.0)
var _last_route_world: Vector2 = Vector2.ZERO

var _paper_bytes: PackedByteArray = PackedByteArray()
var _paper_w: int = 0
var _paper_h: int = 0
var _base_tex: ImageTexture = null
var _base_job_id: int = -1
var _base_job_bytes: PackedByteArray = PackedByteArray()
var _base_started: bool = false

var _tile_cache: Dictionary = {}   # Vector2i -> {"tex": ImageTexture, "last_used": int}
var _tile_jobs: Dictionary = {}    # Vector2i -> {"task_id": int, "bytes": PackedByteArray}
var _frame_counter: int = 0


func setup(
	p_bp: WorldBlueprint,
	p_smp: TerrainSampler,
	p_store: ChunkDeltaStore,
	p_player: ThirdPersonPlayer,
	p_org: FloatingOrigin,
	p_inv: SurvivalInventory
) -> void:
	_blueprint = p_bp
	_sampler = p_smp
	_delta_store = p_store
	_player = p_player
	_origin = p_org
	_inventory = p_inv

	clip_contents = true
	custom_minimum_size = Vector2(420, 420)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG

	var paper_tex: Texture2D = DetourUITheme.tex(DetourUITheme.TEX_CRINKLED_MAP)
	if paper_tex != null:
		var pimg: Image = paper_tex.get_image().duplicate()
		if pimg.is_compressed():
			pimg.decompress()
		pimg.resize(128, 128, Image.INTERPOLATE_BILINEAR)
		pimg.convert(Image.FORMAT_RGBA8)
		_paper_w = pimg.get_width()
		_paper_h = pimg.get_height()
		_paper_bytes = pimg.get_data()

	if _blueprint != null:
		center_uv = world_to_uv(Vector2(_blueprint.crash_site_pos.x, _blueprint.crash_site_pos.z))
		zoom = 2.2
		_clamp_view()
		# Pre-render the 512x512 overview asynchronously right away so opening [M] is instant
		call_deferred("_start_base_overview_job")


func rebind_world_refs(p_bp: WorldBlueprint, p_smp: TerrainSampler, p_store: ChunkDeltaStore) -> void:
	if _base_job_id >= 0:
		WorkerThreadPool.wait_for_task_completion(_base_job_id)
		_base_job_id = -1
	for k in _tile_jobs.keys():
		var tid: int = int(_tile_jobs[k]["task_id"])
		if tid >= 0:
			WorkerThreadPool.wait_for_task_completion(tid)
	_tile_jobs.clear()
	_tile_cache.clear()
	_base_tex = null
	_base_started = false
	_blueprint = p_bp
	_sampler = p_smp
	_delta_store = p_store
	if _blueprint != null:
		center_uv = world_to_uv(Vector2(_blueprint.crash_site_pos.x, _blueprint.crash_site_pos.z))
		zoom = 2.2
		_clamp_view()
		call_deferred("_start_base_overview_job")
	queue_redraw()


func on_map_opened() -> void:
	if not _base_started and _sampler != null and _blueprint != null:
		_start_base_overview_job()
	queue_redraw()


func _process(_delta: float) -> void:
	_frame_counter += 1
	_poll_worker_jobs()
	if not is_visible_in_tree():
		return
	if zoom >= 2.2 and _base_tex != null:
		_request_visible_detail_tiles()


func _exit_tree() -> void:
	if _base_job_id >= 0:
		WorkerThreadPool.wait_for_task_completion(_base_job_id)
		_base_job_id = -1
	for k in _tile_jobs.keys():
		var tid: int = int(_tile_jobs[k]["task_id"])
		if tid >= 0:
			WorkerThreadPool.wait_for_task_completion(tid)
	_tile_jobs.clear()


func set_tool_mode(mode: int) -> void:
	tool_mode = mode
	match tool_mode:
		ToolMode.PAN: mouse_default_cursor_shape = Control.CURSOR_DRAG
		ToolMode.ERASE: mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_: mouse_default_cursor_shape = Control.CURSOR_CROSS


func set_color_idx(idx: int) -> void:
	active_color_idx = clampi(idx, 0, PENCIL_COLORS.size() - 1)
	if _inventory != null:
		_inventory.active_pencil_color = active_color_idx


func set_stamp_type(stamp: String) -> void:
	active_stamp = stamp


func zoom_by(factor: float, pivot_screen: Vector2 = Vector2(-1.0, -1.0)) -> void:
	var old_zoom: float = zoom
	var new_zoom: float = clampf(zoom * factor, MIN_ZOOM, MAX_ZOOM)
	if absf(new_zoom - old_zoom) < 0.001:
		return
	var pv: Vector2 = pivot_screen if pivot_screen.x >= 0.0 else size * 0.5
	var uv_before: Vector2 = screen_to_uv(pv)
	zoom = new_zoom
	var uv_after: Vector2 = screen_to_uv(pv)
	center_uv += (uv_before - uv_after)
	_clamp_view()
	queue_redraw()


func reset_view_full() -> void:
	zoom = 1.0
	center_uv = Vector2(0.5, 0.5)
	queue_redraw()


func center_on_crash_site() -> void:
	if _blueprint == null:
		return
	center_uv = world_to_uv(Vector2(_blueprint.crash_site_pos.x, _blueprint.crash_site_pos.z))
	zoom = maxf(zoom, 3.0)
	_clamp_view()
	queue_redraw()


func mark_current_position() -> void:
	if _player == null or _origin == null or _delta_store == null:
		return
	var wp: Vector3 = _origin.local_to_world(_player.global_position)
	var w2 := Vector2(wp.x, wp.z)
	_delta_store.map_strokes.append({
		"color_idx": active_color_idx,
		"points": [w2],
		"stamp": "POS",
		"space": "world",
	})
	center_uv = world_to_uv(w2)
	zoom = maxf(zoom, 3.2)
	_clamp_view()
	toast_requested.emit("Marked position at %s" % _format_utm_coords(w2))
	queue_redraw()


func undo_last_mark() -> void:
	if _delta_store != null and not _delta_store.map_strokes.is_empty():
		_delta_store.map_strokes.pop_back()
		queue_redraw()


func clear_all_marks() -> void:
	if _delta_store != null:
		_delta_store.map_strokes.clear()
		queue_redraw()


func _clamp_view() -> void:
	var half_span: float = 0.5 / maxf(1.0, zoom)
	center_uv.x = clampf(center_uv.x, half_span, 1.0 - half_span)
	center_uv.y = clampf(center_uv.y, half_span, 1.0 - half_span)


func world_to_uv(w2: Vector2) -> Vector2:
	return Vector2(
		(w2.x + WorldBlueprint.HALF_WORLD) / WorldBlueprint.WORLD_SIZE,
		(w2.y + WorldBlueprint.HALF_WORLD) / WorldBlueprint.WORLD_SIZE
	)


func uv_to_world(uv: Vector2) -> Vector2:
	return Vector2(
		uv.x * WorldBlueprint.WORLD_SIZE - WorldBlueprint.HALF_WORLD,
		uv.y * WorldBlueprint.WORLD_SIZE - WorldBlueprint.HALF_WORLD
	)


func uv_to_screen(uv: Vector2) -> Vector2:
	var map_side: float = minf(size.x, size.y) * zoom
	return size * 0.5 + (uv - center_uv) * map_side


func screen_to_uv(sp: Vector2) -> Vector2:
	var map_side: float = maxf(1.0, minf(size.x, size.y) * zoom)
	return center_uv + (sp - size * 0.5) / map_side


func world_to_screen(w2: Vector2) -> Vector2:
	return uv_to_screen(world_to_uv(w2))


func screen_to_world(sp: Vector2) -> Vector2:
	return uv_to_world(screen_to_uv(sp))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_by(1.22, mb.position)
			accept_event()
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_by(1.0 / 1.22, mb.position)
			accept_event()
			return
		elif mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_RIGHT:
			_panning = mb.pressed
			_last_mouse_pos = mb.position
			accept_event()
			return
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_last_mouse_pos = mb.position
				match tool_mode:
					ToolMode.PAN:
						_panning = true
					ToolMode.TRACE_ROUTE:
						var w_pt: Vector2 = screen_to_world(mb.position)
						if _in_world_bounds(w_pt) and _delta_store != null:
							_drawing_route = true
							_last_route_world = w_pt
							_delta_store.map_strokes.append({
								"color_idx": active_color_idx,
								"points": [w_pt],
								"space": "world",
							})
							queue_redraw()
					ToolMode.PLACE_MARK:
						var w_mk: Vector2 = screen_to_world(mb.position)
						if _in_world_bounds(w_mk) and _delta_store != null:
							_delta_store.map_strokes.append({
								"color_idx": active_color_idx,
								"points": [w_mk],
								"stamp": active_stamp,
								"space": "world",
							})
							queue_redraw()
					ToolMode.ERASE:
						_erase_nearest_mark(mb.position)
			else:
				_panning = false
				_drawing_route = false
			accept_event()

	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_hover_mouse_pos = mm.position
		if _panning:
			var map_side: float = maxf(1.0, minf(size.x, size.y) * zoom)
			center_uv -= mm.relative / map_side
			_clamp_view()
			queue_redraw()
			accept_event()
		elif _drawing_route and _delta_store != null and not _delta_store.map_strokes.is_empty():
			var w_pt: Vector2 = screen_to_world(mm.position)
			if _in_world_bounds(w_pt):
				var min_step_m: float = clampf(160.0 / zoom, 15.0, 220.0)
				if w_pt.distance_to(_last_route_world) >= min_step_m:
					_delta_store.map_strokes[-1]["points"].append(w_pt)
					_last_route_world = w_pt
					queue_redraw()
		_emit_hover_status(mm.position)


func _in_world_bounds(w2: Vector2) -> bool:
	return absf(w2.x) <= WorldBlueprint.HALF_WORLD and absf(w2.y) <= WorldBlueprint.HALF_WORLD


func _erase_nearest_mark(screen_pos: Vector2) -> void:
	if _delta_store == null or _delta_store.map_strokes.is_empty():
		return
	var best_idx: int = -1
	var best_dist: float = 24.0
	for i in range(_delta_store.map_strokes.size()):
		var st: Dictionary = _delta_store.map_strokes[i]
		for pt in st.get("points", []):
			var sp: Vector2 = _stroke_pt_to_screen(pt, String(st.get("space", "px")))
			var d: float = sp.distance_to(screen_pos)
			if d < best_dist:
				best_dist = d
				best_idx = i
	if best_idx >= 0:
		_delta_store.map_strokes.remove_at(best_idx)
		queue_redraw()


func _emit_hover_status(screen_pos: Vector2) -> void:
	var w2: Vector2 = screen_to_world(screen_pos)
	if not _in_world_bounds(w2):
		return
	var elev_str: String = ""
	if _blueprint != null:
		elev_str = "  ·  ELEV %.0fm" % _blueprint.eval_macro_height(w2.x, w2.y)
	status_text_changed.emit("%s%s  ·  ZOOM %.1fx" % [_format_utm_coords(w2), elev_str, zoom])


func _format_utm_coords(w2: Vector2) -> String:
	var east_km: float = (w2.x + WorldBlueprint.HALF_WORLD) * 0.001
	var north_km: float = (WorldBlueprint.HALF_WORLD - w2.y) * 0.001
	var col_i: int = clampi(int(east_km / 4.0), 0, 15)
	var row_i: int = clampi(int(north_km / 4.0) + 1, 1, 16)
	return "GRID %s-%02d  ·  %.1fN %.1fE" % [UTM_COLS[col_i], row_i, north_km, east_km]


#
# FAST PACKEDBYTEARRAY ASYNC TOPOGRAPHIC RENDERING (WorkerThreadPool)
#

func _start_base_overview_job() -> void:
	if _base_started or _blueprint == null:
		return
	_base_started = true
	var out_bytes := PackedByteArray()
	out_bytes.resize(BASE_RES * BASE_RES * 4)
	_base_job_bytes = out_bytes
	var bp_ref: WorldBlueprint = _blueprint
	var pb_ref: PackedByteArray = _paper_bytes
	var pw_ref: int = _paper_w
	var ph_ref: int = _paper_h
	_base_job_id = WorkerThreadPool.add_task(func():
		_render_topo_bytes(out_bytes, BASE_RES, -WorldBlueprint.HALF_WORLD, -WorldBlueprint.HALF_WORLD, WorldBlueprint.WORLD_SIZE, 20.0, 60.0, pb_ref, pw_ref, ph_ref, bp_ref)
	, false, "USGSBaseOverview")


func _request_visible_detail_tiles() -> void:
	if _tile_jobs.size() >= MAX_INFLIGHT_TILES or _blueprint == null:
		return
	var uv_min: Vector2 = screen_to_uv(Vector2.ZERO).clamp(Vector2.ZERO, Vector2(0.9999, 0.9999))
	var uv_max: Vector2 = screen_to_uv(size).clamp(Vector2.ZERO, Vector2(0.9999, 0.9999))
	var tx0: int = clampi(int(floor(uv_min.x * TILE_GRID)), 0, TILE_GRID - 1)
	var ty0: int = clampi(int(floor(uv_min.y * TILE_GRID)), 0, TILE_GRID - 1)
	var tx1: int = clampi(int(floor(uv_max.x * TILE_GRID)), 0, TILE_GRID - 1)
	var ty1: int = clampi(int(floor(uv_max.y * TILE_GRID)), 0, TILE_GRID - 1)

	var tile_m: float = WorldBlueprint.WORLD_SIZE / float(TILE_GRID)
	for ty in range(ty0, ty1 + 1):
		for tx in range(tx0, tx1 + 1):
			if _tile_jobs.size() >= MAX_INFLIGHT_TILES:
				return
			var key := Vector2i(tx, ty)
			if _tile_cache.has(key):
				_tile_cache[key]["last_used"] = _frame_counter
				continue
			if _tile_jobs.has(key):
				continue
			var out_bytes := PackedByteArray()
			out_bytes.resize(TILE_RES * TILE_RES * 4)
			var wx0: float = -WorldBlueprint.HALF_WORLD + float(tx) * tile_m
			var wz0: float = -WorldBlueprint.HALF_WORLD + float(ty) * tile_m
			var bp_ref: WorldBlueprint = _blueprint
			var pb_ref: PackedByteArray = _paper_bytes
			var pw_ref: int = _paper_w
			var ph_ref: int = _paper_h
			var tid: int = WorkerThreadPool.add_task(func():
				_render_topo_bytes(out_bytes, TILE_RES, wx0, wz0, tile_m, 10.0, 50.0, pb_ref, pw_ref, ph_ref, bp_ref)
			, false, "USGSTile_%d_%d" % [tx, ty])
			_tile_jobs[key] = {"task_id": tid, "bytes": out_bytes}


func _poll_worker_jobs() -> void:
	if _base_job_id >= 0 and WorkerThreadPool.is_task_completed(_base_job_id):
		WorkerThreadPool.wait_for_task_completion(_base_job_id)
		_base_job_id = -1
		if _base_job_bytes.size() == BASE_RES * BASE_RES * 4:
			var img := Image.create_from_data(BASE_RES, BASE_RES, false, Image.FORMAT_RGBA8, _base_job_bytes)
			_base_tex = ImageTexture.create_from_image(img)
			_base_job_bytes = PackedByteArray()
			queue_redraw()

	var done_keys: Array[Vector2i] = []
	for k in _tile_jobs.keys():
		var tid: int = int(_tile_jobs[k]["task_id"])
		if WorkerThreadPool.is_task_completed(tid):
			WorkerThreadPool.wait_for_task_completion(tid)
			var t_bytes: PackedByteArray = _tile_jobs[k]["bytes"]
			var t_img := Image.create_from_data(TILE_RES, TILE_RES, false, Image.FORMAT_RGBA8, t_bytes)
			_tile_cache[k] = {"tex": ImageTexture.create_from_image(t_img), "last_used": _frame_counter}
			done_keys.append(k)
	for dk in done_keys:
		_tile_jobs.erase(dk)
	if not done_keys.is_empty():
		_evict_old_tiles()
		queue_redraw()


func _evict_old_tiles() -> void:
	while _tile_cache.size() > MAX_CACHED_TILES:
		var oldest_k: Vector2i = Vector2i(-1, -1)
		var oldest_f: int = 2147483647
		for k in _tile_cache.keys():
			var lu: int = int(_tile_cache[k]["last_used"])
			if lu < oldest_f:
				oldest_f = lu
				oldest_k = k
		if oldest_k.x >= 0:
			_tile_cache.erase(oldest_k)
		else:
			break


static func _render_topo_bytes(
	out_bytes: PackedByteArray,
	res: int,
	wx0: float,
	wz0: float,
	span_m: float,
	minor_contour_m: float,
	major_contour_m: float,
	paper_bytes: PackedByteArray,
	pw: int,
	ph: int,
	bp: WorldBlueprint
) -> void:
	var step_m: float = span_m / float(res)
	var inv_step: float = 1.0 / maxf(1.0, step_m)
	var inv_maj: float = 1.0 / major_contour_m
	var inv_min: float = 1.0 / minor_contour_m
	var row_stride: int = res + 1
	var hgrid := PackedFloat32Array()
	hgrid.resize(row_stride * row_stride)

	for gy in range(row_stride):
		var wz: float = wz0 + float(gy) * step_m
		var row_off: int = gy * row_stride
		for gx in range(row_stride):
			hgrid[row_off + gx] = bp.eval_macro_height(wx0 + float(gx) * step_m, wz)

	var has_paper: bool = pw > 0 and ph > 0 and paper_bytes.size() >= pw * ph * 4
	var idx: int = 0

	for gy in range(res):
		var row_off: int = gy * row_stride
		var next_off: int = row_off + row_stride
		var py_off: int = (gy % ph) * pw if has_paper else 0
		for gx in range(res):
			var h0: float = hgrid[row_off + gx]
			var hx: float = hgrid[row_off + gx + 1]
			var hz: float = hgrid[next_off + gx]

			# Parchment base + optional crinkled paper grain
			var r: float = 0.86
			var g: float = 0.82
			var b: float = 0.73
			if has_paper:
				var pi: int = (py_off + (gx % pw)) * 4
				r = (float(paper_bytes[pi]) / 255.0) * 0.38 + r * 0.62
				g = (float(paper_bytes[pi + 1]) / 255.0) * 0.38 + g * 0.62
				b = (float(paper_bytes[pi + 2]) / 255.0) * 0.38 + b * 0.62

			# Subtle woodland green / alpine pale sepia tint
			var elev_n: float = clampf((h0 - 40.0) / 300.0, 0.0, 1.0)
			var w_t: float = clampf((elev_n - 0.45) / 0.40, 0.0, 1.0)
			var wr: float = lerpf(0.76, 0.88, w_t)
			var wg: float = lerpf(0.83, 0.85, w_t)
			var wb: float = lerpf(0.72, 0.78, w_t)
			r = r * 0.66 + wr * 0.34
			g = g * 0.66 + wg * 0.34
			b = b * 0.66 + wb * 0.34

			# NW-lit hillshade
			var shade: float = clampf(1.0 - ((hx - h0) + (hz - h0)) * inv_step * 0.28, 0.74, 1.14)
			r *= shade
			g *= shade
			b *= shade

			# Major & minor elevation contours
			var b0_maj: int = int(floor(h0 * inv_maj))
			if b0_maj != int(floor(hx * inv_maj)) or b0_maj != int(floor(hz * inv_maj)):
				r = r * 0.34 + 0.30 * 0.66
				g = g * 0.34 + 0.21 * 0.66
				b = b * 0.34 + 0.12 * 0.66
			else:
				var b0_min: int = int(floor(h0 * inv_min))
				if b0_min != int(floor(hx * inv_min)) or b0_min != int(floor(hz * inv_min)):
					r = r * 0.66 + 0.38 * 0.34
					g = g * 0.66 + 0.29 * 0.34
					b = b * 0.66 + 0.19 * 0.34

			out_bytes[idx] = clampi(int(r * 255.0), 0, 255)
			out_bytes[idx + 1] = clampi(int(g * 255.0), 0, 255)
			out_bytes[idx + 2] = clampi(int(b * 255.0), 0, 255)
			out_bytes[idx + 3] = 255
			idx += 4


#
# NATIVE-RESOLUTION VECTOR RENDERING (_draw)
#

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.07, 0.08, 1.0), true)

	var tl: Vector2 = uv_to_screen(Vector2.ZERO)
	var br: Vector2 = uv_to_screen(Vector2.ONE)
	var map_rect := Rect2(tl, br - tl)

	if _base_tex != null:
		draw_texture_rect(_base_tex, map_rect, false)
	else:
		draw_rect(map_rect, Color(0.84, 0.80, 0.72, 1.0), true)

	if zoom >= 2.2:
		var tile_uv: float = 1.0 / float(TILE_GRID)
		for key in _tile_cache.keys():
			var t_tl: Vector2 = uv_to_screen(Vector2(key.x * tile_uv, key.y * tile_uv))
			var t_br: Vector2 = uv_to_screen(Vector2((key.x + 1) * tile_uv, (key.y + 1) * tile_uv))
			var t_rect := Rect2(t_tl, t_br - t_tl)
			if t_rect.intersects(Rect2(Vector2.ZERO, size)):
				draw_texture_rect(_tile_cache[key]["tex"] as Texture2D, t_rect, false)

	_draw_utm_grid()

	if _blueprint != null:
		_draw_vector_hydrography_and_routes()
		_draw_public_survey_landmarks()

	_draw_player_annotations()

	draw_rect(map_rect, Color(0.18, 0.14, 0.10, 0.9), false, 2.0)
	_draw_compass_rose()
	_draw_scale_bar()

	if _base_tex == null:
		draw_string(ThemeDB.fallback_font, size * 0.5 - Vector2(110, 0), "RENDERING 64KM QUAD...", HORIZONTAL_ALIGNMENT_CENTER, 220, 14, Color(0.18, 0.14, 0.10))


func _draw_utm_grid() -> void:
	var font: Font = ThemeDB.fallback_font
	var major_col := Color(0.18, 0.24, 0.30, 0.28)
	var minor_col := Color(0.18, 0.24, 0.30, 0.13)

	if zoom >= 3.5:
		for i in range(1, 64):
			if i % 4 == 0:
				continue
			var u: float = float(i) / 64.0
			var sx: float = uv_to_screen(Vector2(u, 0.0)).x
			if sx >= 0.0 and sx <= size.x:
				draw_line(Vector2(sx, 0.0), Vector2(sx, size.y), minor_col, 1.0)
			var sy: float = uv_to_screen(Vector2(0.0, u)).y
			if sy >= 0.0 and sy <= size.y:
				draw_line(Vector2(0.0, sy), Vector2(size.x, sy), minor_col, 1.0)

	for i in range(17):
		var u: float = float(i) / 16.0
		var sx: float = uv_to_screen(Vector2(u, 0.0)).x
		if sx >= 0.0 and sx <= size.x:
			draw_line(Vector2(sx, 0.0), Vector2(sx, size.y), major_col, 1.2)
			if i < 16:
				var mid_x: float = uv_to_screen(Vector2((float(i) + 0.5) / 16.0, 0.0)).x
				draw_string(font, Vector2(mid_x - 4.0, 16.0), UTM_COLS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.12, 0.15, 0.18, 0.78))
		var sy: float = uv_to_screen(Vector2(0.0, u)).y
		if sy >= 0.0 and sy <= size.y:
			draw_line(Vector2(0.0, sy), Vector2(size.x, sy), major_col, 1.2)
			if i < 16:
				var mid_y: float = uv_to_screen(Vector2(0.0, (float(i) + 0.5) / 16.0)).y
				var label_row: int = 16 - i
				draw_string(font, Vector2(6.0, mid_y + 4.0), "%02d" % label_row, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.12, 0.15, 0.18, 0.78))


func _draw_vector_hydrography_and_routes() -> void:
	var riv_w: float = clampf(1.5 * sqrt(zoom), 1.4, 5.5)
	for rp in _blueprint.river_paths:
		_draw_world_polyline(rp, Color(0.14, 0.42, 0.64, 0.88), riv_w)

	for r in _blueprint.routes:
		var rkind: int = int(r["kind"])
		var pts: Array = r["points"]
		match rkind:
			WorldBlueprint.RouteKind.LOG_TRAIL_DIRT:
				_draw_world_polyline(pts, Color(0.42, 0.32, 0.22, 0.72), clampf(1.0 * sqrt(zoom), 1.0, 2.5))
			WorldBlueprint.RouteKind.POWER_LINE:
				_draw_world_polyline(pts, Color(0.14, 0.52, 0.58, 0.75), clampf(1.1 * sqrt(zoom), 1.0, 2.4), true)
			WorldBlueprint.RouteKind.RAIL_SPUR:
				_draw_world_polyline(pts, Color(0.30, 0.20, 0.26, 0.85), clampf(1.4 * sqrt(zoom), 1.3, 3.2))
			WorldBlueprint.RouteKind.HIGHWAY_PAVED:
				var hw: float = clampf(2.4 * sqrt(zoom), 2.2, 6.2)
				_draw_world_polyline(pts, Color(0.16, 0.13, 0.10, 0.92), hw + 1.4)
				_draw_world_polyline(pts, Color(0.84, 0.62, 0.24, 0.95), hw * 0.65)


func _draw_world_polyline(pts: Array, col: Color, width: float, dashed: bool = false) -> void:
	if pts.size() < 2:
		return
	var view_rect := Rect2(Vector2(-40, -40), size + Vector2(80, 80))
	for i in range(pts.size() - 1):
		var a: Vector2 = world_to_screen(pts[i])
		var b: Vector2 = world_to_screen(pts[i + 1])
		if not view_rect.has_point(a) and not view_rect.has_point(b):
			continue
		if dashed:
			if i % 2 == 0:
				draw_line(a, b, col, width, true)
		else:
			draw_line(a, b, col, width, true)


func _draw_public_survey_landmarks() -> void:
	var font: Font = ThemeDB.fallback_font
	var view_rect := Rect2(Vector2(-30, -30), size + Vector2(60, 60))

	for st in _blueprint.structures:
		var kind: int = int(st["kind"])
		var sp: Vector2 = world_to_screen(Vector2(float(st["pos"].x), float(st["pos"].z)))
		if not view_rect.has_point(sp):
			continue

		match kind:
			WorldBlueprint.StructureKind.BRIDGE:
				if zoom >= 1.8:
					draw_rect(Rect2(sp - Vector2(3, 3), Vector2(6, 6)), Color(0.18, 0.16, 0.14, 0.85), false, 1.5)
			WorldBlueprint.StructureKind.QUARANTINE_GATE:
				draw_line(sp + Vector2(-5, -2), sp + Vector2(5, 2), Color(0.74, 0.16, 0.14, 0.90), 2.5)
			WorldBlueprint.StructureKind.RELAY_TOWER:
				var sid: int = int(st["id"])
				var active: bool = _delta_store != null and _delta_store.is_tower_activated(sid)
				var tri_col := Color(0.12, 0.72, 0.34, 1.0) if active else Color(0.32, 0.24, 0.18, 0.88)
				var r: float = 6.5 if active else 5.0
				var tri := PackedVector2Array([sp + Vector2(0, -r), sp + Vector2(-r, r * 0.8), sp + Vector2(r, r * 0.8)])
				draw_colored_polygon(tri, tri_col)
				if active:
					draw_arc(sp, r + 5.0, 0.0, TAU, 20, Color(0.12, 0.78, 0.36, 0.85), 1.8)
				if zoom >= 2.2 or active:
					draw_string(font, sp + Vector2(8, 4), "R-%02d" % sid, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.14, 0.12, 0.10, 0.92))

	var crash_sp: Vector2 = world_to_screen(Vector2(_blueprint.crash_site_pos.x, _blueprint.crash_site_pos.z))
	if view_rect.has_point(crash_sp):
		draw_circle(crash_sp, 5.5, Color(0.86, 0.18, 0.14, 0.95))
		draw_arc(crash_sp, 8.5, 0.0, TAU, 20, Color(0.86, 0.18, 0.14, 0.85), 1.6)
		draw_string(font, crash_sp + Vector2(10, 4), "CRASH KM 0", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.55, 0.10, 0.08, 0.95))

	if _delta_store != null and not _delta_store.discovered_clues.is_empty():
		var show_hf_sector: bool = _delta_store.get_activated_tower_count() >= 3
		var placed_labels: Array[Vector2] = []
		for ckey in _delta_store.discovered_clues.keys():
			var clue: Variant = _delta_store.discovered_clues[ckey]
			if not (clue is Dictionary):
				continue
			var cd: Dictionary = clue as Dictionary
			if bool(cd.get("reveals_hf", false)):
				show_hf_sector = true
			if cd.has("world_pos") and (cd["world_pos"] is Array) and (cd["world_pos"] as Array).size() >= 3:
				var cwp: Array = cd["world_pos"]
				var csp: Vector2 = world_to_screen(Vector2(float(cwp[0]), float(cwp[2])))
				if not view_rect.has_point(csp):
					continue
				var cat: String = String(cd.get("category", "log"))
				var plbl: String = String(cd.get("pin_label", "CLUE"))
				if cat == "body":
					draw_line(csp + Vector2(-4, -4), csp + Vector2(4, 4), Color(0.72, 0.14, 0.14, 0.92), 2.0)
					draw_line(csp + Vector2(-4, 4), csp + Vector2(4, -4), Color(0.72, 0.14, 0.14, 0.92), 2.0)
				elif cat == "triangulation":
					var dpts := PackedVector2Array([csp + Vector2(0, -6), csp + Vector2(6, 0), csp + Vector2(0, 6), csp + Vector2(-6, 0)])
					draw_colored_polygon(dpts, Color(0.08, 0.54, 0.58, 0.92))
				elif cat == "warning":
					var wtri := PackedVector2Array([csp + Vector2(0, -5), csp + Vector2(-5, 4), csp + Vector2(5, 4)])
					draw_colored_polygon(wtri, Color(0.84, 0.52, 0.12, 0.94))
				else:
					draw_rect(Rect2(csp - Vector2(3.5, 3.5), Vector2(7, 7)), Color(0.24, 0.44, 0.22, 0.92), true)
				if zoom >= 1.65:
					var lpos := csp + Vector2(8, 4)
					for prev_lp in placed_labels:
						if absf(lpos.x - prev_lp.x) < 110.0 and absf(lpos.y - prev_lp.y) < 12.0:
							lpos.y = prev_lp.y + 12.0
					placed_labels.append(lpos)
					var lbl_w: float = font.get_string_size(plbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
					draw_rect(Rect2(lpos + Vector2(-3.0, -10.0), Vector2(lbl_w + 6.0, 13.0)), Color(0.92, 0.88, 0.78, 0.84), true)
					draw_string(font, lpos, plbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.14, 0.10, 0.08, 0.96))

		if show_hf_sector:
			var fin_sp: Vector2 = world_to_screen(Vector2(_blueprint.finale_cache_pos.x, _blueprint.finale_cache_pos.z))
			if view_rect.has_point(fin_sp):
				draw_arc(fin_sp, 9.5, 0.0, TAU, 24, Color(0.08, 0.62, 0.68, 0.95), 2.2)
				draw_string(font, fin_sp + Vector2(11, 4), "HF CACHE (DECOMM. '96?)", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.06, 0.44, 0.50, 0.95))


func _stroke_pt_to_screen(pt, space_str: String) -> Vector2:
	if space_str == "world":
		return world_to_screen(Vector2(pt.x, pt.y))
	return uv_to_screen(Vector2(float(pt.x) / 512.0, float(pt.y) / 512.0))


func _draw_player_annotations() -> void:
	if _delta_store == null:
		return
	var font: Font = ThemeDB.fallback_font
	for st in _delta_store.map_strokes:
		var col: Color = PENCIL_COLORS[clampi(int(st.get("color_idx", 0)), 0, PENCIL_COLORS.size() - 1)]
		var space_str: String = String(st.get("space", "px"))
		var pts: Array = st.get("points", [])
		if pts.is_empty():
			continue
		var stamp: String = String(st.get("stamp", ""))
		if stamp != "":
			var sp: Vector2 = _stroke_pt_to_screen(pts[0], space_str)
			match stamp:
				"X":
					draw_line(sp + Vector2(-7, -7), sp + Vector2(7, 7), col, 2.6, true)
					draw_line(sp + Vector2(-7, 7), sp + Vector2(7, -7), col, 2.6, true)
				"SHELTER":
					var tri := PackedVector2Array([sp + Vector2(0, -8), sp + Vector2(-7, 6), sp + Vector2(7, 6)])
					draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), col, 2.4, true)
				"SUPPLY":
					draw_circle(sp, 5.0, col)
				"STAR":
					draw_arc(sp, 7.0, 0.0, TAU, 16, col, 2.2)
					draw_circle(sp, 2.6, col)
				"POS":
					draw_arc(sp, 8.0, 0.0, TAU, 20, col, 2.0)
					draw_circle(sp, 2.5, col)
					draw_string(font, sp + Vector2(10, 4), "DR FIX", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)
		elif pts.size() == 1:
			draw_circle(_stroke_pt_to_screen(pts[0], space_str), 2.8, col)
		else:
			var sp_pts := PackedVector2Array()
			for pt in pts:
				sp_pts.append(_stroke_pt_to_screen(pt, space_str))
			draw_polyline(sp_pts, col, 2.4, true)


func _draw_compass_rose() -> void:
	var c := Vector2(size.x - 36.0, 38.0)
	draw_circle(c, 22.0, Color(0.06, 0.07, 0.08, 0.72))
	draw_arc(c, 22.0, 0.0, TAU, 28, Color(0.84, 0.80, 0.70, 0.85), 1.5)
	var north_tri := PackedVector2Array([c + Vector2(0, -15), c + Vector2(-5, 2), c + Vector2(5, 2)])
	draw_colored_polygon(north_tri, Color(0.86, 0.22, 0.18, 0.95))
	var south_tri := PackedVector2Array([c + Vector2(0, 15), c + Vector2(-5, 2), c + Vector2(5, 2)])
	draw_colored_polygon(south_tri, Color(0.78, 0.76, 0.70, 0.80))
	draw_string(ThemeDB.fallback_font, c + Vector2(-4, -24), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.92, 0.88, 0.78))


func _draw_scale_bar() -> void:
	var px_per_m: float = (minf(size.x, size.y) * zoom) / WorldBlueprint.WORLD_SIZE
	var candidates: Array[float] = [10000.0, 5000.0, 2000.0, 1000.0, 500.0, 250.0]
	var chosen_m: float = 5000.0
	for cm in candidates:
		var bar_px: float = cm * px_per_m
		if bar_px >= 65.0 and bar_px <= 175.0:
			chosen_m = cm
			break
	var w_px: float = clampf(chosen_m * px_per_m, 50.0, 180.0)
	var origin := Vector2(18.0, size.y - 24.0)
	draw_rect(Rect2(origin - Vector2(6, 18), Vector2(w_px + 12, 28)), Color(0.05, 0.06, 0.07, 0.72), true)
	draw_line(origin, origin + Vector2(w_px, 0), Color(0.92, 0.88, 0.78), 2.5)
	draw_line(origin + Vector2(0, -5), origin + Vector2(0, 3), Color(0.92, 0.88, 0.78), 2.0)
	draw_line(origin + Vector2(w_px, -5), origin + Vector2(w_px, 3), Color(0.92, 0.88, 0.78), 2.0)
	var lbl: String = "%.0f km" % (chosen_m * 0.001) if chosen_m >= 1000.0 else "%.0f m" % chosen_m
	draw_string(ThemeDB.fallback_font, origin + Vector2(4, -6), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.92, 0.88, 0.78))