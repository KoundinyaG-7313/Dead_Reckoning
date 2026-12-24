class_name UIMedicalPanel
extends RefCounted

# ECG condition waveform, vitals readout, affliction status, and medical treatment row.

signal med_requested(med_key: String)
signal item_hovered(item_id: String)

var ecg_strip: DiegeticWidgets.EcgStrip
var ecg_status_lbl: Label
var ecg_vitals_lbl: Label
var med_status_lbl: Label
var med_btns: Dictionary = {}


func build_ecg_section(inv_root: Control) -> void:
	var ecg_box := VBoxContainer.new()
	ecg_box.anchor_left = 0.015
	ecg_box.anchor_right = 0.295
	ecg_box.anchor_top = 0.740
	ecg_box.anchor_bottom = 0.965
	ecg_box.add_theme_constant_override("separation", 4)
	inv_root.add_child(ecg_box)

	ecg_strip = DiegeticWidgets.EcgStrip.new()
	ecg_strip.custom_minimum_size = Vector2(170, 52)
	ecg_box.add_child(ecg_strip)

	ecg_status_lbl = Label.new()
	DetourUITheme.style_label(ecg_status_lbl, DetourUITheme.FONT_HEADER, 18, DetourUITheme.C_FINE_GREEN)
	ecg_box.add_child(ecg_status_lbl)

	ecg_vitals_lbl = Label.new()
	ecg_vitals_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(ecg_vitals_lbl, DetourUITheme.FONT_TECH, 11, DetourUITheme.C_DIM)
	ecg_box.add_child(ecg_vitals_lbl)


func build_med_controls(desc_box: VBoxContainer) -> void:
	med_status_lbl = Label.new()
	med_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DetourUITheme.style_label(med_status_lbl, DetourUITheme.FONT_TECH, 10, DetourUITheme.C_FINE_GREEN)
	desc_box.add_child(med_status_lbl)

	var med_row := HBoxContainer.new()
	med_row.add_theme_constant_override("separation", 4)
	desc_box.add_child(med_row)
	med_btns.clear()
	var med_defs: Array[Dictionary] = [
		{"k": "bandage", "txt": "BANDAGE"},
		{"k": "splint", "txt": "SPLINT"},
		{"k": "antibiotics", "txt": "ANTIBIOTICS"},
		{"k": "electrolytes", "txt": "PAIN/ELEC"},
		{"k": "hand_warmer", "txt": "WARMER"},
	]
	for md in med_defs:
		var mk: String = String(md["k"])
		var mbtn := Button.new()
		mbtn.text = String(md["txt"])
		mbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mbtn.clip_text = true
		mbtn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		mbtn.custom_minimum_size = Vector2(0, 24)
		DetourUITheme.style_clean_button(mbtn, DetourUITheme.C_BONE, 9)
		mbtn.pressed.connect(func(): med_requested.emit(mk))
		mbtn.mouse_entered.connect(func(): item_hovered.emit(mk))
		mbtn.focus_entered.connect(func(): item_hovered.emit(mk))
		med_row.add_child(mbtn)
		med_btns[mk] = mbtn


func tick_ecg(delta: float) -> void:
	if ecg_strip != null:
		ecg_strip.phase += delta * ecg_strip.pulse_speed
		ecg_strip.queue_redraw()


func refresh(inventory: SurvivalInventory) -> void:
	if inventory == null:
		return
	var hp: float = inventory.health
	var cond_txt: String = "FINE"
	var cond_col: Color = DetourUITheme.C_FINE_GREEN
	var ecg_speed: float = 1.0
	if hp < 38.0:
		cond_txt = "DANGER"
		cond_col = DetourUITheme.C_DANGER_RED
		ecg_speed = 1.85
	elif hp < 72.0:
		cond_txt = "CAUTION"
		cond_col = DetourUITheme.C_CAUTION_AMBER
		ecg_speed = 1.35

	if ecg_status_lbl != null:
		ecg_status_lbl.text = "%s  (%.0f%%)" % [cond_txt, hp]
		ecg_status_lbl.add_theme_color_override("font_color", DetourUITheme.resolve_text_color(cond_col))
	if ecg_strip != null:
		ecg_strip.ecg_color = cond_col
		ecg_strip.pulse_speed = ecg_speed
	if ecg_vitals_lbl != null:
		ecg_vitals_lbl.text = "HUNGER %.0f%% · THIRST %.0f%%\nWARMTH %.0f%% · AWAKE %.0fh" % [inventory.hunger, inventory.thirst, inventory.warmth, inventory.hours_awake]
	if med_status_lbl != null:
		var aff: Array[String] = inventory.get_active_afflictions()
		if aff.is_empty():
			med_status_lbl.text = "BODY STATUS: NO ACTIVE INJURIES OR AILMENTS"
			med_status_lbl.add_theme_color_override("font_color", DetourUITheme.resolve_text_color(DetourUITheme.C_FINE_GREEN))
		else:
			med_status_lbl.text = "AFFLICTIONS: " + " · ".join(aff)
			med_status_lbl.add_theme_color_override("font_color", DetourUITheme.resolve_text_color(DetourUITheme.C_DANGER_RED))
	if med_btns.has("bandage"):
		(med_btns["bandage"] as Button).text = "BANDAGE (%d)" % inventory.bandages
		(med_btns["bandage"] as Button).disabled = (inventory.bandages <= 0)
	if med_btns.has("splint"):
		(med_btns["splint"] as Button).text = "SPLINT (%d)" % inventory.splints
		(med_btns["splint"] as Button).disabled = (inventory.splints <= 0)
	if med_btns.has("antibiotics"):
		(med_btns["antibiotics"] as Button).text = "ANTIBIO (%d)" % inventory.antibiotics
		(med_btns["antibiotics"] as Button).disabled = (inventory.antibiotics <= 0)
	if med_btns.has("electrolytes"):
		(med_btns["electrolytes"] as Button).text = "PAIN/EL (%d)" % inventory.electrolytes
		(med_btns["electrolytes"] as Button).disabled = (inventory.electrolytes <= 0)
	if med_btns.has("hand_warmer"):
		(med_btns["hand_warmer"] as Button).text = "WARMER (%d)" % inventory.hand_warmers
		(med_btns["hand_warmer"] as Button).disabled = (inventory.hand_warmers <= 0)
