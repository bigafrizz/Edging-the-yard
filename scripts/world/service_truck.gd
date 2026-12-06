class_name ServiceTruck
extends Node3D
## Parked landscaping pickup at the street curb with interactable zones:
## 1) Fuel & Spool Kit (refuel + respool/sharpen), 2) HOA Clipboard (submit job), 3) Cab Radio.

class TruckStation:
	extends Node3D
	var station_type: String = "service"
	var prompt: String = "[E] Interact"

	func get_prompt_text() -> String:
		return prompt

	func interact(player: FirstPersonController) -> void:
		match station_type:
			"service":
				var msg := player.tool_manager.refill_all_tools()
				EventBus.status_toast.emit(msg, "info")
			"clipboard":
				EventBus.job_submit_requested.emit()
			"radio":
				var st := SynthAudio.cycle_radio()
				EventBus.status_toast.emit("Radio: %s — %s" % [String(st["name"]), String(st["track"])], "info")


var interactables: Array = []


func _ready() -> void:
	_build_truck_mesh()
	_add_station("service", Vector3(-1.35, 0.9, 1.35), "[E] Refuel, Respool & Sharpen Blades")
	_add_station("clipboard", Vector3(1.35, 1.0, 0.85), "[E] Submit Yard for Mrs. Henderson's HOA Inspection")
	_add_station("radio", Vector3(-1.35, 1.15, -0.65), "[E] Cycle Truck Radio Station")


func _add_station(stype: String, local_pos: Vector3, prompt_text: String) -> void:
	var s := TruckStation.new()
	s.station_type = stype
	s.prompt = prompt_text
	s.position = local_pos
	add_child(s)
	interactables.append(s)

	# Small colored visual prop marker on truck bed/cab
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.28, 0.34, 0.24) if stype == "service" else Vector3(0.24, 0.05, 0.32)
	var mat := StandardMaterial3D.new()
	if stype == "service":
		mat.albedo_color = Color(0.84, 0.14, 0.12) # Red gas can
	elif stype == "clipboard":
		mat.albedo_color = Color(0.88, 0.78, 0.56) # Clipboard
	else:
		mat.albedo_color = Color(0.18, 0.22, 0.28) # Radio dash
	box.material = mat
	m.mesh = box
	s.add_child(m)


func _build_truck_mesh() -> void:
	# Truck bed + cab (stylized clean pickup)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.21, 0.36, 0.52)
	body_mat.roughness = 0.42

	var bed := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.1, 0.75, 2.6)
	bm.material = body_mat
	bed.mesh = bm
	bed.position = Vector3(0.0, 0.85, 1.1)
	add_child(bed)

	var cab := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(2.05, 1.35, 1.9)
	cm.material = body_mat
	cab.mesh = cm
	cab.position = Vector3(0.0, 1.15, -1.15)
	add_child(cab)

	var wheel_mat := StandardMaterial3D.new()
	wheel_mat.albedo_color = Color(0.12, 0.12, 0.13)
	for wx in [-1.02, 1.02]:
		for wz in [-1.5, 1.55]:
			var w := MeshInstance3D.new()
			var wm := CylinderMesh.new()
			wm.top_radius = 0.38
			wm.bottom_radius = 0.38
			wm.height = 0.24
			wm.material = wheel_mat
			w.mesh = wm
			w.rotation_degrees = Vector3(0.0, 0.0, 90.0)
			w.position = Vector3(wx, 0.38, wz)
			add_child(w)

	# Simple truck collider
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bshape := BoxShape3D.new()
	bshape.size = Vector3(2.2, 1.9, 4.7)
	cs.shape = bshape
	cs.position = Vector3(0.0, 0.95, 0.15)
	body.add_child(cs)
	add_child(body)
