class_name StringTrimmer
extends ToolBase
## 2-Stroke Gas String Trimmer turned vertically for curved walkways and flowerbed edges.
## Features pull-cord start, choke, fuel burn, nylon line wear on concrete, and bump-feed [F].

var engine: EngineComponent = EngineComponent.new()
var line_length: float = 100.0 # Active nylon string length (0..100%)
var spare_spool: float = 240.0 # Reserve nylon inside spool head
var tilt_angle_deg: float = 85.0 # 65..90 deg vertical edging angle

var _shaft_node: Node3D
var _head_root: Node3D
var _spinner_node: Node3D
var _line_mesh: MeshInstance3D
var _blur_disc: MeshInstance3D
var _spark_sfx_cd: float = 0.0
var _off_hint_cd: float = 0.0


func _init() -> void:
	tool_id = "string_trimmer"
	display_name = "2-Stroke String Trimmer"
	is_steel_blade = false
	engine.is_four_stroke = false
	engine.fuel_burn_idle = 0.25
	engine.fuel_burn_full = 1.55


func _build_viewmodel() -> void:
	# Grip handle near player's right hand
	var handle := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.06, 0.08, 0.22)
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.14, 0.15, 0.17)
	hm.material = black
	handle.mesh = hm
	add_child(handle)

	# Dynamic full-length aluminum shaft spanning from hand down to ground head
	_shaft_node = Node3D.new()
	_shaft_node.top_level = true
	var shaft_mesh := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.015
	sc.bottom_radius = 0.015
	sc.height = 1.0
	var alum := StandardMaterial3D.new()
	alum.albedo_color = Color(0.74, 0.76, 0.79)
	alum.metallic = 0.65
	sc.material = alum
	shaft_mesh.mesh = sc
	_shaft_node.add_child(shaft_mesh)
	add_child(_shaft_node)

	# Grounded trimmer head + guard + spinning yellow nylon string
	_head_root = Node3D.new()
	_head_root.top_level = true

	var guard := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.24, 0.05, 0.14)
	var orange := StandardMaterial3D.new()
	orange.albedo_color = Color(0.90, 0.34, 0.08)
	gm.material = orange
	guard.mesh = gm
	guard.position = Vector3(0.0, 0.065, 0.06)
	_head_root.add_child(guard)

	_spinner_node = Node3D.new()
	var spool := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.055
	sm.bottom_radius = 0.055
	sm.height = 0.05
	sm.material = black
	spool.mesh = sm
	_spinner_node.add_child(spool)

	# Bright yellow dual nylon cutting strings
	_line_mesh = MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.32, 0.008, 0.008)
	var nylon := StandardMaterial3D.new()
	nylon.albedo_color = Color(1.0, 0.92, 0.12)
	nylon.emission_enabled = true
	nylon.emission = Color(0.85, 0.78, 0.08)
	nylon.emission_energy_multiplier = 0.5
	lm.material = nylon
	_line_mesh.mesh = lm
	_spinner_node.add_child(_line_mesh)

	# Spinning motion-blur disc so the active cutting plane is unmistakably visible on the grass
	_blur_disc = MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.16
	dm.bottom_radius = 0.16
	dm.height = 0.006
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(1.0, 0.92, 0.15, 0.35)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.material = dmat
	_blur_disc.mesh = dm
	_blur_disc.visible = false
	_spinner_node.add_child(_blur_disc)

	_head_root.add_child(_spinner_node)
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


func tick_tool(delta: float, primary_held: bool, primary_just_pressed: bool, aim_world_pos: Vector3, has_aim_hit: bool, splines: Array, hazards: Array) -> void:
	var throttle := 1.0 if primary_held else 0.0
	engine.step(delta, throttle)
	SynthAudio.set_engine_state(engine.is_running, engine.rpm, false)
	_spark_sfx_cd = maxf(0.0, _spark_sfx_cd - delta)
	_off_hint_cd = maxf(0.0, _off_hint_cd - delta)

	# Physically plant trimmer head at grass height on the ground aim point
	update_grounded_rig(_shaft_node, _head_root, aim_world_pos, has_aim_hit, 0.045, 0.0)

	if _head_root != null and _spinner_node != null:
		var cam := get_parent() as Camera3D
		if cam != null:
			_head_root.rotation.y = cam.global_rotation.y
		# Tilt head for edging (90 deg = flat horizontal sweep, 65..85 deg = angled edge trim)
		_spinner_node.rotation_degrees.z = 90.0 - tilt_angle_deg
		var line_scale := clampf(line_length / 100.0, 0.15, 1.0)
		if _line_mesh != null:
			_line_mesh.scale = Vector3(line_scale, 1.0, 1.0)
		if _blur_disc != null:
			_blur_disc.visible = engine.is_running and engine.rpm > 0.30 and line_length > 5.0
			_blur_disc.scale = Vector3(line_scale, 1.0, line_scale)
		if engine.is_running:
			_spinner_node.rotate_y(delta * (10.0 + engine.rpm * 58.0))

	if not engine.is_running:
		if primary_just_pressed and _off_hint_cd <= 0.0:
			_off_hint_cd = 1.6
			EventBus.status_toast.emit("Trimmer engine is OFF — press [R] twice to pull-start!", "warn")
		return

	if engine.rpm < 0.35 or not has_aim_hit:
		return
	if line_length <= 5.0:
		if primary_held and _spark_sfx_cd <= 0.0:
			_spark_sfx_cd = 1.2
			EventBus.status_toast.emit("Nylon line worn down! Press [F] to bump-feed.", "warn")
		return

	var cut_radius := lerpf(0.08, 0.16, line_length / 100.0)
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
		"hint": "R: Pull-Start | C: Choke | F: Bump-Feed | LMB: Rev | Hold RMB+Mouse: Sweep Head L/R | Esc: Quit",
	}
