class_name ManualEdger
extends ToolBase
## Starter tool: tempered steel half-moon step edger.
## Zero fuel, zero sparks, surgical millimeter precision, slower plunge-cut cadence.

var _plunge_cooldown: float = 0.0
var _plunge_anim: float = 0.0
var _depth_level: float = 0.85

var _shaft_node: Node3D
var _head_root: Node3D


func _init() -> void:
	tool_id = "manual_edger"
	display_name = "Half-Moon Step Edger"
	is_steel_blade = false


func _build_viewmodel() -> void:
	var t_handle := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.22, 0.032, 0.032)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.55, 0.36, 0.18)
	tm.material = wood
	t_handle.mesh = tm
	add_child(t_handle)

	_shaft_node = Node3D.new()
	_shaft_node.top_level = true
	var shaft_mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.017
	cyl.bottom_radius = 0.017
	cyl.height = 1.0
	cyl.material = wood
	shaft_mesh.mesh = cyl
	_shaft_node.add_child(shaft_mesh)
	add_child(_shaft_node)

	_head_root = Node3D.new()
	_head_root.top_level = true
	var blade := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(0.014, 0.12, 0.22)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.56, 0.60, 0.65)
	steel.metallic = 0.78
	steel.roughness = 0.30
	bmesh.material = steel
	blade.mesh = bmesh
	blade.position = Vector3(0.0, 0.05, 0.0)
	_head_root.add_child(blade)
	add_child(_head_root)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		if _shaft_node != null:
			_shaft_node.visible = visible
		if _head_root != null:
			_head_root.visible = visible


func adjust_setting(step_dir: int) -> void:
	_depth_level = clampf(_depth_level + float(step_dir) * 0.1, 0.45, 1.0)


func tick_tool(delta: float, _primary_held: bool, primary_just_pressed: bool, aim_world_pos: Vector3, has_aim_hit: bool, splines: Array, hazards: Array) -> void:
	SynthAudio.set_engine_state(false, 0.0, false)
	_plunge_cooldown = maxf(0.0, _plunge_cooldown - delta)
	_plunge_anim = lerpf(_plunge_anim, 0.0, minf(1.0, delta * 12.0))

	update_grounded_rig(_shaft_node, _head_root, aim_world_pos, has_aim_hit, 0.06, _plunge_anim * 0.055)
	if _head_root != null:
		var cam := get_parent() as Camera3D
		if cam != null:
			_head_root.rotation.y = cam.global_rotation.y

	if primary_just_pressed and _plunge_cooldown <= 0.0 and has_aim_hit:
		_plunge_cooldown = 0.28
		_plunge_anim = 1.0
		SynthAudio.play_plunge_cut()

		for h in hazards:
			h.check_tool_hit(aim_world_pos, 0.08)

		for s in splines:
			var res: Dictionary = s.apply_cut(aim_world_pos, 0.14, _depth_level, 0.95, false)
			if float(res["grass_cut"]) > 0.01:
				emit_grass_fx(aim_world_pos)
			if float(res["kickback"]) > 0.0:
				apply_kickback(float(res["kickback"]) * 0.45)
				EventBus.kickback_triggered.emit(float(res["kickback"]) * 0.45, String(res["kickback_reason"]))


func get_telemetry() -> Dictionary:
	return {
		"tool_id": tool_id,
		"display_name": display_name,
		"has_engine": false,
		"running": false,
		"rpm": 0.0,
		"fuel": 100.0,
		"choke": false,
		"wear_label": "Edge",
		"wear_pct": 100.0,
		"setting_label": "Plunge Depth",
		"setting_value": "%.1f cm" % (_depth_level * 4.5),
		"hint": "LMB: Plunge Cut | Scroll: Depth | RMB: Precision Focus",
	}
