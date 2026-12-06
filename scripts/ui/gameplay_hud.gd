class_name GameplayHUD
extends CanvasLayer
## Diegetic-inspired precision HUD: RPM bar, fuel, choke badge, blade/spool wear,
## cut depth/angle readout, yard completion %, interaction prompt, radio, and toasts.

var _tool_title: Label
var _engine_status: Label
var _rpm_bar: ProgressBar
var _fuel_bar: ProgressBar
var _wear_label: Label
var _wear_bar: ProgressBar
var _setting_label: Label
var _hint_label: Label
var _progress_label: Label
var _cash_rep_label: Label
var _radio_label: Label
var _prompt_label: Label
var _toast_label: Label
var _toast_timer: float = 0.0


func _ready() -> void:
	_build_ui()
	EventBus.tool_telemetry_updated.connect(_on_telemetry)
	EventBus.interaction_prompt_changed.connect(_on_prompt)
	EventBus.status_toast.connect(_on_toast)
	EventBus.radio_changed.connect(_on_radio)
	EventBus.yard_progress_updated.connect(_on_progress)


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_label.visible = false


func _build_ui() -> void:
	# Crosshair dot
	var cross := ColorRect.new()
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cross.color = Color(1.0, 1.0, 1.0, 0.85)
	cross.custom_minimum_size = Vector2(4, 4)
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.offset_left = -2
	cross.offset_top = -2
	cross.offset_right = 2
	cross.offset_bottom = 2
	add_child(cross)

	# Top-left yard status & career panel
	var top_panel := PanelContainer.new()
	top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_panel.position = Vector2(18, 16)
	top_panel.custom_minimum_size = Vector2(360, 0)
	add_child(top_panel)

	var tv := VBoxContainer.new()
	top_panel.add_child(tv)

	var job_lbl := Label.new()
	job_lbl.text = "412 Maple Crescent — Mrs. Henderson"
	job_lbl.add_theme_font_size_override("font_size", 16)
	tv.add_child(job_lbl)

	_progress_label = Label.new()
	_progress_label.text = "Edges Cleared: 0.0%  |  [Tab] Truck Shop / Contracts"
	tv.add_child(_progress_label)

	_cash_rep_label = Label.new()
	_update_career_header()
	tv.add_child(_cash_rep_label)

	_radio_label = Label.new()
	_radio_label.text = "Radio: OFF"
	_radio_label.modulate = Color(0.82, 0.88, 0.96)
	tv.add_child(_radio_label)

	# Center-bottom interaction prompt & toast
	_prompt_label = Label.new()
	_prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_label.offset_left = -260
	_prompt_label.offset_right = 260
	_prompt_label.offset_top = -125
	_prompt_label.offset_bottom = -95
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 18)
	_prompt_label.visible = false
	add_child(_prompt_label)

	_toast_label = Label.new()
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_label.offset_left = -320
	_toast_label.offset_right = 320
	_toast_label.offset_top = 26
	_toast_label.offset_bottom = 60
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 17)
	_toast_label.visible = false
	add_child(_toast_label)

	# Bottom-right mechanical tool telemetry panel
	var tool_panel := PanelContainer.new()
	tool_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	tool_panel.offset_left = -370
	tool_panel.offset_right = -18
	tool_panel.offset_top = -235
	tool_panel.offset_bottom = -18
	add_child(tool_panel)

	var bv := VBoxContainer.new()
	tool_panel.add_child(bv)

	_tool_title = Label.new()
	_tool_title.text = "Tool"
	_tool_title.add_theme_font_size_override("font_size", 18)
	bv.add_child(_tool_title)

	_engine_status = Label.new()
	_engine_status.text = "Engine: OFF"
	bv.add_child(_engine_status)

	_rpm_bar = _make_bar("RPM")
	bv.add_child(_rpm_bar)

	_fuel_bar = _make_bar("Fuel")
	bv.add_child(_fuel_bar)

	_wear_label = Label.new()
	_wear_label.text = "Blade / Line"
	bv.add_child(_wear_label)

	_wear_bar = _make_bar("Wear")
	bv.add_child(_wear_bar)

	_setting_label = Label.new()
	_setting_label.text = "Depth / Angle: --"
	bv.add_child(_setting_label)

	_hint_label = Label.new()
	_hint_label.text = "[1] Step Edger  [2] Trimmer  [3] Steel Edger"
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.modulate = Color(0.85, 0.88, 0.85)
	bv.add_child(_hint_label)


func _make_bar(_name: String) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	bar.custom_minimum_size = Vector2(320, 18)
	return bar


func _update_career_header() -> void:
	if _cash_rep_label != null:
		_cash_rep_label.text = "Cash: $%d  |  HOA Rep: %d" % [CareerState.cash, CareerState.hoa_reputation]


func _on_telemetry(d: Dictionary) -> void:
	_tool_title.text = "%s  [1/2/3]" % String(d.get("display_name", "Tool"))
	var has_eng := bool(d.get("has_engine", false))
	_rpm_bar.visible = has_eng
	_fuel_bar.visible = has_eng
	if has_eng:
		var run_str := "RUNNING" if bool(d.get("running", false)) else "STOPPED (Press R)"
		var choke_str := "CHOKE ON" if bool(d.get("choke", false)) else "CHOKE OFF"
		_engine_status.text = "Engine: %s | %s" % [run_str, choke_str]
		_rpm_bar.value = float(d.get("rpm", 0.0)) * 100.0
		_fuel_bar.value = float(d.get("fuel", 0.0))
	else:
		_engine_status.text = "Manual Precision Tool (No Fuel)"

	_wear_label.text = "%s: %.0f%%" % [String(d.get("wear_label", "Wear")), float(d.get("wear_pct", 100.0))]
	_wear_bar.value = float(d.get("wear_pct", 100.0))
	_setting_label.text = "%s: %s" % [String(d.get("setting_label", "Setting")), String(d.get("setting_value", "--"))]
	_hint_label.text = String(d.get("hint", ""))
	_update_career_header()


func _on_prompt(text: String) -> void:
	_prompt_label.text = text
	_prompt_label.visible = not text.is_empty()


func _on_toast(message: String, severity: String) -> void:
	_toast_label.text = message
	if severity == "danger":
		_toast_label.modulate = Color(1.0, 0.42, 0.38)
	elif severity == "warn":
		_toast_label.modulate = Color(1.0, 0.85, 0.35)
	else:
		_toast_label.modulate = Color(0.76, 0.98, 0.78)
	_toast_label.visible = true
	_toast_timer = 3.2


func _on_radio(station_name: String, track_title: String) -> void:
	_radio_label.text = "Radio: %s — %s" % [station_name, track_title]


func _on_progress(ratio: float) -> void:
	_progress_label.text = "Edges Cleared: %.1f%%  |  [Tab] Truck Shop" % (ratio * 100.0)
