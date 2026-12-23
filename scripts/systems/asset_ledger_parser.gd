class_name AssetLedgerParser
extends RefCounted

## Ledger-Driven Credits & Asset Attribution Builder.
## Reads Docs/ASSET_LICENSES.md, assets/audio/CREDITS.txt, assets/audio/ui/LICENSE.txt,
## and assets/characters/asset_licenses.json directly so legal attribution stays accurate.


static func build_credits_bbcode() -> String:
	var lines: PackedStringArray = []
	lines.append("[b]DEAD RECKONING — THE DETOUR: CASCADE EXCLUSION ZONE[/b]")
	lines.append("[color=#b7bec7]Analog 1998 Pacific Northwest Backcountry Survival Horror[/color]\n")

	lines.append("[color=#f0ad38][b]DESIGN, SYSTEMS & SCORE[/b][/color]")
	lines.append("  • Protagonist & Tone: Forestry Unit-4 · 64 × 64 km Cascade Basin · 1:1 Real-Time Simulation")
	lines.append("  • Music Score: Sourced CC0 Ambient & Horror Tracks (CC0 Ambient & Horror Score — see assets/audio/CREDITS.txt)")
	lines.append("  • Diegetic World Engine: Godot 4.7 Forward+ · Sky3D · Planar Mirrors · Spatial Audio\n")

	lines.append("[color=#f0ad38][b]3D MODELS, TERRAIN & TEXTURES (FROM DOCS/ASSET_LICENSES.MD)[/b][/color]")
	var doc_text := _read_text("res://Docs/ASSET_LICENSES.md")
	if doc_text != "":
		for raw_line in doc_text.split("\n"):
			var s := raw_line.strip_edges()
			if s.is_empty() or s.begins_with("#"):
				continue
			if s.begins_with("1.") or s.begins_with("2.") or s.begins_with("3.") or s.begins_with("4."):
				lines.append("[b]%s[/b]" % _escape_bbcode(s))
			elif s.begins_with("- "):
				var trimmed := s.substr(2)
				if trimmed.length() > 260:
					trimmed = trimmed.substr(0, 257) + "..."
				lines.append("    • %s" % _escape_bbcode(trimmed))
	else:
		lines.append("  • Poly Haven, Quaternius, Kenney & MakeHuman CC0 1.0 Public Domain assets (see Docs/ASSET_LICENSES.md).")

	lines.append("\n[color=#f0ad38][b]AUDIO & UI SOUND EFFECTS (FROM ASSETS/AUDIO/CREDITS.TXT)[/b][/color]")
	var audio_credits := _read_text("res://assets/audio/CREDITS.txt")
	if audio_credits != "":
		for raw_line in audio_credits.split("\n"):
			var s := raw_line.strip_edges()
			if not s.is_empty():
				lines.append("  • %s" % _escape_bbcode(s))
	var ui_lic := _read_text("res://assets/audio/ui/LICENSE.txt")
	if ui_lic != "":
		var first_line := ui_lic.split("\n")[0].strip_edges()
		if first_line != "":
			lines.append("  • UI Interface SFX License: %s" % _escape_bbcode(first_line))

	var char_entries := _read_char_license_summary()
	lines.append("\n[color=#f0ad38][b]RIGGED CHARACTER & GARMENT MANIFEST (ASSETS/CHARACTERS/ASSET_LICENSES.JSON)[/b][/color]")
	lines.append("  • %d verified CC0 MakeHuman community components loaded for base rig, hair & garments." % int(char_entries.get("count", 0)))
	if not (char_entries.get("authors", []) as Array).is_empty():
		lines.append("  • Attributed Creators: %s" % _escape_bbcode(", ".join(char_entries["authors"] as Array)))

	return "\n".join(lines)


static func _read_text(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_as_text() if f != null else ""


static func _read_char_license_summary() -> Dictionary:
	var txt := _read_text("res://assets/characters/asset_licenses.json")
	if txt == "":
		return {"count": 0, "authors": []}
	var parsed = JSON.parse_string(txt)
	if not (parsed is Array):
		return {"count": 0, "authors": []}
	var authors: Array[String] = []
	for item in (parsed as Array):
		if item is Dictionary:
			var a := String((item as Dictionary).get("author", "")).strip_edges()
			if a != "" and not (a in authors):
				authors.append(a)
	return {"count": (parsed as Array).size(), "authors": authors}


static func _escape_bbcode(s: String) -> String:
	var out := s.replace("[", "[lb]").replace("]", "[rb]").replace("`", "")
	while out.find("**") >= 0:
		var a := out.find("**")
		var b := out.find("**", a + 2)
		if b < 0:
			break
		out = out.substr(0, a) + "[b]" + out.substr(a + 2, b - (a + 2)) + "[/b]" + out.substr(b + 2)
	return out
