class_name WeatherStateData
extends RefCounted

# Typed snapshot of WorldClockWeather time, precipitation, and environmental parameters.
# Ownership: produced by WorldClockWeather for persistence, UI displays, and audio tests.

var day_index: int = 0
var time_of_day_sec: float = 17.0 * 3600.0 + 42.0 * 60.0
var weather_id: int = 1
var snow_cover: float = 0.0
var rain_wetness: float = 0.0
var wind_speed_ms: float = 0.0
var ambient_cold_rate: float = 1.6


static func from_dict(d: Dictionary) -> WeatherStateData:
	var w := WeatherStateData.new()
	w.day_index = maxi(0, int(d.get("day_index", 0)))
	w.time_of_day_sec = clampf(float(d.get("time_of_day_sec", 17.0 * 3600.0 + 42.0 * 60.0)), 0.0, 86400.0)
	w.weather_id = clampi(int(d.get("weather", 1)), 0, 6)
	w.snow_cover = clampf(float(d.get("snow_cover", 0.0)), 0.0, 1.0)
	w.rain_wetness = clampf(float(d.get("rain_wetness", 0.0)), 0.0, 1.0)
	w.wind_speed_ms = maxf(0.0, float(d.get("wind_speed_ms", 0.0)))
	w.ambient_cold_rate = maxf(0.0, float(d.get("ambient_cold_rate", 1.6)))
	return w


func to_dict() -> Dictionary:
	return {
		"day_index": day_index,
		"time_of_day_sec": time_of_day_sec,
		"weather": weather_id,
		"snow_cover": snow_cover,
		"rain_wetness": rain_wetness,
		"wind_speed_ms": wind_speed_ms,
		"ambient_cold_rate": ambient_cold_rate,
	}


func is_valid() -> bool:
	return (
		day_index >= 0
		and is_finite(time_of_day_sec)
		and time_of_day_sec >= 0.0
		and time_of_day_sec <= 86400.0
		and weather_id >= 0
		and weather_id <= 6
		and is_finite(snow_cover)
		and is_finite(rain_wetness)
	)
