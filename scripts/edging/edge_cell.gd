class_name EdgeCell
extends RefCounted
## Single 25mm longitudinal precision cell along an EdgeSpline curb or border.

enum HazardType {
	NONE,
	HIDDEN_ROCK,
	TREE_ROOT,
}

var index: int = 0
var local_pos: Vector3 = Vector3.ZERO
var tangent: Vector3 = Vector3.FORWARD
var lawn_normal: Vector3 = Vector3.RIGHT

## Visual & scoring state (0.0 .. 1.0)
var overgrowth: float = 1.0
var trench_depth: float = 0.0
var turf_scalp: float = 0.0
var concrete_scuff: float = 0.0

## Millimeter precision tracking
var was_edged: bool = false
var lateral_error_mm: float = 0.0
var cut_samples: int = 0

## Underground/edge hazard state
var hazard: HazardType = HazardType.NONE
var hazard_triggered: bool = false


func is_cleanly_cleared() -> bool:
	return overgrowth <= 0.18


func record_lateral_error(abs_offset_mm: float) -> void:
	was_edged = true
	cut_samples += 1
	if cut_samples == 1:
		lateral_error_mm = abs_offset_mm
	else:
		# Running average weighted toward latest pass
		lateral_error_mm = lerpf(lateral_error_mm, abs_offset_mm, 0.35)
