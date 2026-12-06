class_name YardHazard
extends Node3D
## Fragile yard obstacles near edges (pop-up sprinkler heads, ceramic garden gnomes).
## Clipping them with an active edging blade breaks them and incurs an HOA property penalty.

@export var hazard_name: String = "Pop-Up Sprinkler Head"
@export var penalty_cash: int = 25
@export var hit_radius_m: float = 0.24
@export var is_sprinkler: bool = true

var is_damaged: bool = false
var _mesh_node: MeshInstance3D
var _spray_particles: GPUParticles3D


func _ready() -> void:
	_build_visuals()


func _build_visuals() -> void:
	_mesh_node = MeshInstance3D.new()
	if is_sprinkler:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.045
		cyl.bottom_radius = 0.055
		cyl.height = 0.14
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.14, 0.15, 0.16)
		mat.roughness = 0.65
		cyl.material = mat
		_mesh_node.mesh = cyl
		_mesh_node.position = Vector3(0.0, 0.07, 0.0)
	else:
		# Stylized ceramic garden gnome (body + red pointed hat)
		var body := CapsuleMesh.new()
		body.radius = 0.11
		body.height = 0.36
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.78, 0.18, 0.16)
		mat.roughness = 0.35
		body.material = mat
		_mesh_node.mesh = body
		_mesh_node.position = Vector3(0.0, 0.19, 0.0)
	add_child(_mesh_node)


func check_tool_hit(world_pos: Vector3, tool_radius: float) -> bool:
	if is_damaged:
		return false
	var d := Vector2(world_pos.x - global_position.x, world_pos.z - global_position.z).length()
	if d <= hit_radius_m + tool_radius:
		trigger_damage()
		return true
	return false


func trigger_damage() -> void:
	if is_damaged:
		return
	is_damaged = true
	if _mesh_node != null:
		if is_sprinkler:
			_mesh_node.rotation_degrees.z = 32.0
			_spawn_water_geyser()
		else:
			# Knocked-over broken gnome
			_mesh_node.rotation_degrees.x = 85.0
			_mesh_node.position.y = 0.09
	var audio := get_node_or_null("/root/SynthAudio")
	if audio != null:
		audio.play_kickback_clank()
	var bus := get_node_or_null("/root/EventBus")
	if bus != null:
		bus.hazard_damaged.emit(hazard_name, penalty_cash)
		bus.status_toast.emit("Damaged %s! (-$%d)" % [hazard_name, penalty_cash], "danger")


func _spawn_water_geyser() -> void:
	_spray_particles = GPUParticles3D.new()
	_spray_particles.amount = 36
	_spray_particles.lifetime = 0.9
	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0.0, 1.0, 0.0)
	pmat.spread = 18.0
	pmat.initial_velocity_min = 2.8
	pmat.initial_velocity_max = 4.2
	pmat.gravity = Vector3(0.0, -9.8, 0.0)
	pmat.scale_min = 0.04
	pmat.scale_max = 0.07
	_spray_particles.process_material = pmat

	var drop := SphereMesh.new()
	drop.radius = 0.04
	drop.height = 0.08
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.55, 0.82, 0.98)
	drop.material = dmat
	_spray_particles.draw_pass_1 = drop
	_spray_particles.position = Vector3(0.0, 0.14, 0.0)
	add_child(_spray_particles)
