class_name GasBladeEdger
extends ToolBase
## 4-Stroke Walk-Behind Steel-Blade Edger (shop upgrade).
## Carves razor-sharp deep trenches along driveways/sidewalks, throws orange sparks on concrete,
## dulls blade on concrete contact, and kicks back sharply on hidden rocks/roots.

var engine: EngineComponent = EngineComponent.new()
var blade_sharpness: float = 100.0 # 0..100%
var depth_cm: float = 3.5 # 1.5..5.0 cm via scroll wheel

var _shaft_node: Node3D
var _head_root: Node3D
var _blade_disc: MeshInstance3D
var _spark_sfx_cd: float = 0.0
var _off_hint_cd: float = 0.0


func _init() -> void:
	tool_id = "gas_blade_edger"
	display_name = "4-Stroke Steel-Blade Edger"
	is_steel_blade = true
	engine.is_four_stroke = true
	engine.fuel_burn_idle = 0.30
	engine.fuel_burn_full = 1.95


func _build_viewmodel() -> void:
	var grip := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.18, 0.04, 0.05)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.15, 0.16, 0.18)
	gm.material = dark
	grip.mesh = gm
	add_child(grip)

	_shaft_node = Node3D.new()
	_shaft_node.top_level = true
	var shaft_mesh := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.018
	sc.bottom_radius = 0.018
	sc.height = 1.0
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.76, 0.14, 0.12)
	red.metallic = 0.35
	sc.material = red
	shaft_mesh.mesh = sc
	_shaft_node.add_child(shaft_mesh)
	add_child(_shaft_node)

	_head_root = Node3D.new()
	_head_root.top_level = true

	var guard := MeshInstance3D.new()
	var cgm := CylinderMesh.new()
	cgm.top_radius = 0.13
	cgm.bottom_radius = 0.13
	cgm.height = 0.045
	cgm.material = dark
	guard.mesh = cgm
	guard.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	guard.position = Vector3(0.0, 0.09, 0.0)
	_head_root.add_child(guard)

	_blade_disc = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.012, 0.25, 0.048)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.80, 0.82, 0.86)
	steel.metallic = 0.88
	steel.roughness = 0.22
	bm.material = steel
	_blade_disc.mesh = bm
	_blade_disc.position = Vector3(0.0, 0.08, 0.0)
	_head_root.add_child(_blade_disc)

	add_child(_head_root)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		if _shaft_node != null:
			_shaft_node.visible = visible
		if _head_root != null:
			_head_root.visible = visible


func on_pull_cord() -> void:
	var res := engine.pull_cord()
	SynthAudio.play_pull_cord(bool(res["started"]))
	apply_kickback(0.32)
	EventBus.status_toast.emit(String(res["message"]), "info" if res["started"] else "warn")


func on_toggle_choke() -> void:
	var state := engine.toggle_choke()
	EventBus.status_toast.emit("Choke %s" % ("ON (Cold Start)" if state else "OFF (Run)"), "info")


func adjust_setting(step_dir: int) -> void:
	depth_cm = clampf(depth_cm + float(step_dir) * 0.5, 1.5, 5.0)


func refill_consumables() -> String:
	engine.refuel()
	blade_sharpness = 100.0
	return "Refueled 4-stroke tank & swapped in a freshly sharpened steel blade."


func tick_tool(delta: float, primary_held: bool, primary_just_pressed: bool, aim_world_pos: Vector3, has_aim_hit: bool, splines: Array, hazards: Array) -> void:
	var throttle := 1.0 if primary_held else 0.0
	engine.step(delta, throttle)
	SynthAudio.set_engine_state(engine.is_running, engine.rpm, true)
	_spark_sfx_cd = maxf(0.0, _spark_sfx_cd - delta)
	_off_hint_cd = maxf(0.0, _off_hint_cd - delta)

	var sink_m := (depth_cm - 1.5) * 0.008
	update_grounded_rig(_shaft_node, _head_root, aim_world_pos, has_aim_hit, 0.04, sink_m)

	if _head_root != null:
		var cam := get_parent() as Camera3D
		if cam != null:
			_head_root.rotation.y = cam.global_rotation.y
	if _blade_disc != null and engine.is_running:
		_blade_disc.rotate_x(delta * (10.0 + engine.rpm * 58.0))

	if not engine.is_running:
		if primary_just_pressed and _off_hint_cd <= 0.0:
			_off_hint_cd = 1.6
			EventBus.status_toast.emit("Steel-Blade Edger is OFF — press [R] twice to pull-start!", "warn")
		return

	if engine.rpm < 0.35 or not has_aim_hit:
		return

	var sharpness_factor := lerpf(0.35, 1.0, blade_sharpness / 100.0)
	var target_depth := clampf((depth_cm - 1.0) / 3.5, 0.25, 1.0)
	var power := engine.rpm * delta * 5.2 * sharpness_factor

	for h in hazards:
		if h.check_tool_hit(aim_world_pos, 0.10):
			blade_sharpness = maxf(0.0, blade_sharpness - 15.0)
			apply_kickback(0.85)
			engine.apply_load_bog(0.45)

	for s in splines:
		var res: Dictionary = s.apply_cut(aim_world_pos, 0.11, target_depth, power, true)
		if float(res["grass_cut"]) > 0.005:
			emit_grass_fx(aim_world_pos)
			blade_sharpness = maxf(0.0, blade_sharpness - delta * 0.45)
		if bool(res["hit_concrete"]):
			emit_spark_fx(aim_world_pos)
			blade_sharpness = maxf(0.0, blade_sharpness - delta * 9.5)
			if _spark_sfx_cd <= 0.0:
				_spark_sfx_cd = 0.12
				SynthAudio.play_spark_hit()
		if float(res["kickback"]) > 0.0:
			var kb := float(res["kickback"]) * (1.25 - 0.25 * sharpness_factor)
			engine.apply_load_bog(0.42)
			apply_kickback(kb)
			SynthAudio.play_kickback_clank()
			EventBus.kickback_triggered.emit(kb, String(res["kickback_reason"]))


func get_telemetry() -> Dictionary:
	return {
		"tool_id": tool_id,
		"display_name": display_name,
		"has_engine": true,
		"running": engine.is_running,
		"rpm": engine.rpm,
		"fuel": engine.fuel,
		"choke": engine.choke_on,
		"wear_label": "Blade Sharpness",
		"wear_pct": blade_sharpness,
		"setting_label": "Cut Depth",
		"setting_value": "%.1f cm" % depth_cm,
		"hint": "R: Pull-Cord | C: Choke | Scroll: Depth | LMB: Rev | RMB: Sightline",
	}
