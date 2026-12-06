class_name StringTrimmer
extends ToolBase
## 2-Stroke Gas String Trimmer turned vertically for curved walkways and flowerbed edges.
## Features pull-cord start, choke, fuel burn, nylon line wear on concrete, and bump-feed [F].

var engine: EngineComponent = EngineComponent.new()
var line_length: float = 100.0 # Active nylon string length (0..100%)
var spare_spool: float = 240.0 # Reserve nylon inside spool head
var tilt_angle_deg: float = 85.0 # 65..90 deg vertical edging angle

var _head_node: Node3D
var _spark_sfx_cd: float = 0.0


func _init() -> void:
	tool_id = "string_trimmer"
	display_name = "2-Stroke String Trimmer"
	is_steel_blade = false
	engine.is_four_stroke = false
	engine.fuel_burn_idle = 0.25
	engine.fuel_burn_full = 1.55


func _build_viewmodel() -> void:
	var shaft := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.016
	sc.bottom_radius = 0.016
	sc.height = 0.95
	var alum := StandardMaterial3D.new()
	alum.albedo_color = Color(0.72, 0.74, 0.77)
	alum.metallic = 0.6
	sc.material = alum
	shaft.mesh = sc
	shaft.rotation_degrees = Vector3(58.0, 0.0, 0.0)
	add_child(shaft)

	var guard := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.22, 0.06, 0.12)
	var orange := StandardMaterial3D.new()
	orange.albedo_color = Color(0.88, 0.34, 0.10)
	gm.material = orange
	guard.mesh = gm
	guard.position = Vector3(0.0, -0.25, -0.44)
	add_child(guard)

	_head_node = Node3D.new()
	_head_node.position = Vector3(0.0, -0.30, -0.46)
	var spool := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.055
	sm.bottom_radius = 0.055
	sm.height = 0.05
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.15, 0.16, 0.18)
	sm.material = black
	spool.mesh = sm
	_head_node.add_child(spool)

	var line_mesh := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.26, 0.006, 0.006)
	var nylon := StandardMaterial3D.new()
	nylon.albedo_color = Color(0.95, 0.85, 0.15)
	lm.material = nylon
	line_mesh.mesh = lm
	_head_node.add_child(line_mesh)
	add_child(_head_node)


func on_pull_cord() -> void:
	var res := engine.pull_cord()
	SynthAudio.play_pull_cord(bool(res["started"]))
	apply_kickback(0.28)
	EventBus.status_toast.emit(String(res["message"]), "info" if res["started"] else "warn")


func on_toggle_choke() -> void:
	var state := engine.toggle_choke()
	EventBus.status_toast.emit("Choke %s" % ("ON (Cold Start)" if state else "OFF (Run)"), "info")


func on_bump_feed() -> void:
	if not engine.is_running:
		EventBus.status_toast.emit("Start the trimmer [R] to bump-feed line.", "warn")
		return
	if spare_spool <= 1.0:
		EventBus.status_toast.emit("Nylon spool is empty! Respool at the truck.", "danger")
		return
	var needed := 100.0 - line_length
	if needed < 5.0:
		EventBus.status_toast.emit("Line is already full length.", "info")
		return
	var feed := minf(needed, spare_spool)
	line_length += feed
	spare_spool -= feed
	SynthAudio.play_bump_feed()
	apply_kickback(0.15)
	EventBus.status_toast.emit("Bump-fed fresh nylon line (%.0f%% reserve)." % spare_spool, "info")


func adjust_setting(step_dir: int) -> void:
	tilt_angle_deg = clampf(tilt_angle_deg + float(step_dir) * 5.0, 65.0, 90.0)


func refill_consumables() -> String:
	engine.refuel()
	line_length = 100.0
	spare_spool = 240.0
	return "Refueled 2-stroke tank & loaded fresh nylon spool."


func tick_tool(delta: float, primary_held: bool, _primary_just_pressed: bool, aim_world_pos: Vector3, has_aim_hit: bool, splines: Array, hazards: Array) -> void:
	var throttle := 1.0 if primary_held else 0.0
	engine.step(delta, throttle)
	SynthAudio.set_engine_state(engine.is_running, engine.rpm, false)
	_spark_sfx_cd = maxf(0.0, _spark_sfx_cd - delta)

	if _head_node != null:
		_head_node.rotation_degrees.z = tilt_angle_deg
		if engine.is_running:
			_head_node.rotate_y(delta * (8.0 + engine.rpm * 48.0))

	if not engine.is_running or engine.rpm < 0.35 or not has_aim_hit:
		return
	if line_length <= 5.0:
		if primary_held and _spark_sfx_cd <= 0.0:
			_spark_sfx_cd = 1.2
			EventBus.status_toast.emit("Nylon line worn down! Press [F] to bump-feed.", "warn")
		return

	var cut_radius := lerpf(0.06, 0.14, line_length / 100.0)
	var target_depth := lerpf(0.45, 0.85, (tilt_angle_deg - 65.0) / 25.0)
	var power := engine.rpm * delta * 3.8 * (line_length / 100.0)

	for h in hazards:
		if h.check_tool_hit(aim_world_pos, cut_radius * 0.7):
			line_length = maxf(0.0, line_length - 22.0)

	for s in splines:
		var res: Dictionary = s.apply_cut(aim_world_pos, cut_radius, target_depth, power, false)
		if float(res["grass_cut"]) > 0.005:
			emit_grass_fx(aim_world_pos)
			line_length = maxf(0.0, line_length - delta * 1.4)
		if bool(res["hit_concrete"]):
			# Concrete shreds nylon line rapidly
			line_length = maxf(0.0, line_length - delta * 18.0)
			if _spark_sfx_cd <= 0.0:
				_spark_sfx_cd = 0.25
				SynthAudio.play_bump_feed()
		if float(res["kickback"]) > 0.0:
			var kb := float(res["kickback"]) * 0.65
			engine.apply_load_bog(0.25)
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
		"wear_label": "Nylon Line (%.0f%% res)" % spare_spool,
		"wear_pct": line_length,
		"setting_label": "Head Tilt",
		"setting_value": "%.0f deg" % tilt_angle_deg,
		"hint": "R: Pull-Cord | C: Choke | F: Bump-Feed | Scroll: Tilt | LMB: Rev",
	}
