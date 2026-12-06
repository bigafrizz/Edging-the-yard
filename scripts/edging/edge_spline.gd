class_name EdgeSpline
extends Path3D
## High-resolution millimeter-sampled border spline for driveways, sidewalks, walkways, and flowerbeds.
## Renders a live shader-driven border strip + overhanging MultiMesh grass tufts and tracks precision metrics.

const CELL_SPACING_M := 0.05 # 50mm longitudinal cells (20 cells/meter)
const STRIP_HALF_WIDTH_M := 0.22
const IDEAL_TRENCH_DEPTH := 0.85

@export var spline_name: String = "Driveway Seam"
@export var surface_type: String = "concrete" # "concrete" or "mulch"
@export var lawn_side: float = 1.0 # +1.0 or -1.0 relative to tangent x UP
@export var hazard_seed: int = 42
@export var rock_count: int = 2
@export var root_count: int = 1

var cells: Array[EdgeCell] = []
var _mask_image: Image
var _mask_texture: ImageTexture
var _strip_mesh_instance: MeshInstance3D
var _grass_multimesh_instance: MultiMeshInstance3D
var _grass_multimesh: MultiMesh
var _texture_dirty: bool = false
var _last_reported_progress: float = -1.0


func _ready() -> void:
	if curve != null and curve.get_baked_length() > 0.1:
		rebuild_spline()


func rebuild_spline() -> void:
	cells.clear()
	if curve == null:
		return
	var total_len := curve.get_baked_length()
	if total_len < CELL_SPACING_M:
		return

	var cell_count := maxi(2, int(floor(total_len / CELL_SPACING_M)))
	for i in range(cell_count):
		var dist := (float(i) / float(cell_count - 1)) * total_len
		var pos := curve.sample_baked(dist, true)
		var next_dist := minf(total_len, dist + 0.05)
		var prev_dist := maxf(0.0, dist - 0.05)
		var tang := (curve.sample_baked(next_dist, true) - curve.sample_baked(prev_dist, true)).normalized()
		if tang.length_squared() < 0.001:
			tang = Vector3.FORWARD
		var right := tang.cross(Vector3.UP).normalized() * lawn_side

		var cell := EdgeCell.new()
		cell.index = i
		cell.local_pos = pos
		cell.tangent = tang
		cell.lawn_normal = right
		cells.append(cell)

	_seed_hazards()
	_build_mask_texture()
	_build_ribbon_mesh()
	_build_overhanging_grass()


func _process(_delta: float) -> void:
	if _texture_dirty and _mask_texture != null and _mask_image != null:
		_mask_texture.update(_mask_image)
		_texture_dirty = false


func _seed_hazards() -> void:
	if cells.size() < 12:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hazard_seed
	var placed := 0
	var attempts := 0
	while placed < rock_count and attempts < 50:
		attempts += 1
		var idx := rng.randi_range(4, cells.size() - 5)
		if cells[idx].hazard == EdgeCell.HazardType.NONE:
			cells[idx].hazard = EdgeCell.HazardType.HIDDEN_ROCK
			placed += 1
	placed = 0
	attempts = 0
	while placed < root_count and attempts < 50:
		attempts += 1
		var idx := rng.randi_range(4, cells.size() - 5)
		if cells[idx].hazard == EdgeCell.HazardType.NONE:
			cells[idx].hazard = EdgeCell.HazardType.TREE_ROOT
			placed += 1


func _build_mask_texture() -> void:
	var w := maxi(2, cells.size())
	_mask_image = Image.create(w, 1, false, Image.FORMAT_RGBA8)
	for i in range(cells.size()):
		var c := cells[i]
		_mask_image.set_pixel(i, 0, Color(c.overgrowth, c.trench_depth, c.turf_scalp, c.concrete_scuff))
	_mask_texture = ImageTexture.create_from_image(_mask_image)


func _build_ribbon_mesh() -> void:
	if _strip_mesh_instance != null:
		_strip_mesh_instance.queue_free()

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var n := cells.size()
	for i in range(n - 1):
		var c0 := cells[i]
		var c1 := cells[i + 1]
		var u0 := float(i) / float(n - 1)
		var u1 := float(i + 1) / float(n - 1)

		var p0_conc := c0.local_pos - c0.lawn_normal * STRIP_HALF_WIDTH_M + Vector3(0.0, 0.012, 0.0)
		var p0_lawn := c0.local_pos + c0.lawn_normal * STRIP_HALF_WIDTH_M + Vector3(0.0, 0.012, 0.0)
		var p1_conc := c1.local_pos - c1.lawn_normal * STRIP_HALF_WIDTH_M + Vector3(0.0, 0.012, 0.0)
		var p1_lawn := c1.local_pos + c1.lawn_normal * STRIP_HALF_WIDTH_M + Vector3(0.0, 0.012, 0.0)

		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(u0, 0.0))
		st.add_vertex(p0_conc)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(u1, 0.0))
		st.add_vertex(p1_conc)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(u1, 1.0))
		st.add_vertex(p1_lawn)

		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(u0, 0.0))
		st.add_vertex(p0_conc)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(u1, 1.0))
		st.add_vertex(p1_lawn)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(u0, 1.0))
		st.add_vertex(p0_lawn)

	var mesh := st.commit()
	_strip_mesh_instance = MeshInstance3D.new()
	_strip_mesh_instance.name = "EdgeStripMesh"
	_strip_mesh_instance.mesh = mesh

	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/edge_strip.gdshader")
	mat.set_shader_parameter("mask_tex", _mask_texture)
	if surface_type == "mulch":
		mat.set_shader_parameter("concrete_color", Color(0.28, 0.17, 0.10))
		mat.set_shader_parameter("scuff_color", Color(0.36, 0.24, 0.14))
	_strip_mesh_instance.material_override = mat
	add_child(_strip_mesh_instance)


func _build_overhanging_grass() -> void:
	if _grass_multimesh_instance != null:
		_grass_multimesh_instance.queue_free()

	var blade_mesh := BoxMesh.new()
	blade_mesh.size = Vector3(0.025, 0.13, 0.06)
	var grass_mat := StandardMaterial3D.new()
	grass_mat.albedo_color = Color(0.22, 0.50, 0.15)
	grass_mat.roughness = 0.88
	blade_mesh.material = grass_mat

	_grass_multimesh = MultiMesh.new()
	_grass_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_grass_multimesh.mesh = blade_mesh
	_grass_multimesh.instance_count = cells.size()

	var rng := RandomNumberGenerator.new()
	rng.seed = hazard_seed + 101
	for i in range(cells.size()):
		var c := cells[i]
		# Lean the overhanging tuft slightly over the concrete seam
		var tuft_pos := c.local_pos + c.lawn_normal * rng.randf_range(-0.015, 0.035) + Vector3(0.0, 0.055, 0.0)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(0.0, TAU), rng.randf_range(-0.35, 0.35)))
		_grass_multimesh.set_instance_transform(i, Transform3D(basis, tuft_pos))

	_grass_multimesh_instance = MultiMeshInstance3D.new()
	_grass_multimesh_instance.name = "OverhangingGrassTufts"
	_grass_multimesh_instance.multimesh = _grass_multimesh
	add_child(_grass_multimesh_instance)


## Applies a tool cut at `world_pos`. Returns detailed telemetry for sparks, clippings, and kickback.
func apply_cut(
	world_pos: Vector3,
	cut_radius_m: float,
	target_depth: float,
	cut_power: float,
	is_steel_blade: bool
) -> Dictionary:
	var result := {
		"cells_touched": 0,
		"grass_cut": 0.0,
		"hit_concrete": false,
		"scalped_turf": false,
		"kickback": 0.0,
		"kickback_reason": "",
		"closest_offset_mm": 999.0,
	}
	if cells.is_empty():
		return result

	var local_hit := to_local(world_pos) if is_inside_tree() else world_pos
	var max_search_sq := (cut_radius_m + 0.18) * (cut_radius_m + 0.18)

	for i in range(cells.size()):
		var cell := cells[i]
		var delta_vec := local_hit - cell.local_pos
		delta_vec.y = 0.0
		var dist_sq := delta_vec.length_squared()
		if dist_sq > max_search_sq:
			continue

		var along := absf(delta_vec.dot(cell.tangent))
		if along > cut_radius_m + CELL_SPACING_M * 0.6:
			continue

		# Signed lateral offset: + = lawn side, - = concrete/mulch side, 0 = exact curb seam
		var signed_offset_m := delta_vec.dot(cell.lawn_normal)
		var abs_offset_mm := absf(signed_offset_m) * 1000.0
		if abs_offset_mm < float(result["closest_offset_mm"]):
			result["closest_offset_mm"] = abs_offset_mm

		var falloff := clampf(1.0 - (along / maxf(0.02, cut_radius_m + 0.03)), 0.15, 1.0)
		var eff_power := cut_power * falloff

		# Concrete / hardscape contact (drifting onto concrete > 16mm past seam)
		if signed_offset_m < -0.016 and signed_offset_m > -0.18:
			if surface_type == "concrete":
				cell.concrete_scuff = clampf(cell.concrete_scuff + eff_power * (0.65 if is_steel_blade else 0.22), 0.0, 1.0)
				result["hit_concrete"] = true
				result["cells_touched"] = int(result["cells_touched"]) + 1
				_mark_cell_dirty(i)
			continue

		# Turf scalping (drifting > 42mm into lawn)
		if signed_offset_m > 0.042 and signed_offset_m < 0.19:
			cell.turf_scalp = clampf(cell.turf_scalp + eff_power * 0.55, 0.0, 1.0)
			result["scalped_turf"] = true
			result["cells_touched"] = int(result["cells_touched"]) + 1
			_mark_cell_dirty(i)
			continue

		# Sweet-spot edging band: [-16mm .. +42mm] around the curb seam
		if signed_offset_m >= -0.016 and signed_offset_m <= 0.042:
			var prev_overgrowth := cell.overgrowth
			cell.overgrowth = clampf(cell.overgrowth - eff_power * 1.35, 0.0, 1.0)
			result["grass_cut"] = float(result["grass_cut"]) + maxf(0.0, prev_overgrowth - cell.overgrowth)

			var desired := clampf(target_depth, 0.0, 1.0)
			if cell.trench_depth < desired:
				cell.trench_depth = minf(desired, cell.trench_depth + eff_power * (0.95 if is_steel_blade else 0.55))

			cell.record_lateral_error(abs_offset_mm)
			result["cells_touched"] = int(result["cells_touched"]) + 1

			# Hidden rock / root kickback when carving trench deeply
			if cell.hazard != EdgeCell.HazardType.NONE and not cell.hazard_triggered and cell.trench_depth > 0.35:
				cell.hazard_triggered = true
				var is_rock := cell.hazard == EdgeCell.HazardType.HIDDEN_ROCK
				var kick := (0.95 if is_rock else 0.65) * (1.0 if is_steel_blade else 0.55)
				if kick > float(result["kickback"]):
					result["kickback"] = kick
					result["kickback_reason"] = "Hidden Rock" if is_rock else "Exposed Tree Root"

			_mark_cell_dirty(i)

	return result


func _mark_cell_dirty(idx: int) -> void:
	var c := cells[idx]
	if _mask_image != null:
		_mask_image.set_pixel(idx, 0, Color(c.overgrowth, c.trench_depth, c.turf_scalp, c.concrete_scuff))
		_texture_dirty = true
	if _grass_multimesh != null:
		var scale_y := maxf(0.01, c.overgrowth)
		var xf := _grass_multimesh.get_instance_transform(idx)
		var base_pos := c.local_pos + Vector3(0.0, 0.055 * scale_y, 0.0)
		xf.origin.y = base_pos.y
		var b := xf.basis.orthonormalized()
		xf.basis = b.scaled(Vector3(1.0, scale_y, 1.0))
		if c.overgrowth <= 0.05:
			xf.basis = Basis.from_scale(Vector3(0.001, 0.001, 0.001))
		_grass_multimesh.set_instance_transform(idx, xf)


func get_completion_ratio() -> float:
	if cells.is_empty():
		return 0.0
	var cleared := 0
	for c in cells:
		if c.is_cleanly_cleared():
			cleared += 1
	return float(cleared) / float(cells.size())


func get_metrics() -> Dictionary:
	var total := cells.size()
	if total == 0:
		return {}
	var cleared := 0
	var edged := 0
	var total_err_mm := 0.0
	var total_depth_err := 0.0
	var total_scalp := 0.0
	var total_scuff := 0.0

	for c in cells:
		if c.is_cleanly_cleared():
			cleared += 1
		if c.was_edged:
			edged += 1
			total_err_mm += c.lateral_error_mm
			total_depth_err += absf(c.trench_depth - IDEAL_TRENCH_DEPTH)
		total_scalp += c.turf_scalp
		total_scuff += c.concrete_scuff

	return {
		"name": spline_name,
		"cell_count": total,
		"cleared_count": cleared,
		"edged_count": edged,
		"mean_error_mm": (total_err_mm / float(edged)) if edged > 0 else 0.0,
		"mean_depth_err": (total_depth_err / float(edged)) if edged > 0 else 1.0,
		"scalp_ratio": total_scalp / float(total),
		"scuff_ratio": total_scuff / float(total),
	}
