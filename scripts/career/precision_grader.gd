class_name PrecisionGrader
extends RefCounted
## Evaluates all EdgeSplines and YardHazards into a millimeter-graded HOA Inspection Report
## complete with payouts, HOA reputation deltas, and dry-humor neighbor critiques.


static func evaluate_yard(splines: Array, hazards: Array, base_pay: int = 95) -> Dictionary:
	var total_cells := 0
	var cleared_cells := 0
	var edged_cells := 0
	var weighted_err_mm := 0.0
	var weighted_depth_err := 0.0
	var total_scalp := 0.0
	var total_scuff := 0.0

	for s in splines:
		var m: Dictionary = s.get_metrics()
		if m.is_empty():
			continue
		var n := int(m["cell_count"])
		var e := int(m["edged_count"])
		total_cells += n
		cleared_cells += int(m["cleared_count"])
		edged_cells += e
		weighted_err_mm += float(m["mean_error_mm"]) * float(e)
		weighted_depth_err += float(m["mean_depth_err"]) * float(e)
		total_scalp += float(m["scalp_ratio"]) * float(n)
		total_scuff += float(m["scuff_ratio"]) * float(n)

	if total_cells == 0:
		return {"grade": "D", "overall_pct": 0.0, "payout": 0, "rep_delta": -5, "critiques": ["No edges found."]}

	var clearance_score := float(cleared_cells) / float(total_cells)
	var mean_error_mm := (weighted_err_mm / float(edged_cells)) if edged_cells > 0 else 40.0
	# 0 mm error = 100%, 30 mm error = 0%
	var straightness_score := clampf(1.0 - (mean_error_mm / 30.0), 0.0, 1.0)
	var mean_depth_err := (weighted_depth_err / float(edged_cells)) if edged_cells > 0 else 1.0
	var depth_score := clampf(1.0 - mean_depth_err * 1.4, 0.0, 1.0)

	var scalp_ratio := total_scalp / float(total_cells)
	var turf_score := clampf(1.0 - scalp_ratio * 3.5, 0.0, 1.0)

	var scuff_ratio := total_scuff / float(total_cells)
	var broken_hazards: Array[String] = []
	var hazard_penalty_cash := 0
	for h in hazards:
		if h.is_damaged:
			broken_hazards.append(h.hazard_name)
			hazard_penalty_cash += int(h.penalty_cash)

	var property_score := clampf(1.0 - scuff_ratio * 2.5 - float(broken_hazards.size()) * 0.28, 0.0, 1.0)

	var overall := (
		clearance_score * 0.30
		+ straightness_score * 0.25
		+ depth_score * 0.20
		+ turf_score * 0.15
		+ property_score * 0.10
	) * 100.0

	var grade := "D"
	var rep_delta := -4
	var tip_bonus := 0
	if overall >= 95.0:
		grade = "S"
		rep_delta = 18
		tip_bonus = 45
	elif overall >= 88.0:
		grade = "A"
		rep_delta = 12
		tip_bonus = 25
	elif overall >= 78.0:
		grade = "B"
		rep_delta = 7
		tip_bonus = 10
	elif overall >= 65.0:
		grade = "C"
		rep_delta = 2
		tip_bonus = 0

	var gross_pay := int(round(float(base_pay) * clampf(overall / 85.0, 0.2, 1.15))) + tip_bonus
	var net_pay := maxi(0, gross_pay - hazard_penalty_cash)

	var critiques := _build_hoa_critiques(
		grade,
		mean_error_mm,
		clearance_score,
		turf_score,
		scuff_ratio,
		broken_hazards
	)

	return {
		"grade": grade,
		"overall_pct": snappedf(overall, 0.1),
		"clearance_pct": snappedf(clearance_score * 100.0, 0.1),
		"straightness_pct": snappedf(straightness_score * 100.0, 0.1),
		"mean_error_mm": snappedf(mean_error_mm, 0.1),
		"depth_pct": snappedf(depth_score * 100.0, 0.1),
		"turf_pct": snappedf(turf_score * 100.0, 0.1),
		"property_pct": snappedf(property_score * 100.0, 0.1),
		"broken_hazards": broken_hazards,
		"hazard_penalty_cash": hazard_penalty_cash,
		"payout": net_pay,
		"rep_delta": rep_delta,
		"critiques": critiques,
	}


static func _build_hoa_critiques(
	grade: String,
	mean_error_mm: float,
	clearance: float,
	turf: float,
	scuff: float,
	broken: Array[String]
) -> Array[String]:
	var lines: Array[String] = []
	if grade == "S":
		lines.append("\"I brought out my vernier calipers and couldn't find a single flaw. The HOA newsletter will hear about this.\"")
	elif grade == "A":
		lines.append("\"Crisp, neighbor-envy lines. Gary across the street just closed his blinds in shame.\"")
	elif grade == "B":
		lines.append("\"Respectable curb appeal—passes the drive-by test, though I'll keep an eye on the corners.\"")
	else:
		lines.append("\"I hired a precision edger, not a blindfolded weed-whacker. We need to talk about standards.\"")

	if mean_error_mm <= 8.0 and clearance > 0.7:
		lines.append("Line alignment averaged ±%.1f mm—laser straight along the concrete seam." % mean_error_mm)
	elif clearance < 0.75:
		lines.append("Left %.0f%% of the overhanging grass untouched—the curb still looks shaggy." % ((1.0 - clearance) * 100.0))

	if turf < 0.80:
		lines.append("Several patches of turf were scalped brown where the blade wandered off the seam.")
	if scuff > 0.12:
		lines.append("Concrete edges show fresh spark gouges—watch your lateral drift!")
	for b in broken:
		lines.append("Property invoice deducted for: %s." % b)
	return lines
