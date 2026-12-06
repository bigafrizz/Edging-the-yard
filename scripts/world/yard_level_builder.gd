class_name YardLevelBuilder
extends Node3D
## Programmatically builds Milestone 1 Level: "412 Maple Crescent — Mrs. Henderson's Yard".
## Includes driveway, curved walkway, street sidewalk curb, mulched flowerbed, house facade,
## parked ServiceTruck, YardHazards (sprinklers + gnome), and 5 precision EdgeSpline runs.

var splines: Array[EdgeSpline] = []
var hazards: Array[YardHazard] = []
var interactables: Array = []
var player_spawn: Vector3 = Vector3(-4.2, 0.15, 7.6)


func build_level() -> void:
	splines.clear()
	hazards.clear()
	interactables.clear()

	_build_lighting_and_sky()
	_build_ground_and_hardscape()
	_build_house_and_scenery()
	_build_edge_splines()
	_build_hazards()
	_build_service_truck()


func _build_lighting_and_sky() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	smat.sky_top_color = Color(0.32, 0.56, 0.84)
	smat.sky_horizon_color = Color(0.75, 0.85, 0.94)
	smat.ground_horizon_color = Color(0.45, 0.52, 0.42)
	sky.sky_material = smat
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.45
	env.environment = e
	add_child(env)


func _build_ground_and_hardscape() -> void:
	# Main lawn ground plane with collision
	var lawn := _make_static_box("LawnGround", Vector3(36.0, 0.4, 34.0), Vector3(0.0, -0.2, 0.0), Color(0.19, 0.45, 0.15))
	add_child(lawn)

	# Asphalt street along south side (z = 11.5 .. 17.0)
	add_child(_make_static_box("StreetAsphalt", Vector3(36.0, 0.06, 6.0), Vector3(0.0, 0.01, 13.8), Color(0.20, 0.21, 0.22)))

	# Street concrete sidewalk (z = 8.4 .. 10.2)
	add_child(_make_static_box("StreetSidewalk", Vector3(30.0, 0.04, 1.8), Vector3(0.0, 0.004, 9.3), Color(0.68, 0.69, 0.67)))

	# Concrete driveway on west side (x = -9.0 .. -4.2, z = -6.0 .. 10.8)
	add_child(_make_static_box("Driveway", Vector3(4.8, 0.04, 16.8), Vector3(-6.6, 0.005, 2.4), Color(0.66, 0.67, 0.65)))

	# Front walkway concrete slabs from driveway to porch
	add_child(_make_static_box("WalkwayPad", Vector3(7.4, 0.036, 1.4), Vector3(-0.5, 0.004, 1.2), Color(0.68, 0.69, 0.67)))
	add_child(_make_static_box("PorchSteps", Vector3(2.2, 0.04, 3.6), Vector3(2.5, 0.004, -1.2), Color(0.68, 0.69, 0.67)))

	# Mulched flowerbed along east front lawn (x = 4.6 .. 9.6, z = 1.6 .. 5.8)
	add_child(_make_static_box("MulchFlowerbed", Vector3(5.0, 0.036, 4.2), Vector3(7.1, 0.004, 3.7), Color(0.27, 0.17, 0.10)))

	# Invisible property/street perimeter walls so the player can never fall off the world
	_add_invisible_wall("BoundSouthStreet", Vector3(34.0, 4.0, 0.6), Vector3(0.0, 2.0, 16.0))
	_add_invisible_wall("BoundNorthBack", Vector3(34.0, 4.0, 0.6), Vector3(0.0, 2.0, -6.2))
	_add_invisible_wall("BoundWestLot", Vector3(0.6, 4.0, 24.0), Vector3(-13.2, 2.0, 5.0))
	_add_invisible_wall("BoundEastLot", Vector3(0.6, 4.0, 24.0), Vector3(13.2, 2.0, 5.0))


func _add_invisible_wall(wall_name: String, dims: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = wall_name
	body.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = dims
	cs.shape = bs
	body.add_child(cs)
	add_child(body)


func _build_house_and_scenery() -> void:
	# Suburban house facade (north side z = -9.5, flush with garage)
	add_child(_make_static_box("HouseBody", Vector3(20.4, 5.2, 7.0), Vector3(-0.2, 2.6, -9.5), Color(0.84, 0.81, 0.74)))
	add_child(_make_static_box("GarageDoor", Vector3(4.2, 2.4, 0.15), Vector3(-6.6, 1.2, -5.95), Color(0.92, 0.92, 0.90)))
	add_child(_make_static_box("HouseRoof", Vector3(21.6, 1.1, 8.0), Vector3(-0.2, 5.65, -9.5), Color(0.26, 0.24, 0.24)))

	# White picket perimeter fences on left & right
	add_child(_make_static_box("FenceWest", Vector3(0.18, 1.1, 18.0), Vector3(-13.5, 0.55, -0.5), Color(0.92, 0.92, 0.90)))
	add_child(_make_static_box("FenceEast", Vector3(0.18, 1.1, 18.0), Vector3(13.5, 0.55, -0.5), Color(0.92, 0.92, 0.90)))

	# Decorative shrubs inside the mulched flowerbed (foreshadowing Milestone 2 hedge trimming!)
	for bx in [5.5, 7.1, 8.7]:
		var bush := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.55
		sm.height = 0.95
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.14, 0.36, 0.13)
		sm.material = mat
		bush.mesh = sm
		bush.position = Vector3(bx, 0.45, 3.7)
		add_child(bush)


func _build_edge_splines() -> void:
	# 1. Driveway East Seam (straight, long precision test: x = -4.2, z = -5.5 -> 8.2)
	_add_spline("Driveway East Seam", "concrete", 1.0, 101, 2, 1, [
		Vector3(-4.2, 0.0, -5.5),
		Vector3(-4.2, 0.0, 8.2),
	])

	# 2. Driveway West Seam (straight: x = -9.0, z = -5.5 -> 8.2)
	_add_spline("Driveway West Seam", "concrete", -1.0, 202, 1, 1, [
		Vector3(-9.0, 0.0, -5.5),
		Vector3(-9.0, 0.0, 8.2),
	])

	# 3. Street Sidewalk North Curb (long horizontal curb: x = -4.0 -> 11.5, z = 8.4)
	_add_spline("Street Sidewalk North Edge", "concrete", -1.0, 303, 2, 1, [
		Vector3(-4.0, 0.0, 8.4),
		Vector3(11.5, 0.0, 8.4),
	])

	# 4. Front Walkway South Border (slightly curved path from driveway to porch)
	_add_spline("Front Walkway Border", "concrete", 1.0, 404, 1, 0, [
		Vector3(-4.0, 0.0, 1.9),
		Vector3(-0.5, 0.0, 2.05),
		Vector3(3.1, 0.0, 1.9),
	])

	# 5. Mulched Flowerbed West & South Rim (mulch border)
	_add_spline("Flowerbed Mulch Border", "mulch", 1.0, 505, 1, 1, [
		Vector3(4.6, 0.0, 1.6),
		Vector3(4.6, 0.0, 5.8),
		Vector3(9.6, 0.0, 5.8),
	])


func _add_spline(
	sname: String,
	surface: String,
	lside: float,
	seed_val: int,
	rocks: int,
	roots: int,
	points: Array
) -> void:
	var es := EdgeSpline.new()
	es.name = sname.replace(" ", "")
	es.spline_name = sname
	es.surface_type = surface
	es.lawn_side = lside
	es.hazard_seed = seed_val
	es.rock_count = rocks
	es.root_count = roots

	var c := Curve3D.new()
	for p in points:
		c.add_point(p)
	es.curve = c
	add_child(es)
	es.rebuild_spline()
	splines.append(es)


func _build_hazards() -> void:
	var sp1 := YardHazard.new()
	sp1.hazard_name = "North Driveway Sprinkler Head"
	sp1.penalty_cash = 25
	sp1.is_sprinkler = true
	sp1.position = Vector3(-3.82, 0.0, -2.4)
	add_child(sp1)
	hazards.append(sp1)

	var sp2 := YardHazard.new()
	sp2.hazard_name = "Sidewalk Corner Sprinkler Head"
	sp2.penalty_cash = 25
	sp2.is_sprinkler = true
	sp2.position = Vector3(2.8, 0.0, 7.98)
	add_child(sp2)
	hazards.append(sp2)

	var gnome := YardHazard.new()
	gnome.hazard_name = "Mrs. Henderson's Ceramic Gnome"
	gnome.penalty_cash = 35
	gnome.is_sprinkler = false
	gnome.position = Vector3(4.25, 0.0, 5.45)
	add_child(gnome)
	hazards.append(gnome)


func _build_service_truck() -> void:
	var truck := ServiceTruck.new()
	truck.position = Vector3(1.5, 0.03, 13.6)
	truck.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	add_child(truck)
	for st in truck.interactables:
		interactables.append(st)


func _make_static_box(node_name: String, dims: Vector3, pos: Vector3, col: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = dims
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.88
	bm.material = mat
	mi.mesh = bm
	body.add_child(mi)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = dims
	cs.shape = bs
	body.add_child(cs)
	return body
