class_name ManualEdger
extends ToolBase
## Starter tool: tempered steel half-moon step edger.
## Zero fuel, zero sparks, surgical millimeter precision, slower plunge-cut cadence.

var _plunge_cooldown: float = 0.0
var _plunge_anim: float = 0.0
var _depth_level: float = 0.85


func _init() -> void:
	tool_id = "manual_edger"
	display_name = "Half-Moon Step Edger"
	is_steel_blade = false


func _build_viewmodel() -> void:
	var shaft := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.018
	cyl.bottom_radius = 0.018
	cyl.height = 0.85
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.55, 0.36, 0.18)
	cyl.material = wood
	shaft.mesh = cyl
	shaft.rotation_degrees = Vector3(48.0, 0.0, 0.0)
	add_child(shaft)

	var blade := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(0.20, 0.11, 0.012)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.52, 0.56, 0.60)
	steel.metallic = 0.75
	steel.roughness = 0.32
	bmesh.material = steel
	blade.mesh = bmesh
	blade.position = Vector3(0.0, -0.32, -0.36)
	add_child(blade)


func adjust_setting(step_dir: int) -> void:
	_depth_level = clampf(_depth_level + float(step_dir) * 0.1, 0.45, 1.0)


func tick_tool(delta: float, _primary_held: bool, primary_just_pressed: bool, aim_world_pos: Vector3, has_aim_hit: bool, splines: Array, hazards: Array) -> void:
	SynthAudio.set_engine_state(false, 0.0, false)
	_plunge_cooldown = maxf(0.0, _plunge_cooldown - delta)
	_plunge_anim = lerpf(_plunge_anim, 0.0, minf(1.0, delta * 12.0))
	rotation_degrees.x = -_plunge_anim * 16.0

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
