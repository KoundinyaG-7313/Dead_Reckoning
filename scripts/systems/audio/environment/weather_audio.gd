class_name WeatherAudio
extends RefCounted

# Blends continuous weather and night-forest ambient loop volumes by weather
# state, darkness, and indoor shelter attenuation.


static func step_weather_loops(
	delta: float,
	clock: WorldClockWeather,
	indoor_factor: float,
	loop_players: Dictionary
) -> void:
	if clock == null:
		return
	var w: int = clock.weather
	var dark: float = clock.get_darkness_factor()
	var shelter_att: float = -7.5 * indoor_factor

	var targets: Dictionary = {
		"rain_light": -60.0,
		"rain_heavy": -60.0,
		"blizzard_wind": -60.0,
		"forest_wind": -12.0,
		"night_forest": lerpf(-60.0, -11.0, smoothstep(0.45, 0.85, dark)),
	}

	match w:
		WorldClockWeather.WeatherState.DRIZZLE:
			targets["rain_light"] = -8.0 + shelter_att
			targets["forest_wind"] = -14.0
		WorldClockWeather.WeatherState.HEAVY_RAIN:
			targets["rain_heavy"] = -5.5 + shelter_att
			targets["forest_wind"] = -10.0
		WorldClockWeather.WeatherState.SLEET:
			targets["rain_heavy"] = -7.5 + shelter_att
			targets["blizzard_wind"] = -11.0 + shelter_att
		WorldClockWeather.WeatherState.WINTER_BLIZZARD:
			targets["blizzard_wind"] = -4.5 + shelter_att
			targets["forest_wind"] = -16.0
		WorldClockWeather.WeatherState.DENSE_FOG:
			targets["forest_wind"] = -15.0
		WorldClockWeather.WeatherState.CLEAR_SKIES, WorldClockWeather.WeatherState.PARTLY_CLOUDY:
			targets["forest_wind"] = -13.0

	var fade_t: float = clampf(delta * 2.2, 0.02, 1.0)
	for k in loop_players:
		var ap: AudioStreamPlayer = loop_players[k] as AudioStreamPlayer
		if is_instance_valid(ap):
			var tgt_db: float = float(targets.get(k, -60.0))
			ap.volume_db = lerpf(ap.volume_db, tgt_db, fade_t)
			if not ap.playing and tgt_db > -55.0:
				ap.play()
