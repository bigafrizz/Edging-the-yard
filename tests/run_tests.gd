extends SceneTree
## Headless automated test runner for Edge & Trim Milestone 1.
## Run via: godot --headless --path . -s res://tests/run_tests.gd

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("=== Edge & Trim Automated Test Suite ===")
	_test_edge_spline_precision_and_hazards()
	_test_engine_component_cold_start_and_fuel()
	_test_precision_grader_millimeter_scoring()
	_test_career_state_shop_and_persistence()
	print("=== Results: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		printerr("[FAIL] %s" % label)


func _make_test_spline(length_m: float = 4.0) -> EdgeSpline:
	var es := EdgeSpline.new()
	es.spline_name = "Test Driveway Seam"
	es.surface_type = "concrete"
	es.lawn_side = 1.0
	es.hazard_seed = 77
	es.rock_count = 1
	es.root_count = 1
	var c := Curve3D.new()
	c.add_point(Vector3(0.0, 0.0, 0.0))
	c.add_point(Vector3(0.0, 0.0, length_m))
	es.curve = c
	root.add_child(es)
	es.rebuild_spline()
	return es


func _test_edge_spline_precision_and_hazards() -> void:
	var es := _make_test_spline(4.0)
	_assert(es.cells.size() >= 70, "EdgeSpline subdivides 4m border into >= 70 precision cells")

	# 1. Sweet-spot cut right along the curb seam (x = 0.0, z = 1.0)
	var sweet := es.apply_cut(Vector3(0.005, 0.0, 1.0), 0.14, 0.85, 0.9, true)
	_assert(int(sweet["cells_touched"]) > 0, "Sweet-spot cut touches nearby cells")
	_assert(float(sweet["grass_cut"]) > 0.0, "Sweet-spot cut clears overhanging grass")
	_assert(not bool(sweet["hit_concrete"]), "Sweet-spot cut does not scuff concrete")
	_assert(not bool(sweet["scalped_turf"]), "Sweet-spot cut does not scalp lawn")

	# 2. Concrete drift (tangent=(0,0,1), tangent x UP = (-1,0,0), lawn_side=+1 -> lawn is -X, concrete is +X)
	var sample_cell := es.cells[10]
	var conc_pos := sample_cell.local_pos - sample_cell.lawn_normal * 0.06
	var conc := es.apply_cut(conc_pos, 0.10, 0.85, 0.9, true)
	_assert(bool(conc["hit_concrete"]), "Drifting onto concrete side triggers concrete scuff/sparks")

	# 3. Turf scalping drift
	var scalp_pos := sample_cell.local_pos + sample_cell.lawn_normal * 0.08
	var scalp := es.apply_cut(scalp_pos, 0.10, 0.85, 0.9, true)
	_assert(bool(scalp["scalped_turf"]), "Drifting deep into lawn side triggers turf scalping")

	# 4. Hidden rock kickback
	var rock_cell: EdgeCell = null
	for cell in es.cells:
		if cell.hazard == EdgeCell.HazardType.HIDDEN_ROCK:
			rock_cell = cell
			break
	_assert(rock_cell != null, "EdgeSpline seeds hidden rock hazard")
	if rock_cell != null:
		var kb := es.apply_cut(rock_cell.local_pos, 0.10, 0.9, 1.0, true)
		_assert(float(kb["kickback"]) > 0.5, "Striking hidden rock at trench depth triggers strong kickback")
		_assert(String(kb["kickback_reason"]) == "Hidden Rock", "Kickback reports Hidden Rock reason")

	es.queue_free()


func _test_engine_component_cold_start_and_fuel() -> void:
	var eng := EngineComponent.new()
	eng.choke_on = true
	var p1 := eng.pull_cord()
	_assert(not bool(p1["started"]), "Cold engine requires >1 pull even with choke on")
	var p2 := eng.pull_cord()
	_assert(bool(p2["started"]) and eng.is_running, "Cold engine with choke fires on 2nd pull")

	# Warm up and verify choke bog vs choke off full RPM
	for _i in range(60):
		eng.step(0.1, 1.0)
	_assert(eng.rpm <= 0.62, "Warm engine with choke left ON bogs RPM below 0.62")
	eng.toggle_choke()
	for _i in range(20):
		eng.step(0.1, 1.0)
	_assert(eng.rpm > 0.95, "Turning choke OFF restores full throttle RPM")
	_assert(eng.fuel < 100.0, "Running engine consumes fuel")

	eng.fuel = 0.05
	eng.step(1.0, 1.0)
	_assert(not eng.is_running and eng.fuel == 0.0, "Engine stalls when fuel reaches 0")


func _test_precision_grader_millimeter_scoring() -> void:
	var es := _make_test_spline(2.0)
	# Simulate a surgical pass along every cell
	for c in es.cells:
		es.apply_cut(c.local_pos, 0.12, 0.85, 1.2, true)
	var clean_report := PrecisionGrader.evaluate_yard([es], [], 100)
	_assert(String(clean_report["grade"]) == "S", "Surgical zero-deviation pass earns Grade S (got %s, %.1f%%)" % [String(clean_report["grade"]), float(clean_report["overall_pct"])])
	_assert(float(clean_report["mean_error_mm"]) < 2.0, "Mean millimeter seam error is < 2.0mm")

	# Now damage a sprinkler hazard and verify penalty deduction
	var sp := YardHazard.new()
	sp.hazard_name = "Test Sprinkler"
	sp.penalty_cash = 25
	sp.is_damaged = true
	var damaged_report := PrecisionGrader.evaluate_yard([es], [sp], 100)
	_assert(int(damaged_report["hazard_penalty_cash"]) == 25, "Damaged sprinkler incurs $25 penalty")
	_assert(int(damaged_report["payout"]) < int(clean_report["payout"]), "Damaged hazard reduces net payout")
	es.queue_free()
	sp.free()


func _test_career_state_shop_and_persistence() -> void:
	var cs_script: GDScript = load("res://scripts/autoload/career_state.gd")
	var cs: Node = cs_script.new()
	cs.reset_career()
	_assert(cs.owns_tool("manual_edger") and cs.owns_tool("string_trimmer"), "Career starts with Manual Edger and String Trimmer")
	_assert(not cs.owns_tool("gas_blade_edger"), "Steel-Blade Edger starts locked for shop purchase")

	# Insufficient cash/rep initially
	var check_fail: Dictionary = cs.can_purchase_tool("gas_blade_edger")
	_assert(not bool(check_fail["ok"]), "Cannot buy Steel-Blade Edger before earning Rep & Cash")

	# Complete a job and purchase
	cs.record_job_completion("maple_crescent_412", 120, 12, "A", 91.5)
	_assert(cs.cash == 205 and cs.hoa_reputation == 22, "Job completion updates cash and HOA reputation")
	_assert(cs.purchase_tool("gas_blade_edger"), "Can purchase Steel-Blade Edger once Rep >= 15 and Cash >= $140")
	_assert(cs.owns_tool("gas_blade_edger") and cs.cash == 65, "Purchase unlocks tool and deducts $140")

	# Save & reload round-trip
	var tmp_save := "user://test_career_save.json"
	_assert(cs.save_career(tmp_save), "CareerState saves JSON successfully")
	var cs2: Node = cs_script.new()
	cs2.reset_career()
	_assert(cs2.load_career(tmp_save), "CareerState loads JSON successfully")
	_assert(cs2.cash == 65 and cs2.owns_tool("gas_blade_edger"), "Reloaded CareerState preserves cash and owned tools")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_save))
	cs.free()
	cs2.free()
