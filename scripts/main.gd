extends Node3D
## Root scene orchestrator wiring the Suburban Yard, Player, HUD, HOA Inspection UI, and Truck Shop.

var yard: YardLevelBuilder
var player: FirstPersonController
var hud: GameplayHUD
var inspection_ui: HOAInspectionUI
var shop_ui: CareerShopUI

var _progress_timer: float = 0.0


func _ready() -> void:
	hud = GameplayHUD.new()
	add_child(hud)

	inspection_ui = HOAInspectionUI.new()
	add_child(inspection_ui)

	shop_ui = CareerShopUI.new()
	shop_ui.closed.connect(_on_shop_closed)
	add_child(shop_ui)

	EventBus.job_submit_requested.connect(_on_submit_job)
	EventBus.open_shop_requested.connect(_on_open_shop)
	EventBus.restart_yard_requested.connect(_rebuild_session)

	_rebuild_session()


func _rebuild_session() -> void:
	if yard != null:
		yard.queue_free()
	if player != null:
		player.queue_free()

	yard = YardLevelBuilder.new()
	add_child(yard)
	yard.build_level()

	player = FirstPersonController.new()
	player.position = yard.player_spawn
	player.splines_ref = yard.splines
	player.hazards_ref = yard.hazards
	player.interactables_ref = yard.interactables
	add_child(player)
	player.set_controls_enabled(true)

	inspection_ui.visible = false
	shop_ui.visible = false
	EventBus.status_toast.emit("412 Maple Crescent: Edge driveways, sidewalk & flowerbed. Press [R] to pull-start trimmer!", "info")


func _process(delta: float) -> void:
	if (Input.is_action_just_pressed("toggle_menu") or Input.is_action_just_pressed("ui_cancel")) and not inspection_ui.visible:
		if shop_ui.visible:
			shop_ui.visible = false
			_on_shop_closed()
		else:
			_on_open_shop()

	_progress_timer += delta
	if _progress_timer >= 0.25 and yard != null:
		_progress_timer = 0.0
		EventBus.yard_progress_updated.emit(_compute_total_completion())


func _compute_total_completion() -> float:
	if yard == null or yard.splines.is_empty():
		return 0.0
	var sum := 0.0
	for s in yard.splines:
		sum += s.get_completion_ratio()
	return sum / float(yard.splines.size())


func _on_submit_job() -> void:
	if player != null:
		player.set_controls_enabled(false)
	var report := PrecisionGrader.evaluate_yard(yard.splines, yard.hazards, 95)
	CareerState.record_job_completion(
		"maple_crescent_412",
		int(report["payout"]),
		int(report["rep_delta"]),
		String(report["grade"]),
		float(report["overall_pct"])
	)
	inspection_ui.show_report(report)


func _on_open_shop() -> void:
	if player != null:
		player.set_controls_enabled(false)
	shop_ui.open_shop()


func _on_shop_closed() -> void:
	if player != null and not inspection_ui.visible:
		player.set_controls_enabled(true)
