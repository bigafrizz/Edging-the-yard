class_name HOAInspectionUI
extends CanvasLayer
## End-of-job HOA Inspection Clipboard UI showing millimeter stats, letter grade,
## payout/reputation breakdown, and dry-humor neighbor critiques.

var _panel: PanelContainer
var _grade_lbl: Label
var _metrics_lbl: Label
var _payout_lbl: Label
var _critiques_lbl: Label


func _ready() -> void:
	visible = false
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.06, 0.05, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -310
	_panel.offset_right = 310
	_panel.offset_top = -250
	_panel.offset_bottom = 250
	add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_panel.add_child(vb)

	var title := Label.new()
	title.text = "HOA PRECISION INSPECTION REPORT — 412 MAPLE CRESCENT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	vb.add_child(title)

	_grade_lbl = Label.new()
	_grade_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_grade_lbl.add_theme_font_size_override("font_size", 32)
	vb.add_child(_grade_lbl)

	_metrics_lbl = Label.new()
	_metrics_lbl.add_theme_font_size_override("font_size", 15)
	vb.add_child(_metrics_lbl)

	_payout_lbl = Label.new()
	_payout_lbl.add_theme_font_size_override("font_size", 16)
	_payout_lbl.modulate = Color(0.75, 0.98, 0.75)
	vb.add_child(_payout_lbl)

	_critiques_lbl = Label.new()
	_critiques_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_critiques_lbl.modulate = Color(0.95, 0.92, 0.80)
	vb.add_child(_critiques_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vb.add_child(btn_row)

	var shop_btn := Button.new()
	shop_btn.text = "Open Truck Shop & Contracts"
	shop_btn.pressed.connect(func():
		visible = false
		EventBus.open_shop_requested.emit()
	)
	btn_row.add_child(shop_btn)

	var retry_btn := Button.new()
	retry_btn.text = "Edge This Yard Again"
	retry_btn.pressed.connect(func():
		visible = false
		EventBus.restart_yard_requested.emit()
	)
	btn_row.add_child(retry_btn)


func show_report(report: Dictionary) -> void:
	_grade_lbl.text = "GRADE %s  (%.1f%%)" % [String(report.get("grade", "D")), float(report.get("overall_pct", 0.0))]
	_metrics_lbl.text = (
		"Overgrowth Cleared: %.1f%%\n"
		+ "Line Straightness: %.1f%%  (Avg Seam Offset: ±%.1f mm)\n"
		+ "Trench Depth Consistency: %.1f%%\n"
		+ "Turf Preservation (No Scalping): %.1f%%\n"
		+ "Property & Concrete Care: %.1f%%"
	) % [
		float(report.get("clearance_pct", 0.0)),
		float(report.get("straightness_pct", 0.0)),
		float(report.get("mean_error_mm", 0.0)),
		float(report.get("depth_pct", 0.0)),
		float(report.get("turf_pct", 0.0)),
		float(report.get("property_pct", 0.0)),
	]
	var rep_sign := "+" if int(report.get("rep_delta", 0)) >= 0 else ""
	_payout_lbl.text = "Net Payout: $%d   |   HOA Rep: %s%d   |   New Balance: $%d" % [
		int(report.get("payout", 0)),
		rep_sign,
		int(report.get("rep_delta", 0)),
		CareerState.cash,
	]
	var lines: Array = report.get("critiques", [])
	_critiques_lbl.text = "Mrs. Henderson's Notes:\n- " + "\n- ".join(lines)
	visible = true
