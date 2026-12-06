class_name FirstPersonController
extends CharacterBody3D
## First-person 3D landscaper controller with Precision Sightline Focus [RMB],
## camera kickback recoil, tool aiming raycast, and service truck interaction [E].

const WALK_SPEED := 3.4
const SPRINT_SPEED := 5.6
const FOCUS_SPEED := 1.45
const GRAVITY := 18.0
const MOUSE_SENS := 0.0022
const NORMAL_FOV := 74.0
const FOCUS_FOV := 54.0

var head: Node3D
var camera: Camera3D
var tool_manager: ToolManager
var aim_marker: MeshInstance3D

var _yaw: float = 0.0
var _pitch: float = -0.35
var _recoil_pitch: float = 0.0
var _recoil_yaw: float = 0.0
var _controls_enabled: bool = true

var splines_ref: Array = []
var hazards_ref: Array = []
var interactables_ref: Array = []


func _ready() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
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

	# Subtle ground sightline ring so millimeter curb alignment feels tactile & readable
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


func _unhandled_input(event: InputEvent) -> void:
	if not _controls_enabled:
		return
	if event is InputEventMouseMotion:
		var focus_mult := 0.55 if Input.is_action_pressed("precision_focus") else 1.0
		_yaw -= event.relative.x * MOUSE_SENS * focus_mult
		_pitch = clampf(_pitch - event.relative.y * MOUSE_SENS * focus_mult, -1.42, 1.15)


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

	# Tool switching & actions
	tool_manager.handle_slot_input()

	# Raycast from camera to ground for edging contact point
	var aim_hit := _raycast_ground(3.2)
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


func _raycast_ground(max_dist: float) -> Dictionary:
	var origin := camera.global_position
	var forward := -camera.global_transform.basis.z
	# Intersect ground plane y = 0.0 cleanly for reliable curb cutting even on thin strips
	if forward.y < -0.05:
		var t := -origin.y / forward.y
		if t > 0.25 and t <= max_dist:
			return {"hit": true, "position": origin + forward * t}
	return {"hit": false, "position": Vector3.ZERO}


func _check_interactables() -> void:
	var best_prompt := ""
	var best_obj = null
	var best_dist := 2.6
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
