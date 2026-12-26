class_name MobContrastReport
extends RefCounted
## Holds a zone's checked-in mob contrast (docs/world/levels/actN/<zone>/mob_contrast.json,
## written by tools/world/levels/mob_contrast.gd) to what a player needs to see a pack.

## PROPOSED, World & Levels' pick until Art and Design agree them. Measured with the
## dark stand-in capsules, darker than most creatures will be. For scale: Doirewood's
## fights that QA could not read stepped by 1 to 2, the abbey's readable ones by 8 to 15.
const MIN_STEP := 5.0
const MIN_SHOWN := 0.45


static func problems(report_path: String, zone: Node) -> Array[String]:
	## What is wrong with the report for this loaded zone, or nothing.
	if not FileAccess.file_exists(report_path):
		return ["no mob contrast report at %s" % report_path]
	var out: Array[String] = []
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(report_path))
	if report.get("built_sha256", "") != ZoneLoadReport.built_sha256(report.get("zone", "")):
		out.append("the zone was rebuilt since the contrast report: re-run mob_contrast.gd")
	var packs: Dictionary = report.get("packs", {})
	for marker in zone.get_node("Markers/Packs").get_children():
		var id := String(marker.name)
		if marker.get_meta("tier", "") == "ambusher":  # hides under water until it strikes
			continue
		if not packs.has(id):
			out.append("%s was not measured" % id)
			continue
		var at: Dictionary = packs[id]
		if at["step"] < MIN_STEP:
			out.append("%s: ground only %.1f lighter than the mobs" % [id, at["step"]])
		if at["shown"] < MIN_SHOWN:
			out.append("%s: %.0f%% of the outlines show" % [id, at["shown"] * 100.0])
	return out
