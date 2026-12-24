extends SceneTree

const Assert = preload("res://tests/test_assert.gd")


func _initialize() -> void:
	var a := Assert.new("test_weather")
	var cw := WorldClockWeather.new()

	a.eq(cw.get_date_string(), "OCT 24, 1998", "starts on Oct 24, 1998")
	a.eq(cw.get_time_string(), "17:42", "starts at 17:42")
	a.eq(cw.get_season(), WorldClockWeather.Season.AUTUMN, "October is Autumn")

	# Advance 60 days into December (winter)
	cw.set_date_offset_for_season(60, 12.0, WorldClockWeather.WeatherState.WINTER_BLIZZARD)
	a.eq(cw.get_season(), WorldClockWeather.Season.WINTER, "day +60 is Winter")
	a.is_true(cw.snow_cover > 0.4, "winter snow_cover rises above 0.4")
	a.eq(cw.get_weather_string(), "SNOW SQUALL", "blizzard weather label matches")

	# Season weights sum to ~1.0
	var sw: Vector4 = cw.get_season_weights()
	a.near(sw.x + sw.y + sw.z + sw.w, 1.0, 0.001, "season_weights normalized to 1.0")

	# Sun elevation stays finite and bounded [-1, 1]; noon brighter than midnight
	var noon_sun: float = cw.get_sun_elevation_sin()
	cw.set_date_offset_for_season(60, 0.0, WorldClockWeather.WeatherState.CLEAR_SKIES)
	var mid_sun: float = cw.get_sun_elevation_sin()
	a.is_true(noon_sun >= -1.0 and noon_sun <= 1.0 and mid_sun >= -1.0 and mid_sun <= 1.0, "sun elevation bounded")
	a.is_true(noon_sun > mid_sun, "solar elevation higher at noon than midnight")

	# Darkness factor bounded [0, 1] and moon phase bounded [0, 1)
	var dk: float = cw.get_darkness_factor()
	var mp: float = cw.get_moon_phase()
	a.is_true(dk >= 0.0 and dk <= 1.0, "darkness_factor in [0,1]")
	a.is_true(mp >= 0.0 and mp < 1.0, "moon_phase in [0,1)")

	# Typed WeatherStateData round-trip
	var wd := WeatherStateData.from_dict({
		"day_index": cw.day_index,
		"time_of_day_sec": cw.time_of_day_sec,
		"weather": cw.weather,
		"snow_cover": cw.snow_cover,
		"rain_wetness": 0.35,
		"wind_speed_ms": 4.2,
		"ambient_cold_rate": cw.ambient_cold_rate,
	})
	a.is_true(wd.is_valid(), "WeatherStateData valid")
	a.eq(wd.day_index, 60, "WeatherStateData preserves day_index")

	a.finish(self)
