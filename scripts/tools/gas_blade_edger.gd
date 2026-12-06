class_name GasBladeEdger
extends ToolBase
## 4-Stroke Walk-Behind Steel-Blade Edger (shop upgrade).
## Carves razor-sharp deep trenches along driveways/sidewalks, throws orange sparks on concrete,
## dulls blade on concrete contact, and kicks back sharply on hidden rocks/roots.

var engine: EngineComponent = EngineComponent.new()
var blade_sharpness: float = 100.0 # 0..100%
var depth_cm: float = 3.5 # 1.5..5.0 cm via scroll wheel

var _blade_disc: MeshInstance3D
var _spark_sfx_cd: float = 0.0


func _init() -> void:
	tool_id = "gas_blade_edger"
	display_name = "4-Stroke Steel-Blade Edger"
	is_steel_blade = true
	engine.is_four_stroke = true
	engine.fuel_burn_idle = 0.30
	engine.fuel_burn_full = 1.95


func _build_viewmodel() -> void:
	var frame := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.14, 0.09, 0.52)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.76, 0.14, 0.12)
	red.metallic = 0.35
	fm.material = red
	frame.mesh = fm
	frame.position = Vector3(0.0, -0.22, -0.34)
	add_child(frame)

	var guard := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 0.13
	gm.bottom_radius = 0.13
	gm.height = 0.045
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.18, 0.19, 0.21)
	gm.material = dark
	guard.mesh = gm
	guard.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	guard.position = Vector3(-0.08, -0.28, -0.52)
	add_child(guard)

	_blade_disc = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.012, 0.24, 0.045)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.78, 0.80, 0.84)
	steel.metallic = 0.85
	steel.roughness = 0.25
	bm.material = steel
	_blade_disc.mesh = bm
	_blade_disc.position = Vector3(-0.08, -0.30, -0.52)
	add_child(_blade_disc)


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


func tick_tool(delta: float, primary_held: bool, _primary_just_pressed: bool, aim_world_pos: Vector3, has_aim_hit: bool, splines: Array, hazards: Array) -> void:
	var throttle := 1.0 if primary_held else 0.0
	engine.step(delta, throttle)
	SynthAudio.set_engine_state(engine.is_running, engine.rpm, true)
	_spark_sfx_cd = maxf(0.0, _spark_sfx_cd - delta)

	if _blade_disc != null and engine.is_running:
		_blade_disc.rotate_x(delta * (10.0 + engine.rpm * 55.0))

	if not engine.is_running or engine.rpm < 0.35 or not has_aim_hit:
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
