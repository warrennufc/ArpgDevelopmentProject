class_name ZoneLoadReport
extends RefCounted
## Holds a zone's checked-in draw load (docs/world/levels/actN/<zone>/draw_load.json,
## written by tools/world/levels/zone_load.gd) to the frame budget.

## PROPOSED, World & Levels' pick until Technical Direction agrees it: the graphics
## budget allows 1.5M to 2M triangles for the whole screen, shadows included
## (docs/art/performance-budget.md), and a crowd of 50 needs most of a million.
const MAX_TRIANGLES := 1400000
const MAX_DRAW_CALLS := 1100
## The same view in a fight: the hero and 40 moving mobs of 10k triangles, with every
## lamp near them drawing its shadows again. PLACEHOLDER, the Technical Director's
## numbers (#363) until they are timed on a real graphics card (#242).
const MAX_FIGHT_TRIANGLES := 2500000
const MAX_FIGHT_DRAW_CALLS := 1500


static func problems(report_path: String, layout_path: String) -> Array[String]:
	## What is wrong with the report, or nothing.
	var out: Array[String] = []
	if not FileAccess.file_exists(report_path):
		return ["no draw load report at %s" % report_path]
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(report_path))
	if report.get("layout_sha256", "") != FileAccess.get_sha256(layout_path):
		out.append("the layout changed since the draw load report: re-run zone_load.gd")
	if report.get("built_sha256", "") != built_sha256(report.get("zone", "")):
		out.append("the zone was rebuilt since the draw load report: re-run zone_load.gd")
	for id: String in report.get("unsettled", []):
		out.append("%s was still changing when it was counted: re-run zone_load.gd" % id)
	var shots: Dictionary = report.get("shots", {})
	if shots.size() < 10:
		out.append("only %d views measured" % shots.size())
	for id in shots:
		var load_at: Dictionary = shots[id]
		if load_at["triangles"] > MAX_TRIANGLES:
			out.append("%s draws %.2fM triangles" % [id, load_at["triangles"] / 1e6])
		if load_at["draw_calls"] > MAX_DRAW_CALLS:
			out.append("%s needs %d draw calls" % [id, load_at["draw_calls"]])
	return out


static func fight_problems(report_path: String) -> Array[String]:
	## Which views get too heavy once the hero and a crowd move in them (#362).
	var out: Array[String] = []
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(report_path))
	var shots: Dictionary = report.get("shots", {})
	if shots.is_empty():
		out.append("no views in %s" % report_path)
	for id in shots:
		if not (shots[id] as Dictionary).has("fight"):
			out.append("%s was not measured in a fight: re-run zone_load.gd" % id)
			continue
		var load_at: Dictionary = shots[id]["fight"]
		if load_at["triangles"] > MAX_FIGHT_TRIANGLES:
			out.append("%s draws %.2fM triangles in a fight" % [id, load_at["triangles"] / 1e6])
		if load_at["draw_calls"] > MAX_FIGHT_DRAW_CALLS:
			out.append("%s needs %d draw calls in a fight" % [id, load_at["draw_calls"]])
	return out


static func built_sha256(scene_path: String) -> String:
	## One hash for a built zone: its scene and every mesh and material beside it, so a
	## changed dressing script cannot leave an old report looking valid.
	if not FileAccess.file_exists(scene_path):
		return ""
	var sums := FileAccess.get_sha256(scene_path)
	var pieces := scene_path.get_basename()
	var names := Array(DirAccess.get_files_at(pieces))
	names.sort()
	for file: String in names:
		if file.get_extension() == "res":
			sums += FileAccess.get_sha256(pieces.path_join(file))
	return sums.sha256_text()
