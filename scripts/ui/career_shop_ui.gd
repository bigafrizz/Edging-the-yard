class_name CareerShopUI
extends CanvasLayer
## Truck & Garage Shop UI: buy Milestone 1 tool upgrades (4-Stroke Steel-Blade Edger),
## inspect locked Milestone 2/3 Hedge/Ladder/Pole-Saw/Manlift progression, and start contracts.

signal closed()

var _header_lbl: Label
var _tools_box: VBoxContainer
var _contracts_box: VBoxContainer


func _ready() -> void:
	visible = false
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.06, 0.08, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -430
	panel.offset_right = 430
	panel.offset_top = -290
	panel.offset_bottom = 290
	add_child(panel)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	panel.add_child(root_vb)

	_header_lbl = Label.new()
	_header_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_header_lbl.add_theme_font_size_override("font_size", 20)
	root_vb.add_child(_header_lbl)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 18)
	root_vb.add_child(cols)

	# Left column: Equipment Shop
	var left_scroll := ScrollContainer.new()
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(left_scroll)

	_tools_box = VBoxContainer.new()
	_tools_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tools_box.add_theme_constant_override("separation", 8)
	left_scroll.add_child(_tools_box)

	# Right column: Tiered Contracts
	var right_scroll := ScrollContainer.new()
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(right_scroll)

	_contracts_box = VBoxContainer.new()
	_contracts_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_contracts_box.add_theme_constant_override("separation", 8)
	right_scroll.add_child(_contracts_box)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 18)
	root_vb.add_child(footer)

	var close_btn := Button.new()
	close_btn.text = "Resume Yard [Tab / Esc]"
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	footer.add_child(close_btn)

	var quit_btn := Button.new()
	quit_btn.text = "Quit Game"
	quit_btn.pressed.connect(func():
		get_tree().quit()
	)
	footer.add_child(quit_btn)


func open_shop() -> void:
	refresh()
	visible = true


func refresh() -> void:
	_header_lbl.text = "TRUCK EQUIPMENT SHOP & CONTRACTS   |   Cash: $%d   |   HOA Rep: %d" % [
		CareerState.cash,
		CareerState.hoa_reputation,
	]

	for c in _tools_box.get_children():
		c.queue_free()
	var t_head := Label.new()
	t_head.text = "EQUIPMENT UPGRADES"
	t_head.add_theme_font_size_override("font_size", 16)
	_tools_box.add_child(t_head)

	for tool_id in CareerState.tool_catalog:
		var item: Dictionary = CareerState.tool_catalog[tool_id]
		var card := PanelContainer.new()
		var cv := VBoxContainer.new()
		card.add_child(cv)

		var name_lbl := Label.new()
		name_lbl.text = "%s — $%d (Rep %d)" % [String(item["name"]), int(item["price"]), int(item["rep_required"])]
		cv.add_child(name_lbl)

		var desc := Label.new()
		desc.text = String(item["description"])
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		desc.add_theme_font_size_override("font_size", 12)
		desc.modulate = Color(0.82, 0.85, 0.82)
		cv.add_child(desc)

		var btn := Button.new()
		if CareerState.owns_tool(tool_id):
			btn.text = "Owned (Key %d)" % int(item["slot"])
			btn.disabled = true
		else:
			var check := CareerState.can_purchase_tool(tool_id)
			btn.text = ("Buy for $%d" % int(item["price"])) if bool(check["ok"]) else String(check["reason"])
			btn.disabled = not bool(check["ok"])
			btn.pressed.connect(func():
				if CareerState.purchase_tool(tool_id):
					EventBus.status_toast.emit("Purchased %s! Press [%d] to equip." % [String(item["name"]), int(item["slot"])], "info")
					refresh()
			)
		cv.add_child(btn)
		_tools_box.add_child(card)

	for c in _contracts_box.get_children():
		c.queue_free()
	var c_head := Label.new()
	c_head.text = "TIERED HOA CONTRACTS"
	c_head.add_theme_font_size_override("font_size", 16)
	_contracts_box.add_child(c_head)

	for job in CareerState.contracts:
		var card := PanelContainer.new()
		var cv := VBoxContainer.new()
		card.add_child(cv)

		var jname := Label.new()
		jname.text = "%s\n%s — Base Pay $%d" % [String(job["title"]), String(job["tier"]), int(job["base_pay"])]
		cv.add_child(jname)

		var jdesc := Label.new()
		jdesc.text = String(job["summary"])
		jdesc.autowrap_mode = TextServer.AUTOWRAP_WORD
		jdesc.add_theme_font_size_override("font_size", 12)
		jdesc.modulate = Color(0.84, 0.86, 0.82)
		cv.add_child(jdesc)

		var best: Dictionary = CareerState.completed_jobs.get(String(job["id"]), {})
		if not best.is_empty():
			var bl := Label.new()
			bl.text = "Best HOA Grade: %s (%.1f%%)" % [String(best["best_grade"]), float(best["best_score"])]
			bl.modulate = Color(0.75, 0.96, 0.75)
			cv.add_child(bl)

		var btn := Button.new()
		if int(job["milestone"]) == 1:
			btn.text = "Start / Reset Contract"
			btn.pressed.connect(func():
				visible = false
				EventBus.restart_yard_requested.emit()
			)
		else:
			btn.text = "Coming in Milestone %d (Rep %d)" % [int(job["milestone"]), int(job["rep_required"])]
			btn.disabled = true
		cv.add_child(btn)
		_contracts_box.add_child(card)
