class_name AudioCaptionManager
extends RefCounted

# Rate-limited closed-caption emitter for audible mechanical and wildlife SFX.

const SFX_CAPTIONS: Dictionary = {
	"generator_start": "Diesel generator catches and settles into a steady idle",
	"breaker_throw": "Heavy power breaker snaps home",
	"door_creak": "Timber door hinges groan",
	"flashlight_click": "Halogen torch switch clicks",
	"compass_click": "Compass brass housing clicks shut",
	"metal_tap": "Faint metallic tap echoes in the timber",
	"radio_squelch": "VHF carrier static bursts",
	"van_door_kick": "Cargo van door latch breaks open",
	"stag_call": "Bull elk grunts in distant timber",
	"wolf_howl": "Distant wolf howls across the ridge",
	"wildlife_birds": "Forest birds scatter in healthy canopy",
	"wildlife_breeze": "Woodland birds call softly in breeze",
}

var _caption_cooldowns: Dictionary = {}


func emit_sfx_caption(tag: String) -> void:
	if not SFX_CAPTIONS.has(tag):
		return
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_caption_cooldowns.get(tag, -10000))
	if now_ms - prev_ms < 1400:
		return
	_caption_cooldowns[tag] = now_ms
	UISettingsState.get_state().emit_caption("SFX", String(SFX_CAPTIONS[tag]), "sfx", 2.4)
