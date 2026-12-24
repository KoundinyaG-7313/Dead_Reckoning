class_name RadioSignalData
extends RefCounted

# Typed contract returned by RadioMusicSystem.compute_reception().
# Ownership: computed fresh per evaluation; treated as immutable by UI and callers.

var signal_strength: float = 0.0
var locked: bool = false
var anomaly: bool = false
var frequency_mhz: float = 148.42
var status_text: String = "NO RECEIVER"


static func from_dict(d: Dictionary, freq_mhz: float = 148.42) -> RadioSignalData:
	var r := RadioSignalData.new()
	r.signal_strength = clampf(float(d.get("signal", 0.0)), 0.0, 100.0)
	r.locked = bool(d.get("locked", false))
	r.anomaly = bool(d.get("anomaly", false))
	r.frequency_mhz = clampf(freq_mhz, 148.20, 151.85)
	r.status_text = String(d.get("status", ""))
	return r


func to_dict() -> Dictionary:
	return {
		"signal": signal_strength,
		"locked": locked,
		"anomaly": anomaly,
		"frequency_mhz": frequency_mhz,
		"status": status_text,
	}


func is_valid() -> bool:
	return is_finite(signal_strength) and signal_strength >= 0.0 and signal_strength <= 100.0 and is_finite(frequency_mhz)
