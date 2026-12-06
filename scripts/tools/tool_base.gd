class_name ToolBase
extends Node3D
## Abstract base class for first-person yard tools with viewmodel sway, kickback, and FX.

var tool_id: String = "base"
var display_name: String = "Tool"
var is_steel_blade: bool = false

var _base_local_pos: Vector3 = Vector3(0.32, -0.34, -0.58)
var _kickback_offset: Vector3 = Vector3.ZERO
var _sway_time: float = 0.0
var _grass_particles: GPUParticles3D
var _spark_particles: GPUParticles3D


func _ready() -> void:
	position = _base_local_pos
	_build_viewmodel()
	_build_particles()


func _build_viewmodel() -> void:
	pass


func _build_particles() -> void:
	_grass_particles = _make_burst_particles(Color(0.24, 0.55, 0.16), 0.03, 2.6)
	_spark_particles = _make_burst_particles(Color(1.0, 0.72, 0.18), 0.02, 4.4)
	_grass_particles.top_level = true
	_spark_particles.top_level = true
	add_child(_grass_particles)
	add_child(_spark_particles)


func _make_burst_particles(col: Color, size_m: float, vel: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = 14
	p.lifetime = 0.45

	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0.0, 1.0, 0.0)
	pmat.spread = 55.0
	pmat.initial_velocity_min = vel * 0.5
	pmat.initial_velocity_max = vel
	pmat.gravity = Vector3(0.0, -9.8, 0.0)
	p.process_material = pmat

	var mesh := BoxMesh.new()
	mesh.size = Vector3(size_m, size_m, size_m)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	if col.r > 0.9:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 2.5
	mesh.material = m
	p.draw_pass_1 = mesh
	return p


func emit_grass_fx(world_pos: Vector3) -> void:
	if _grass_particles != null and not _grass_particles.emitting:
		_grass_particles.global_position = world_pos + Vector3(0.0, 0.04, 0.0)
		_grass_particles.restart()
		_grass_particles.emitting = true


func emit_spark_fx(world_pos: Vector3) -> void:
	if _spark_particles != null and not _spark_particles.emitting:
		_spark_particles.global_position = world_pos + Vector3(0.0, 0.05, 0.0)
		_spark_particles.restart()
		_spark_particles.emitting = true


func apply_kickback(intensity: float) -> void:
	_kickback_offset += Vector3(randf_range(-0.04, 0.04), 0.08, 0.14) * intensity


func update_viewmodel_motion(delta: float, move_speed: float, precision_focus: bool) -> void:
	_sway_time += delta * (4.0 + move_speed * 2.2)
	var amp := 0.005 if precision_focus else 0.015
	var bob := Vector3(sin(_sway_time * 0.5) * amp, absf(cos(_sway_time)) * amp, 0.0)
	var focus_shift := Vector3(-0.14, 0.04, -0.04) if precision_focus else Vector3.ZERO
	_kickback_offset = _kickback_offset.lerp(Vector3.ZERO, minf(1.0, delta * 10.0))
	position = position.lerp(_base_local_pos + focus_shift + bob + _kickback_offset, minf(1.0, delta * 14.0))


func tick_tool(_delta: float, _primary_held: bool, _primary_just_pressed: bool, _aim_world_pos: Vector3, _has_aim_hit: bool, _splines: Array, _hazards: Array) -> void:
	pass


func on_pull_cord() -> void:
	pass


func on_toggle_choke() -> void:
	pass


func on_bump_feed() -> void:
	pass


func adjust_setting(_step_dir: int) -> void:
	pass


func refill_consumables() -> String:
	return "No consumables needed for %s." % display_name


func get_telemetry() -> Dictionary:
	return {
		"tool_id": tool_id,
		"display_name": display_name,
		"has_engine": false,
		"running": false,
		"rpm": 0.0,
		"fuel": 100.0,
		"choke": false,
		"wear_label": "Blade",
		"wear_pct": 100.0,
		"setting_label": "Mode",
		"setting_value": "Manual",
		"hint": "LMB: Plunge Cut | RMB: Precision Focus",
	}
