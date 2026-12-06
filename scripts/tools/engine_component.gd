class_name EngineComponent
extends RefCounted
## Hardcore small-engine simulation for 2-stroke and 4-stroke yard tools.
## Models choke state, cold vs warm pull-cord starting, fuel consumption, and RPM bogging.

var is_four_stroke: bool = false
var fuel: float = 100.0 # 0..100%
var choke_on: bool = true
var engine_temp: float = 0.0 # 0 = cold, 1 = operating temp
var is_running: bool = false
var rpm: float = 0.0 # 0..1 normalized
var idle_rpm: float = 0.22
var pulls_since_cold: int = 0
var fuel_burn_idle: float = 0.28 # % per second
var fuel_burn_full: float = 1.65 # % per second


func pull_cord() -> Dictionary:
	if is_running:
		return {"started": true, "message": "Engine is already running."}
	if fuel <= 0.1:
		return {"started": false, "message": "Fuel tank is empty! Refuel at the truck."}

	pulls_since_cold += 1
	var needed_pulls := 1
	if engine_temp < 0.35:
		needed_pulls = 2 if choke_on else 4

	if pulls_since_cold >= needed_pulls:
		is_running = true
		rpm = idle_rpm
		pulls_since_cold = 0
		var msg := "Engine fired! Turn Choke OFF [C] once warmed up." if choke_on else "Engine started smoothly."
		return {"started": true, "message": msg}
	else:
		var hint := " (Tip: enable Choke [C] for cold start)" if (not choke_on and engine_temp < 0.35) else ""
		return {"started": false, "message": "Sputter... pull again [R]%s" % hint}


func toggle_choke() -> bool:
	choke_on = not choke_on
	return choke_on


func stop_engine() -> void:
	is_running = false
	rpm = 0.0


func refuel() -> void:
	fuel = 100.0


func apply_load_bog(amount: float) -> void:
	if not is_running:
		return
	rpm = maxf(0.05, rpm - amount)
	if rpm <= 0.06 and choke_on and engine_temp > 0.6:
		stop_engine()


func step(delta: float, throttle_input: float) -> void:
	if not is_running:
		rpm = move_toward(rpm, 0.0, delta * 2.5)
		engine_temp = maxf(0.0, engine_temp - delta * 0.025)
		return

	if fuel <= 0.0:
		stop_engine()
		return

	engine_temp = minf(1.0, engine_temp + delta * 0.12)
	var max_rpm := 1.0
	# Running full throttle with choke left on after warm-up bogs the engine
	if choke_on and engine_temp > 0.45:
		max_rpm = 0.58

	var target := lerpf(idle_rpm, max_rpm, clampf(throttle_input, 0.0, 1.0))
	var ramp := 4.5 if target > rpm else 3.2
	rpm = move_toward(rpm, target, delta * ramp)

	var burn := lerpf(fuel_burn_idle, fuel_burn_full, rpm)
	fuel = maxf(0.0, fuel - burn * delta)
	if fuel <= 0.0:
		stop_engine()
