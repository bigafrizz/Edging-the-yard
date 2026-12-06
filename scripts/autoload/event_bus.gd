extends Node
## Global signal bus decoupling tools, edging splines, hazards, HUD, and career systems.

signal tool_changed(tool_id: String, display_name: String)
signal tool_telemetry_updated(data: Dictionary)
signal kickback_triggered(intensity: float, reason: String)
signal status_toast(message: String, severity: String)
signal interaction_prompt_changed(prompt_text: String)
signal radio_changed(station_name: String, track_title: String)
signal yard_progress_updated(completion_ratio: float)
signal hazard_damaged(hazard_name: String, penalty_cash: int)
signal job_submit_requested()
signal open_shop_requested()
signal restart_yard_requested()
