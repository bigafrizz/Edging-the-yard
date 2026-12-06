class_name FirstPersonController
extends CharacterBody3D
## First-person 3D landscaper controller with realistic arm's-length ground tool tracking,
## RMB Precision Tool Sweep (locks camera POV so mouse sweeps the trimmer head Left/Right & In/Out),
## camera kickback recoil, and service truck interaction [E].

const WALK_SPEED := 3.4
const SPRINT_SPEED := 5.6
const FOCUS_SPEED := 1.55
const GRAVITY := 18.0
const MOUSE_SENS := 0.0022
const SWEEP_SENS := 0.0018
const NORMAL_FOV := 74.0
const FOCUS_FOV := 62.0

const MIN_REACH_M := 0.75
const DEFAULT_REACH_M := 1.25
const MAX_REACH_M := 1.65
const MAX_LATERAL_SWEEP_M := 0.65

var head: Node3D
var camera: Camera3D
var tool_manager: ToolManager
var aim_marker: MeshInstance3D

var _yaw: float = 0.0
var _pitch: float = -0.35
var _recoil_pitch: float = 0.0
var _recoil_yaw: float = 0.0
var _controls_enabled: bool = true

## Independent tool head offset in player horizontal space:
## x = left/right sweep [-0.65 .. +0.65 m], y = forward reach [0.75 .. 1.65 m]
var _tool_sweep: Vector2 = Vector2(0.0, DEFAULT_REACH_M)

var splines_ref: Array = []
var hazards_ref: Array = []
var interactables_ref: Array = []


func _ready() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.30
	cap.height = 1.72
	col.shape = cap
	col.position = Vector3(0.0, 0.86, 0.0)
	add_child(col)

	head = Node3D.new()
	head.position = Vector3(0.0, 1.56, 0.0)
	add_child(head)

	camera = Camera3D.new()
	camera.fov = NORMAL_FOV
	camera.near = 0.05
	camera.far = 160.0
	head.add_child(camera)

	tool_manager = ToolManager.new()
	camera.add_child(tool_manager)

	# Ground alignment ring directly under the active trimmer/blade contact point
	aim_marker = MeshInstance3D.new()
	var ring := CylinderMesh.new()
	ring.top_radius = 0.045
	ring.bottom_radius = 0.045
	ring.height = 0.008
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.92, 0.35, 0.72)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material = rmat
	aim_marker.mesh = ring
	aim_marker.top_level = true
	aim_marker.visible = false
	add_child(aim_marker)

	EventBus.kickback_triggered.connect(_on_kickback)


func set_controls_enabled(enabled: bool) -> void:
	_controls_enabled = enabled
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if enabled else Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and _controls_enabled and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if not _controls_enabled:
		return
	if event is InputEventMouseButton and event.pressed and DisplayServer.get_name() != "headless":
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion:
		if Input.is_action_pressed("precision_focus"):
			# Precision Sweep Mode: lock camera POV steady and sweep the tool head directly!
			_tool_sweep.x = clampf(_tool_sweep.x + event.relative.x * SWEEP_SENS, -MAX_LATERAL_SWEEP_M, MAX_LATERAL_SWEEP_M)
			_tool_sweep.y = clampf(_tool_sweep.y - event.relative.y * SWEEP_SENS, MIN_REACH_M, MAX_REACH_M)
		else:
			_yaw -= event.relative.x * MOUSE_SENS
			_pitch = clampf(_pitch - event.relative.y * MOUSE_SENS, -1.42, 1.15)


func _physics_process(delta: float) -> void:
	if not _controls_enabled:
		return

	# Smooth recoil recovery
	_recoil_pitch = lerpf(_recoil_pitch, 0.0, minf(1.0, delta * 10.0))
	_recoil_yaw = lerpf(_recoil_yaw, 0.0, minf(1.0, delta * 10.0))
	rotation.y = _yaw + _recoil_yaw
	head.rotation.x = clampf(_pitch + _recoil_pitch, -1.45, 1.2)

	var precision_focus := Input.is_action_pressed("precision_focus")
	var crouch_held := Input.is_action_pressed("crouch")
	var target_head_y := 1.08 if crouch_held else 1.56
	head.position.y = lerpf(head.position.y, target_head_y, minf(1.0, delta * 10.0))
	camera.fov = lerpf(camera.fov, FOCUS_FOV if precision_focus else NORMAL_FOV, minf(1.0, delta * 10.0))

	# Gently recenter lateral sweep when not holding RMB precision sweep
	if not precision_focus:
		_tool_sweep.x = lerpf(_tool_sweep.x, 0.0, minf(1.0, delta * 6.0))

	# Movement
	var input_vec := Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_forward", "move_back")
	)
	var dir := (transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()
	var speed := FOCUS_SPEED if precision_focus else (SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED)
	if crouch_held:
		speed *= 0.65

	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	if global_position.y < -2.0:
		global_position = Vector3(-4.2, 0.25, 7.6)
		velocity = Vector3.ZERO

	# Tool switching & actions
	tool_manager.handle_slot_input()

	# Compute realistic arm's-length ground contact point (works seamlessly while standing!)
	var aim_hit := _compute_tool_ground_target(precision_focus)
	var has_hit := bool(aim_hit["hit"])
	var hit_pos: Vector3 = aim_hit["position"]
	aim_marker.visible = has_hit and (precision_focus or Input.is_action_pressed("tool_primary"))
	if has_hit:
		aim_marker.global_position = hit_pos + Vector3(0.0, 0.015, 0.0)

	tool_manager.tick_active_tool(
		delta,
		Vector2(velocity.x, velocity.z).length(),
		precision_focus,
		hit_pos,
		has_hit,
		splines_ref,
		hazards_ref
	)

	_check_interactables()


func _compute_tool_ground_target(precision_focus: bool) -> Dictionary:
	# Only lift the tool off the ground when the player looks high up at the sky
	if not precision_focus and _pitch > 0.35:
		return {"hit": false, "position": Vector3.ZERO}

	var flat_forward := -global_transform.basis.z
	flat_forward.y = 0.0
	flat_forward = flat_forward.normalized()
	var flat_right := global_transform.basis.x
	flat_right.y = 0.0
	flat_right = flat_right.normalized()

	var reach := _tool_sweep.y
	if not precision_focus:
		# When standing and looking down at the curb, subtly adjust reach within realistic arm's length [0.80 .. 1.65m]
		var cam_fwd := -camera.global_transform.basis.z
		if cam_fwd.y < -0.15:
			var t := -camera.global_position.y / cam_fwd.y
			var horiz_dist := Vector2(cam_fwd.x * t, cam_fwd.z * t).length()
			reach = clampf(horiz_dist, MIN_REACH_M, MAX_REACH_M)
		else:
			reach = DEFAULT_REACH_M
		_tool_sweep.y = lerpf(_tool_sweep.y, reach, 0.25)
		reach = _tool_sweep.y

	var ground_pos := Vector3(global_position.x, 0.0, global_position.z) + flat_forward * reach + flat_right * _tool_sweep.x
	return {"hit": true, "position": ground_pos}


func _check_interactables() -> void:
	var best_prompt := ""
	var best_obj = null
	var best_dist := 2.9
	for obj in interactables_ref:
		if not is_instance_valid(obj):
			continue
		var d := global_position.distance_to(obj.global_position)
		if d < best_dist:
			best_dist = d
			best_obj = obj
			best_prompt = obj.get_prompt_text()
	EventBus.interaction_prompt_changed.emit(best_prompt)
	if best_obj != null and Input.is_action_just_pressed("interact"):
		best_obj.interact(self)


func _on_kickback(intensity: float, reason: String) -> void:
	_recoil_pitch += 0.14 * intensity
	_recoil_yaw += randf_range(-0.08, 0.08) * intensity
	EventBus.status_toast.emit("Kickback! Struck %s" % reason, "warn")
