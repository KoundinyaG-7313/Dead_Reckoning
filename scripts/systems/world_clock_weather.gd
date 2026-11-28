class_name WorldClockWeather
extends RefCounted

enum WeatherState {
	DRIZZLE,
	HEAVY_RAIN,
	DENSE_FOG,
	SLEET,
	WINTER_BLIZZARD,
}

const MONTH_NAMES: Array[String] = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]

## 1:1 real-time default (1.0 = 1 real sec per game sec); adjustable for time-lapse testing
var time_scale: float = 1.0

# Starts Late October 24, 1998, 17:42 (Rainy Pacific NW Dusk)
var day_index: int = 0          # 0 = Oct 24, 1998; 7 = Oct 31; 38 = Dec 1
var time_of_day_sec: float = 17.0 * 3600.0 + 42.0 * 60.0
var weather: int = WeatherState.HEAVY_RAIN
var snow_cover: float = 0.0     # 0.0 (Oct rain) -> 0.85 (Dec snowpack)
var ambient_cold_rate: float = 1.6

var _weather_timer: float = 420.0
var _terrain_shader_mat: ShaderMaterial = null


func bind_terrain_material(smat: ShaderMaterial) -> void:
	_terrain_shader_mat = smat
	if _terrain_shader_mat != null:
		_terrain_shader_mat.set_shader_parameter("snow_cover", snow_cover)


func advance(real_delta: float, moon_light: DirectionalLight3D, rim_light: DirectionalLight3D, world_env: WorldEnvironment, rain_particles: GPUParticles3D, snow_particles: GPUParticles3D) -> float:
	var sim_dt: float = real_delta * time_scale
	time_of_day_sec += sim_dt
	while time_of_day_sec >= 86400.0:
		time_of_day_sec -= 86400.0
		day_index += 1

	var sim_hours: float = sim_dt / 3600.0
	_weather_timer -= sim_dt
	if _weather_timer <= 0.0:
		_roll_next_weather()

	_update_season_and_atmosphere(sim_hours, moon_light, rim_light, world_env, rain_particles, snow_particles)
	return sim_hours


func skip_hours(hours: float, moon_light: DirectionalLight3D, rim_light: DirectionalLight3D, world_env: WorldEnvironment, rain_particles: GPUParticles3D, snow_particles: GPUParticles3D) -> void:
	time_of_day_sec += hours * 3600.0
	while time_of_day_sec >= 86400.0:
		time_of_day_sec -= 86400.0
		day_index += 1
	_weather_timer -= hours * 3600.0
	if _weather_timer <= 0.0:
		_roll_next_weather()
	_update_season_and_atmosphere(hours, moon_light, rim_light, world_env, rain_particles, snow_particles)


func set_date_offset_for_season(days_since_oct24: int, hour_float: float, force_weather: int = -1) -> void:
	day_index = maxi(0, days_since_oct24)
	time_of_day_sec = fposmod(hour_float, 24.0) * 3600.0
	var sp: float = get_season_progress()
	if sp > 0.45:
		snow_cover = lerpf(0.0, 0.72, smoothstep(0.45, 1.0, sp))
	else:
		snow_cover = 0.0
	if force_weather >= 0:
		weather = force_weather
		# Keep simulated test / season skips inside that weather band cleanly
		_weather_timer = maxf(_weather_timer, 7200.0)
	else:
		_roll_next_weather()


func get_season_progress() -> float:
	# 0.0 at Oct 24, 1.0 by Dec 5 (day 42+)
	return clampf(float(day_index) / 42.0, 0.0, 1.0)


func get_date_string() -> String:
	var d: int = 24 + day_index
	if d <= 31:
		return "OCT %02d, 1998" % d
	elif d <= 61:
		return "NOV %02d, 1998" % (d - 31)
	else:
		return "DEC %02d, 1998" % mini(31, d - 61)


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
	return "OVERCAST"


func _roll_next_weather() -> void:
	_weather_timer = randf_range(380.0, 920.0)
	var sp: float = get_season_progress()
	var r: float = randf()
	if sp > 0.62:
		weather = WeatherState.WINTER_BLIZZARD if r < 0.65 else WeatherState.DENSE_FOG
	elif sp > 0.34:
		weather = WeatherState.SLEET if r < 0.45 else (WeatherState.DENSE_FOG if r < 0.78 else WeatherState.HEAVY_RAIN)
	else:
		weather = WeatherState.HEAVY_RAIN if r < 0.52 else (WeatherState.DENSE_FOG if r < 0.80 else WeatherState.DRIZZLE)


func get_darkness_factor() -> float:
	var sp: float = get_season_progress()
	var hour_f: float = time_of_day_sec / 3600.0
	var day_half: float = lerpf(5.25, 3.9, sp)
	var solar_dist: float = absf(hour_f - 12.2)
	var day_factor: float = clampf(1.0 - smoothstep(day_half - 1.1, day_half + 0.8, solar_dist), 0.0, 1.0)
	return 1.0 - day_factor


func _update_season_and_atmosphere(sim_hours: float, moon_light: DirectionalLight3D, rim_light: DirectionalLight3D, world_env: WorldEnvironment, rain_particles: GPUParticles3D, snow_particles: GPUParticles3D) -> void:
	var sp: float = get_season_progress()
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

	# Daylight hours shorten in late November / December (Oct ~10.5h, Dec ~7.8h)
	var hour_f: float = time_of_day_sec / 3600.0
	var day_half: float = lerpf(5.25, 3.9, sp)
	var solar_dist: float = absf(hour_f - 12.2)
	var day_factor: float = 1.0 - get_darkness_factor()
	var dusk_glow: float = exp(-pow((solar_dist - day_half) / 0.85, 2.0)) * 0.65

	# Storm chill drains warmth faster at night & during snow/sleet
	ambient_cold_rate = (2.4 + (1.0 - day_factor) * 1.8 + sp * 3.2) * (1.45 if weather == WeatherState.WINTER_BLIZZARD else 1.0)

	if moon_light != null:
		var night_col := Color(0.56, 0.70, 0.96)
		var day_col := Color(0.76, 0.82, 0.88)
		var dusk_col := Color(0.84, 0.58, 0.42)
		var storm_sun_dim: float = 0.52 if weather == WeatherState.WINTER_BLIZZARD else (0.72 if weather == WeatherState.DENSE_FOG else 1.0)
		moon_light.light_color = night_col.lerp(day_col, day_factor).lerp(dusk_col, dusk_glow * (1.0 - day_factor * 0.6))
		moon_light.light_energy = lerpf(0.95, 1.55 * storm_sun_dim, day_factor)
		var elev_deg: float = lerpf(-34.0, -48.0, day_factor)
		var azim_deg: float = 128.0 + (hour_f - 18.0) * 8.0
		moon_light.rotation_degrees = Vector3(elev_deg, azim_deg, 0.0)

	if rim_light != null:
		rim_light.light_energy = lerpf(0.35, 0.68, day_factor)

	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment
		var storm_fog: float = 1.35 if weather == WeatherState.DENSE_FOG or weather == WeatherState.WINTER_BLIZZARD else 1.0
		env.fog_density = 0.0042 * storm_fog
		env.volumetric_fog_density = 0.018 * storm_fog
		env.fog_light_color = Color(0.115, 0.165, 0.235).lerp(Color(0.32, 0.38, 0.46), day_factor * 0.75)
		env.ambient_light_color = Color(0.14, 0.20, 0.29).lerp(Color(0.36, 0.42, 0.48), day_factor * 0.8)
		env.ambient_light_energy = lerpf(0.75, 1.18, day_factor)
		if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
			var sm := env.sky.sky_material as ProceduralSkyMaterial
			sm.sky_top_color = Color(0.016, 0.026, 0.050).lerp(Color(0.14, 0.20, 0.28), day_factor)
			sm.sky_horizon_color = Color(0.058, 0.088, 0.132).lerp(Color(0.30, 0.35, 0.41), day_factor).lerp(Color(0.45, 0.24, 0.16), dusk_glow * 0.5)

	if rain_particles != null:
		rain_particles.emitting = weather in [WeatherState.DRIZZLE, WeatherState.HEAVY_RAIN, WeatherState.SLEET]
	if snow_particles != null:
		snow_particles.emitting = weather in [WeatherState.WINTER_BLIZZARD, WeatherState.SLEET]
