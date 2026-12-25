class_name WorldClockWeather
extends RefCounted

enum WeatherState {
	DRIZZLE,
	HEAVY_RAIN,
	DENSE_FOG,
	SLEET,
	WINTER_BLIZZARD,
	CLEAR_SKIES,
	PARTLY_CLOUDY,
}

enum Season {
	AUTUMN,
	WINTER,
	SPRING,
	SUMMER,
}

const MONTH_NAMES: Array[String] = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
const MONTH_DAYS: Array[int] = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]

## Cascade Range coordinates (~47.5 deg N, 121.0 deg W, Pacific Standard Time UTC-8)
const LATITUDE_DEG: float = 47.5
const LONGITUDE_DEG: float = -121.0
const UTC_OFFSET: float = -8.0
const LATITUDE_RAD: float = deg_to_rad(LATITUDE_DEG)

## Start date: October 24, 1998 (day-of-year 297, 4 days after Oct 20, 1998 New Moon)
const START_YEAR: int = 1998
const START_DOY: int = 297
const SYNODIC_MONTH_DAYS: float = 29.53058867
const START_MOON_AGE_DAYS: float = 4.15

## 1:1 real-time default (1.0 = 1 real sec per game sec); adjustable for time-lapse testing
var time_scale: float = 1.0

# Starts Late October 24, 1998, 17:42 (Rainy Pacific NW Dusk)
var day_index: int = 0          # 0 = Oct 24, 1998; 7 = Oct 31; 38 = Dec 1; wraps cleanly into 1999+
var time_of_day_sec: float = 17.0 * 3600.0 + 42.0 * 60.0
var weather: int = WeatherState.HEAVY_RAIN
var snow_cover: float = 0.0     # 0.0 (Oct rain) -> 0.85 (Dec/Jan snowpack)
var ambient_cold_rate: float = 1.6

var _weather_timer: float = 420.0
var _terrain_shader_mat: ShaderMaterial = null
var _water_shader_mat: ShaderMaterial = null
var _rain_wetness_cur: float = 0.65
var _sky3d: Node = null
var _sky3d_tod: Node = null
var _sky3d_dome: Node = null

var _cumulus_cov_cur: float = 0.86
var _cirrus_cov_cur: float = 1.15
var _wind_speed_cur: float = 6.5
var _last_synced_day_index: int = -1


func get_wind_speed() -> float:
	return _wind_speed_cur


func bind_water_material(smat: ShaderMaterial) -> void:
	_water_shader_mat = smat


func bind_terrain_material(smat: ShaderMaterial) -> void:
	_terrain_shader_mat = smat
	if _terrain_shader_mat != null:
		_terrain_shader_mat.set_shader_parameter("snow_cover", snow_cover)
		_terrain_shader_mat.set_shader_parameter("rain_wetness", _rain_wetness_cur)


func bind_sky3d(sky3d_node: Node) -> void:
	_sky3d = sky3d_node
	_sky3d_tod = null
	_sky3d_dome = null
	_last_synced_day_index = -1
	if _sky3d == null:
		return
	for c in _sky3d.get_children():
		if c.get_class() == "Node" or c is Node:
			var sc: Script = c.get_script() as Script
			var cname: String = sc.get_global_name() if sc != null else ""
			if cname == "TimeOfDay" or c.name == "TimeOfDay":
				_sky3d_tod = c
			elif cname == "SkyDome" or c.name == "SkyDome":
				_sky3d_dome = c

	# Let WorldClockWeather be the single source of truth for time, date, and season
	_sky3d.set("game_time_enabled", false)
	_sky3d.set("editor_time_enabled", false)
	_sky3d.set("sky3d_enabled", true)
	_sky3d.set("clouds_enabled", true)
	_sky3d.set("sun_enabled", true)
	_sky3d.set("moon_enabled", true)
	_sky3d.set("stars_enabled", true)

	if _sky3d_tod != null:
		_sky3d_tod.set("game_time_enabled", false)
		_sky3d_tod.set("editor_time_enabled", false)
		_sky3d_tod.set("system_sync", false)
		_sky3d_tod.set("latitude", deg_to_rad(LATITUDE_DEG))
		_sky3d_tod.set("longitude", deg_to_rad(LONGITUDE_DEG))
		_sky3d_tod.set("utc", UTC_OFFSET)
		_sky3d_tod.set("compute_moon_coords", true)
		_sky3d_tod.set("compute_deep_space_coords", true)


func advance(real_delta: float, moon_light: DirectionalLight3D, rim_light: DirectionalLight3D, world_env: WorldEnvironment, rain_particles: GPUParticles3D, snow_particles: GPUParticles3D) -> float:
	var sim_dt: float = real_delta * time_scale
	time_of_day_sec += sim_dt
	while time_of_day_sec >= 86400.0:
		time_of_day_sec -= 86400.0
		day_index += 1
	while time_of_day_sec < 0.0:
		time_of_day_sec += 86400.0
		day_index = maxi(0, day_index - 1)

	var sim_hours: float = sim_dt / 3600.0
	_weather_timer -= sim_dt
	if _weather_timer <= 0.0:
		_roll_next_weather()

	_update_season_and_atmosphere(sim_hours, real_delta, moon_light, rim_light, world_env, rain_particles, snow_particles)
	return sim_hours


func skip_hours(hours: float, moon_light: DirectionalLight3D, rim_light: DirectionalLight3D, world_env: WorldEnvironment, rain_particles: GPUParticles3D, snow_particles: GPUParticles3D) -> void:
	time_of_day_sec += hours * 3600.0
	while time_of_day_sec >= 86400.0:
		time_of_day_sec -= 86400.0
		day_index += 1
	while time_of_day_sec < 0.0:
		time_of_day_sec += 86400.0
		day_index = maxi(0, day_index - 1)
	_weather_timer -= absf(hours) * 3600.0
	if _weather_timer <= 0.0:
		_roll_next_weather()
	_update_season_and_atmosphere(absf(hours), 1.0, moon_light, rim_light, world_env, rain_particles, snow_particles)


func set_date_offset_for_season(days_since_oct24: int, hour_float: float, force_weather: int = -1) -> void:
	day_index = maxi(0, days_since_oct24)
	time_of_day_sec = fposmod(hour_float, 24.0) * 3600.0
	_last_synced_day_index = -1
	var sp: float = get_season_progress()
	if sp > 0.45:
		snow_cover = lerpf(0.0, 0.72, smoothstep(0.45, 1.0, sp))
	else:
		snow_cover = 0.0
	if force_weather >= 0:
		weather = force_weather
		_weather_timer = maxf(_weather_timer, 7200.0)
	else:
		_roll_next_weather()
	var wp := _get_weather_sky_params()
	_cumulus_cov_cur = float(wp["cumulus"])
	_cirrus_cov_cur = float(wp["cirrus"])
	_wind_speed_cur = float(wp["wind"])
	_rain_wetness_cur = 0.95 if weather == WeatherState.HEAVY_RAIN else (0.72 if (weather == WeatherState.DRIZZLE or weather == WeatherState.SLEET) else (0.35 if weather == WeatherState.DENSE_FOG else 0.08))
	if _terrain_shader_mat != null:
		_terrain_shader_mat.set_shader_parameter("snow_cover", snow_cover)
		_terrain_shader_mat.set_shader_parameter("rain_wetness", _rain_wetness_cur)


static func _is_leap_year(y: int) -> bool:
	return (y % 4 == 0 and y % 100 != 0) or (y % 400 == 0)


func get_calendar_date() -> Dictionary:
	var y: int = START_YEAR
	var doy: int = START_DOY + day_index
	while true:
		var y_days: int = 366 if _is_leap_year(y) else 365
		if doy <= y_days:
			break
		doy -= y_days
		y += 1
	var m_idx: int = 0
	var rem: int = doy
	while m_idx < 12:
		var md: int = MONTH_DAYS[m_idx]
		if m_idx == 1 and _is_leap_year(y):
			md = 29
		if rem <= md:
			break
		rem -= md
		m_idx += 1
	return {
		"year": y,
		"month": m_idx + 1,
		"day": rem,
		"day_of_year": doy,
	}


func get_season() -> int:
	var cal := get_calendar_date()
	var doy: int = int(cal["day_of_year"])
	if doy >= 335 or doy < 60:
		return Season.WINTER
	elif doy < 152:
		return Season.SPRING
	elif doy < 244:
		return Season.SUMMER
	return Season.AUTUMN


func get_season_name() -> String:
	match get_season():
		Season.AUTUMN: return "AUTUMN"
		Season.WINTER: return "WINTER"
		Season.SPRING: return "SPRING"
		Season.SUMMER: return "SUMMER"
	return "AUTUMN"


func get_season_weights() -> Vector4:
	var cal := get_calendar_date()
	var doy_f: float = float(cal["day_of_year"]) + time_of_day_sec / 86400.0
	var centers: Array[float] = [290.0, 15.0, 105.0, 196.0]
	var w := [0.0, 0.0, 0.0, 0.0]
	var total: float = 0.0
	for i in 4:
		var d: float = absf(doy_f - centers[i])
		d = minf(d, 365.0 - d)
		var v: float = pow(maxf(0.0, cos(clampf(d / 110.0, 0.0, 1.0) * PI * 0.5)), 2.0)
		w[i] = v
		total += v
	if total <= 0.0001:
		return Vector4(1.0, 0.0, 0.0, 0.0)
	return Vector4(w[0] / total, w[1] / total, w[2] / total, w[3] / total)


func get_season_progress() -> float:
	var cal := get_calendar_date()
	var doy: int = int(cal["day_of_year"])
	if doy >= 297 and doy <= 339:
		return clampf(float(doy - 297) / 42.0, 0.0, 1.0)
	elif doy > 339 or doy <= 55:
		return 1.0
	elif doy <= 120:
		return clampf(1.0 - float(doy - 55) / 65.0, 0.0, 1.0)
	return 0.0


func get_date_string() -> String:
	var cal := get_calendar_date()
	var m_name: String = MONTH_NAMES[clampi(int(cal["month"]) - 1, 0, 11)]
	return "%s %02d, %d" % [m_name, int(cal["day"]), int(cal["year"])]


func get_time_string() -> String:
	var total_min: int = int(time_of_day_sec / 60.0) % 1440
	return "%02d:%02d" % [total_min / 60, total_min % 60]


func get_weather_string() -> String:
	match weather:
		WeatherState.DRIZZLE: return "COLD DRIZZLE"
		WeatherState.HEAVY_RAIN: return "HEAVY RAIN"
		WeatherState.DENSE_FOG: return "VALLEY FOG"
		WeatherState.SLEET: return "FREEZING SLEET"
		WeatherState.WINTER_BLIZZARD: return "SNOW SQUALL"
		WeatherState.CLEAR_SKIES: return "CLEAR SKIES"
		WeatherState.PARTLY_CLOUDY: return "BROKEN CLOUDS"
	return "OVERCAST"


func get_moon_phase() -> float:
	var total_days: float = float(day_index) + time_of_day_sec / 86400.0 + START_MOON_AGE_DAYS
	return fposmod(total_days / SYNODIC_MONTH_DAYS, 1.0)


func get_moon_phase_name() -> String:
	var p: float = get_moon_phase()
	if p < 0.04 or p >= 0.96: return "NEW MOON"
	if p < 0.21: return "WAXING CRESCENT"
	if p < 0.29: return "FIRST QUARTER"
	if p < 0.46: return "WAXING GIBBOUS"
	if p < 0.54: return "FULL MOON"
	if p < 0.71: return "WANING GIBBOUS"
	if p < 0.79: return "LAST QUARTER"
	return "WANING CRESCENT"


func get_sun_elevation_sin() -> float:
	var cal := get_calendar_date()
	var doy_f: float = float(cal["day_of_year"]) + time_of_day_sec / 86400.0
	var decl: float = deg_to_rad(23.44) * sin(TAU * (doy_f - 81.0) / 365.0)
	var hour_f: float = time_of_day_sec / 3600.0
	var hour_angle: float = deg_to_rad((hour_f - 12.2) * 15.0)
	return clampf(sin(LATITUDE_RAD) * sin(decl) + cos(LATITUDE_RAD) * cos(decl) * cos(hour_angle), -1.0, 1.0)


func get_darkness_factor() -> float:
	var day_factor: float = smoothstep(-0.08, 0.22, get_sun_elevation_sin())
	return 1.0 - day_factor


func _roll_next_weather() -> void:
	_weather_timer = randf_range(380.0, 920.0)
	var season: int = get_season()
	var sp: float = get_season_progress()
	var r: float = randf()

	match season:
		Season.WINTER:
			if r < 0.44: weather = WeatherState.WINTER_BLIZZARD
			elif r < 0.68: weather = WeatherState.DENSE_FOG
			elif r < 0.82: weather = WeatherState.SLEET
			elif r < 0.92: weather = WeatherState.PARTLY_CLOUDY
			else: weather = WeatherState.CLEAR_SKIES
		Season.SPRING:
			if r < 0.28: weather = WeatherState.DRIZZLE
			elif r < 0.50: weather = WeatherState.PARTLY_CLOUDY
			elif r < 0.70: weather = WeatherState.DENSE_FOG
			elif r < 0.85: weather = WeatherState.HEAVY_RAIN
			else: weather = WeatherState.CLEAR_SKIES
		Season.SUMMER:
			if r < 0.44: weather = WeatherState.CLEAR_SKIES
			elif r < 0.76: weather = WeatherState.PARTLY_CLOUDY
			elif r < 0.90: weather = WeatherState.DENSE_FOG
			else: weather = WeatherState.DRIZZLE
		_:
			if sp > 0.34:
				if r < 0.36: weather = WeatherState.SLEET
				elif r < 0.64: weather = WeatherState.DENSE_FOG
				elif r < 0.82: weather = WeatherState.HEAVY_RAIN
				elif r < 0.93: weather = WeatherState.PARTLY_CLOUDY
				else: weather = WeatherState.CLEAR_SKIES
			else:
				if r < 0.42: weather = WeatherState.HEAVY_RAIN
				elif r < 0.66: weather = WeatherState.DENSE_FOG
				elif r < 0.82: weather = WeatherState.DRIZZLE
				elif r < 0.93: weather = WeatherState.PARTLY_CLOUDY
				else: weather = WeatherState.CLEAR_SKIES


func _get_weather_sky_params() -> Dictionary:
	match weather:
		WeatherState.CLEAR_SKIES:
			return {"cumulus": 0.18, "cirrus": 0.25, "wind": 2.2, "fog_mult": 0.55, "sun_dim": 1.15, "cloud_int": 0.75}
		WeatherState.PARTLY_CLOUDY:
			return {"cumulus": 0.48, "cirrus": 0.60, "wind": 3.8, "fog_mult": 0.78, "sun_dim": 1.0, "cloud_int": 0.68}
		WeatherState.DRIZZLE:
			return {"cumulus": 0.72, "cirrus": 0.95, "wind": 5.2, "fog_mult": 1.0, "sun_dim": 0.80, "cloud_int": 0.52}
		WeatherState.HEAVY_RAIN:
			return {"cumulus": 0.88, "cirrus": 1.25, "wind": 9.5, "fog_mult": 1.18, "sun_dim": 0.62, "cloud_int": 0.38}
		WeatherState.DENSE_FOG:
			return {"cumulus": 0.92, "cirrus": 1.10, "wind": 1.8, "fog_mult": 1.48, "sun_dim": 0.58, "cloud_int": 0.44}
		WeatherState.SLEET:
			return {"cumulus": 0.86, "cirrus": 1.15, "wind": 8.4, "fog_mult": 1.25, "sun_dim": 0.60, "cloud_int": 0.42}
		WeatherState.WINTER_BLIZZARD:
			return {"cumulus": 0.96, "cirrus": 1.45, "wind": 15.0, "fog_mult": 1.55, "sun_dim": 0.46, "cloud_int": 0.48}
	return {"cumulus": 0.60, "cirrus": 0.70, "wind": 4.0, "fog_mult": 1.0, "sun_dim": 0.85, "cloud_int": 0.60}


func _update_season_and_atmosphere(sim_hours: float, real_delta: float, moon_light: DirectionalLight3D, rim_light: DirectionalLight3D, world_env: WorldEnvironment, rain_particles: GPUParticles3D, snow_particles: GPUParticles3D) -> void:
	var sp: float = get_season_progress()
	var season_w: Vector4 = get_season_weights() # (autumn, winter, spring, summer)
	var cal := get_calendar_date()

	var target_snow: float = 0.0
	if weather == WeatherState.WINTER_BLIZZARD:
		target_snow = clampf(0.42 + sp * 0.50, 0.25, 0.88)
	elif weather == WeatherState.SLEET:
		target_snow = clampf(sp * 0.35, 0.0, 0.32)
	else:
		target_snow = clampf((sp - 0.55) * 1.1, 0.0, 0.55)

	snow_cover = lerpf(snow_cover, target_snow, clampf(sim_hours * 0.35 + 0.04, 0.02, 1.0))
	if _terrain_shader_mat != null:
		_terrain_shader_mat.set_shader_parameter("snow_cover", snow_cover)
	var target_wet: float = 0.95 if weather == WeatherState.HEAVY_RAIN else (0.72 if (weather == WeatherState.DRIZZLE or weather == WeatherState.SLEET) else (0.35 if weather == WeatherState.DENSE_FOG else 0.08))
	var target_rip: float = 1.0 if weather == WeatherState.HEAVY_RAIN else (0.55 if (weather == WeatherState.DRIZZLE or weather == WeatherState.SLEET) else 0.0)
	_rain_wetness_cur = target_wet if real_delta <= 0.0001 else lerpf(_rain_wetness_cur, target_wet, clampf(real_delta * 0.25 + 0.02, 0.01, 1.0))
	if _terrain_shader_mat != null:
		_terrain_shader_mat.set_shader_parameter("rain_wetness", _rain_wetness_cur)
		_terrain_shader_mat.set_shader_parameter("rain_ripple_strength", target_rip)
	if _water_shader_mat != null:
		_water_shader_mat.set_shader_parameter("rain_ripple_strength", target_rip)

	var wp := _get_weather_sky_params()
	var blend_t: float = clampf(real_delta * 0.45, 0.03, 1.0)
	_cumulus_cov_cur = lerpf(_cumulus_cov_cur, float(wp["cumulus"]), blend_t)
	_cirrus_cov_cur = lerpf(_cirrus_cov_cur, float(wp["cirrus"]), blend_t)
	_wind_speed_cur = lerpf(_wind_speed_cur, float(wp["wind"]), blend_t)

	var day_factor: float = 1.0 - get_darkness_factor()
	var moon_illum: float = sin(clampf(get_moon_phase(), 0.0, 1.0) * PI)
	var storm_sun_dim: float = float(wp["sun_dim"])
	var summer_relief: float = 1.0 - season_w.w * 0.48
	ambient_cold_rate = maxf(0.4, (2.4 + (1.0 - day_factor) * 1.8 + sp * 3.2) * summer_relief * (1.45 if weather == WeatherState.WINTER_BLIZZARD else 1.0))

	# Seasonal atmosphere tinting (Autumn amber/slate, Winter crisp ice-rose, Spring cerulean, Summer golden)
	var day_tint := (
		Color(0.76, 0.84, 0.94) * season_w.x +
		Color(0.74, 0.83, 0.96) * season_w.y +
		Color(0.80, 0.91, 1.00) * season_w.z +
		Color(0.84, 0.92, 1.00) * season_w.w
	)
	var horizon_tint := (
		Color(0.76, 0.66, 0.58) * season_w.x +
		Color(0.68, 0.74, 0.84) * season_w.y +
		Color(0.78, 0.74, 0.68) * season_w.z +
		Color(0.86, 0.74, 0.56) * season_w.w
	)
	var night_tint := Color(0.14, 0.18, 0.26).lerp(Color(0.20, 0.25, 0.36), moon_illum * 0.55)
	var ground_col := Color(0.08, 0.10, 0.12).lerp(Color(0.42, 0.46, 0.52), snow_cover * 0.85)

	# Drive Sky3D addon (TimeOfDay + SkyDome + Sky3D lighting)
	if _sky3d != null and is_instance_valid(_sky3d):
		var hour_f: float = clampf(time_of_day_sec / 3600.0, 0.0, 23.9995)
		if _sky3d_tod != null and is_instance_valid(_sky3d_tod):
			if _last_synced_day_index != day_index:
				_last_synced_day_index = day_index
				_sky3d_tod.set("year", int(cal["year"]))
				_sky3d_tod.set("month", int(cal["month"]))
				_sky3d_tod.set("day", int(cal["day"]))
			_sky3d_tod.set("current_time", hour_f)
		else:
			_sky3d.set("current_time", hour_f)

		_sky3d.set("sun_energy", 1.38 * storm_sun_dim)
		_sky3d.set("moon_energy", lerpf(0.24, 0.68, moon_illum) * lerpf(1.0, 0.55, _cumulus_cov_cur))
		_sky3d.set("ambient_energy", lerpf(0.72 + 0.24 * moon_illum, 1.15 * lerpf(0.84, 1.0, storm_sun_dim), day_factor))
		_sky3d.set("cloud_intensity", float(wp["cloud_int"]))
		_sky3d.set("wind_speed", _wind_speed_cur)

		if _sky3d_dome != null and is_instance_valid(_sky3d_dome):
			_sky3d_dome.set("cumulus_coverage", _cumulus_cov_cur)
			_sky3d_dome.set("cirrus_coverage", _cirrus_cov_cur)
			_sky3d_dome.set("atm_day_tint", day_tint)
			_sky3d_dome.set("atm_horizon_light_tint", horizon_tint)
			_sky3d_dome.set("atm_night_tint", night_tint)
			_sky3d_dome.set("ground_color", ground_col)
			_sky3d_dome.set("atm_turbidity", lerpf(0.001, 0.0045, _cumulus_cov_cur))
	elif moon_light != null:
		# Fallback if Sky3D plugin is not enabled
		var night_col := Color(0.56, 0.70, 0.96)
		var day_col := Color(0.76, 0.82, 0.88)
		moon_light.light_color = night_col.lerp(day_col, day_factor)
		moon_light.light_energy = lerpf(0.95, 1.55 * storm_sun_dim, day_factor)

	if _sky3d != null and is_instance_valid(_sky3d):
		for ch in _sky3d.get_children():
			if ch is DirectionalLight3D:
				var dl := ch as DirectionalLight3D
				dl.shadow_blur = 1.75
				dl.directional_shadow_blend_splits = true
				dl.directional_shadow_max_distance = 175.0
	if moon_light != null:
		moon_light.shadow_blur = 1.75
		moon_light.directional_shadow_blend_splits = true
	if rim_light != null:
		rim_light.light_color = Color(0.26, 0.36, 0.52).lerp(day_tint, day_factor * 0.7)
		rim_light.light_energy = lerpf(0.30 + 0.14 * moon_illum, 0.52 * storm_sun_dim, day_factor)

	var storm_fog: float = float(wp["fog_mult"])
	var pnw_fog_col: Color = Color(0.08, 0.14, 0.19).lerp(day_tint * Color(0.42, 0.50, 0.56), day_factor * 0.80)
	if _sky3d != null and is_instance_valid(_sky3d) and (_sky3d is WorldEnvironment):
		var sky_env: Environment = (_sky3d as WorldEnvironment).environment
		if sky_env != null:
			_apply_cinematic_forward_plus_lighting(sky_env, day_factor, 0.0085 * storm_fog)
			sky_env.fog_density = 0.0026 * storm_fog
			sky_env.volumetric_fog_density = clampf(0.0105 * storm_fog, 0.004, 0.026)
			sky_env.fog_light_color = pnw_fog_col
	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment
		_apply_cinematic_forward_plus_lighting(env, day_factor, 0.0085 * storm_fog)
		env.fog_density = 0.0026 * storm_fog
		env.volumetric_fog_density = clampf(0.0105 * storm_fog, 0.004, 0.026)
		env.fog_light_color = pnw_fog_col

	if rain_particles != null:
		rain_particles.emitting = weather in [WeatherState.DRIZZLE, WeatherState.HEAVY_RAIN, WeatherState.SLEET]
	if snow_particles != null:
		snow_particles.emitting = weather in [WeatherState.WINTER_BLIZZARD, WeatherState.SLEET]


func _apply_cinematic_forward_plus_lighting(env: Environment, day_factor: float, fog_density_target: float) -> void:
	if env == null:
		return
	# Cinema-grade AgX tonemapping with crisp shadow separation for wet PNW dusk/overcast
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = lerpf(1.06, 1.12, day_factor)
	env.tonemap_white = 6.0

	# Subtle filmic HDR glow on flares, headlights & firelight without hazy halos around dark silhouettes
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_intensity = 0.28
	env.glow_strength = 0.68
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.25

	var q: String = GameSettingsService.get_service().graphics_quality
	var use_ssil: bool = (q == "high" or q == "ultra")
	var use_sdfgi: bool = (q == "ultra")
	var use_ssr: bool = (q == "high" or q == "ultra")
	var use_ssao: bool = (q != "low")
	var use_vol_fog: bool = (q != "low")

	# Real-time SDFGI on Ultra only (avoids terrain probe checkerboard & 2 GB VRAM overflow on High)
	env.sdfgi_enabled = use_sdfgi
	env.sdfgi_use_occlusion = false
	env.sdfgi_read_sky_light = true
	env.sdfgi_bounce_feedback = 0.45
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.85
	env.sdfgi_energy = 0.90
	env.sdfgi_normal_bias = 1.25
	env.sdfgi_probe_bias = 1.25

	# Ultra Contact Shadows (SSAO) & Screen-Space Indirect Bounce (SSIL)
	env.ssao_enabled = use_ssao
	env.ssao_radius = 1.85
	env.ssao_intensity = 2.15
	env.ssao_power = 1.65
	env.ssao_detail = 0.70
	env.ssil_enabled = use_ssil
	env.ssil_radius = 5.5
	env.ssil_intensity = 0.92

	# Max-Quality Screen-Space Reflections (SSR) for mirror-sharp wet roads, metal & rivers
	env.ssr_enabled = use_ssr
	env.ssr_max_steps = 96
	env.ssr_fade_in = 0.08
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.16

	# Ultra Forward+ Volumetric Fog with GI injection for true 3D light shafts
	env.volumetric_fog_enabled = use_vol_fog
	env.volumetric_fog_density = clampf(fog_density_target * 1.6, 0.004, 0.028)
	env.volumetric_fog_albedo = Color(0.46, 0.56, 0.62).lerp(Color(0.66, 0.75, 0.81), day_factor)
	env.volumetric_fog_anisotropy = 0.62
	env.volumetric_fog_length = 140.0
	env.volumetric_fog_gi_inject = 0.62
	env.volumetric_fog_sky_affect = 0.85
	env.volumetric_fog_temporal_reprojection_enabled = true

	# Crisp Pacific Northwest slate-teal contrast grading without crushing dark bark/coats
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.94
