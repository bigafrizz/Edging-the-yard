extends Node
## Persistent career state: cash, HOA reputation, owned tools, and tiered contract catalog.

const SAVE_PATH := "user://career_save.json"

enum ToolCategory {
	EDGING,
	HEDGE,
	TREE,
	ACCESS_EQUIPMENT,
}

var cash: int = 85
var hoa_reputation: int = 10
var owned_tools: Array[String] = ["manual_edger", "string_trimmer"]
var completed_jobs: Dictionary = {}
var total_jobs_finished: int = 0

## Catalog includes Milestone 1 active tools plus locked Milestone 2/3 roadmap previews
## so the tiered career arc (Edging -> Hedges/Ladders -> Trees/Pole Saws/Manlifts) is visible.
var tool_catalog: Dictionary = {
	"manual_edger": {
		"id": "manual_edger",
		"name": "Half-Moon Step Edger",
		"category": ToolCategory.EDGING,
		"price": 0,
		"rep_required": 0,
		"milestone": 1,
		"slot": 1,
		"description": "Tempered steel half-moon blade. Zero fuel, zero sparks, surgical curb lines.",
	},
	"string_trimmer": {
		"id": "string_trimmer",
		"name": "2-Stroke String Trimmer",
		"category": ToolCategory.EDGING,
		"price": 0,
		"rep_required": 0,
		"milestone": 1,
		"slot": 2,
		"description": "26cc vertical-tilt trimmer with bump-feed nylon spool. Great for curved walkways.",
	},
	"gas_blade_edger": {
		"id": "gas_blade_edger",
		"name": "4-Stroke Steel-Blade Edger",
		"category": ToolCategory.EDGING,
		"price": 140,
		"rep_required": 15,
		"milestone": 1,
		"slot": 3,
		"description": "Walk-behind 9-inch steel blade with depth wheel. Laser-straight trenches, sparks on concrete.",
	},
	"hedge_shears": {
		"id": "hedge_shears",
		"name": "Precision Hedge Shears",
		"category": ToolCategory.HEDGE,
		"price": 220,
		"rep_required": 35,
		"milestone": 2,
		"slot": 4,
		"description": "[Milestone 2] Manual bypass shears for boxwood flats and crisp 90-degree corners.",
	},
	"powered_hedge_trimmer": {
		"id": "powered_hedge_trimmer",
		"name": "24-inch Gas Hedge Trimmer",
		"category": ToolCategory.HEDGE,
		"price": 380,
		"rep_required": 50,
		"milestone": 2,
		"slot": 5,
		"description": "[Milestone 2] Dual-action reciprocating bar for tall privacy hedges.",
	},
	"a_frame_ladder": {
		"id": "a_frame_ladder",
		"name": "8ft Orchard Tripod Ladder",
		"category": ToolCategory.ACCESS_EQUIPMENT,
		"price": 310,
		"rep_required": 45,
		"milestone": 2,
		"slot": 6,
		"description": "[Milestone 2] Placeable tripod ladder for high hedge crowns.",
	},
	"pole_saw": {
		"id": "pole_saw",
		"name": "Telescoping Gas Pole Saw",
		"category": ToolCategory.TREE,
		"price": 540,
		"rep_required": 75,
		"milestone": 3,
		"slot": 7,
		"description": "[Milestone 3] Extendable chain pruner for driveway and roof clearance limbs.",
	},
	"boom_manlift": {
		"id": "boom_manlift",
		"name": "Towable Boom Manlift",
		"category": ToolCategory.ACCESS_EQUIPMENT,
		"price": 1400,
		"rep_required": 110,
		"milestone": 3,
		"slot": 8,
		"description": "[Milestone 3] Hydraulic basket lift for estate canopies and tall cypresses.",
	},
}

var contracts: Array[Dictionary] = [
	{
		"id": "maple_crescent_412",
		"title": "412 Maple Crescent — Mrs. Henderson",
		"tier": "Tier 1: Residential Edging",
		"base_pay": 95,
		"rep_required": 0,
		"milestone": 1,
		"summary": "Driveway seams, curved front walkway, street sidewalk curb, and front flowerbed. Watch for the north sprinkler head.",
	},
	{
		"id": "oakridge_boxwoods",
		"title": "88 Oakridge Ct — HOA President Gary",
		"tier": "Tier 2: Edging + Boxwood Hedges",
		"base_pay": 190,
		"rep_required": 35,
		"milestone": 2,
		"summary": "[Milestone 2] Full perimeter edging plus 12ft privacy hedges requiring an orchard ladder.",
	},
	{
		"id": "willow_estate",
		"title": "The Willow Estate — Full Canopy & Curb",
		"tier": "Tier 3: Estate Edging, Hedges & Trees",
		"base_pay": 420,
		"rep_required": 75,
		"milestone": 3,
		"summary": "[Milestone 3] Circular drive, formal topiary hedges, and overhanging oak limbs via pole saw & manlift.",
	},
]


func _ready() -> void:
	load_career()


func owns_tool(tool_id: String) -> bool:
	return owned_tools.has(tool_id)


func can_purchase_tool(tool_id: String) -> Dictionary:
	if not tool_catalog.has(tool_id):
		return {"ok": false, "reason": "Unknown tool."}
	var item: Dictionary = tool_catalog[tool_id]
	if owns_tool(tool_id):
		return {"ok": false, "reason": "Already owned."}
	if int(item["milestone"]) > 1:
		return {"ok": false, "reason": "Unlocks in Milestone %d." % int(item["milestone"])}
	if hoa_reputation < int(item["rep_required"]):
		return {"ok": false, "reason": "Requires %d HOA Rep." % int(item["rep_required"])}
	if cash < int(item["price"]):
		return {"ok": false, "reason": "Need $%d." % int(item["price"])}
	return {"ok": true, "reason": "Ready to purchase."}


func purchase_tool(tool_id: String) -> bool:
	var check := can_purchase_tool(tool_id)
	if not check["ok"]:
		return false
	var item: Dictionary = tool_catalog[tool_id]
	cash -= int(item["price"])
	owned_tools.append(tool_id)
	save_career()
	return true


func record_job_completion(job_id: String, payout: int, rep_delta: int, grade: String, score_pct: float) -> void:
	cash = max(0, cash + payout)
	hoa_reputation = max(0, hoa_reputation + rep_delta)
	total_jobs_finished += 1
	var prev: Dictionary = completed_jobs.get(job_id, {})
	if prev.is_empty() or score_pct > float(prev.get("best_score", 0.0)):
		completed_jobs[job_id] = {
			"best_grade": grade,
			"best_score": snappedf(score_pct, 0.1),
		}
	save_career()


func reset_career() -> void:
	cash = 85
	hoa_reputation = 10
	owned_tools = ["manual_edger", "string_trimmer"]
	completed_jobs = {}
	total_jobs_finished = 0


func save_career(path: String = SAVE_PATH) -> bool:
	var data := {
		"cash": cash,
		"hoa_reputation": hoa_reputation,
		"owned_tools": owned_tools,
		"completed_jobs": completed_jobs,
		"total_jobs_finished": total_jobs_finished,
	}
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true


func load_career(path: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	cash = int(parsed.get("cash", 85))
	hoa_reputation = int(parsed.get("hoa_reputation", 10))
	total_jobs_finished = int(parsed.get("total_jobs_finished", 0))
	owned_tools.clear()
	for t in parsed.get("owned_tools", ["manual_edger", "string_trimmer"]):
		owned_tools.append(String(t))
	completed_jobs = parsed.get("completed_jobs", {})
	return true
