class_name ToolManager
extends Node3D
## Manages owned edging tools, slot switching [1/2/3], consumable refills, and active cutting ticks.

var _tools: Dictionary = {}
var active_tool: ToolBase = null


func _ready() -> void:
	_spawn_tool("manual_edger", ManualEdger.new())
	_spawn_tool("string_trimmer", StringTrimmer.new())
	_spawn_tool("gas_blade_edger", GasBladeEdger.new())
	equip_tool("string_trimmer")


func _spawn_tool(id: String, inst: ToolBase) -> void:
	inst.visible = false
	add_child(inst)
	_tools[id] = inst


func equip_tool(tool_id: String) -> bool:
	if not CareerState.owns_tool(tool_id):
		var item: Dictionary = CareerState.tool_catalog.get(tool_id, {})
		EventBus.status_toast.emit("Unlock %s in the Truck Shop [Tab] first!" % String(item.get("name", tool_id)), "warn")
		return false
	if not _tools.has(tool_id):
		return false

	if active_tool != null:
		active_tool.visible = false
	active_tool = _tools[tool_id]
	active_tool.visible = true
	EventBus.tool_changed.emit(active_tool.tool_id, active_tool.display_name)
	EventBus.tool_telemetry_updated.emit(active_tool.get_telemetry())
	return true


func handle_slot_input() -> void:
	if Input.is_action_just_pressed("slot_1"):
		equip_tool("manual_edger")
	elif Input.is_action_just_pressed("slot_2"):
		equip_tool("string_trimmer")
	elif Input.is_action_just_pressed("slot_3"):
		equip_tool("gas_blade_edger")

	if active_tool == null:
		return
	if Input.is_action_just_pressed("pull_cord"):
		active_tool.on_pull_cord()
	if Input.is_action_just_pressed("toggle_choke"):
		active_tool.on_toggle_choke()
	if Input.is_action_just_pressed("bump_feed"):
		active_tool.on_bump_feed()
	if Input.is_action_just_pressed("depth_up"):
		active_tool.adjust_setting(1)
	if Input.is_action_just_pressed("depth_down"):
		active_tool.adjust_setting(-1)


func tick_active_tool(delta: float, move_speed: float, precision_focus: bool, aim_world_pos: Vector3, has_aim_hit: bool, splines: Array, hazards: Array) -> void:
	if active_tool == null:
		return
	active_tool.update_viewmodel_motion(delta, move_speed, precision_focus)
	active_tool.tick_tool(
		delta,
		Input.is_action_pressed("tool_primary"),
		Input.is_action_just_pressed("tool_primary"),
		aim_world_pos,
		has_aim_hit,
		splines,
		hazards
	)
	EventBus.tool_telemetry_updated.emit(active_tool.get_telemetry())


func refill_all_tools() -> String:
	var msg := "Serviced all tools at truck."
	if active_tool != null:
		msg = active_tool.refill_consumables()
	for id in _tools:
		var t: ToolBase = _tools[id]
		if t != active_tool:
			t.refill_consumables()
	return msg
