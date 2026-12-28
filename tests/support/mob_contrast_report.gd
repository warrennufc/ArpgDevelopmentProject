class_name MobContrastReport
extends RefCounted
## Holds a zone's checked-in mob contrast (docs/world/levels/actN/<zone>/mob_contrast.json,
## written by tools/world/levels/mob_contrast.gd) to what a player needs to see a pack.

## PROPOSED, World & Levels' pick until Art and Design agree them. Measured with the
## dark stand-in capsules, darker than most creatures will be. For scale: Doirewood's
## fights that QA could not read stepped by 1 to 2, the abbey's readable ones by 8 to 15.
const MIN_STEP := 5.0
const MIN_SHOWN := 0.45
## The same for the player's own character (hero_contrast.json, written with --hero).
## PROPOSED too, a first value for #214: he is one small figure, so he needs more.
const HERO_MIN_STEP := 8.0
const HERO_MIN_SHOWN := 0.6
## On the way between fights he also passes when hue sets him apart: half that step, with
## this much CIELAB distance. PROPOSED by Design on #214 (warm hero, cold blue ground).
const WAY_MIN_STEP := 4.0
const WAY_MIN_COLOUR := 8.0


static func problems(report_path: String, zone: Node) -> Array[String]:
	## What is wrong with the mobs' report for this loaded zone, or nothing.
	return _check(report_path, zone, false)


static func hero_problems(report_path: String, zone: Node, unlit := false) -> Array[String]:
	## The same for the hero, standing alone where each pack stands. With `unlit` the zone
	## asks its ground to do the work: a report made with his own light on (--lit) fails.
	return _check(report_path, zone, true, unlit)


static func way_problems(report_path: String, spots: int, unlit := false) -> Array[String]:
	## The hero on the way through and before the open keepers, `spots` places or more.
	## `unlit` as in hero_problems.
	if not FileAccess.file_exists(report_path):
		return ["no hero contrast report at %s" % report_path]
	var out: Array[String] = []
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(report_path))
	if report.get("built_sha256", "") != ZoneLoadReport.built_sha256(report.get("zone", "")):
		out.append("the zone was rebuilt since the hero report: re-run mob_contrast.gd --hero")
	if unlit and report.get("own_light", true):
		out.append("measured with --lit: his own light hides what the ground does not do")
	var way: Dictionary = report.get("way", {})
	if way.size() < spots:
		out.append("the hero was measured at %d of %d spots on the way" % [way.size(), spots])
	for id in way:
		# Between fights hue may help where lightness falls short (Design on #214, PROPOSED).
		var at: Dictionary = way[id]
		var by_colour: bool = (
			absf(at["step"]) >= WAY_MIN_STEP
			and at.get("colour", 0.0) >= WAY_MIN_COLOUR
			and at["shown"] >= HERO_MIN_SHOWN
		)
		if not by_colour:
			out.append_array(_too_close(id, at, true))
	return out


static func _too_close(id: String, at: Dictionary, hero: bool) -> Array[String]:
	var out: Array[String] = []
	var step: float = absf(at["step"]) if hero else at["step"]
	if step < (HERO_MIN_STEP if hero else MIN_STEP):
		var who := "the hero" if hero else "the mobs"
		out.append("%s: ground only %.1f lighter than %s" % [id, step, who])
	if at["shown"] < (HERO_MIN_SHOWN if hero else MIN_SHOWN):
		out.append("%s: %.0f%% of the outlines show" % [id, at["shown"] * 100.0])
	return out


static func _check(report_path: String, zone: Node, hero: bool, unlit := false) -> Array[String]:
	if not FileAccess.file_exists(report_path):
		return ["no mob contrast report at %s" % report_path]
	var out: Array[String] = []
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(report_path))
	if report.get("built_sha256", "") != ZoneLoadReport.built_sha256(report.get("zone", "")):
		out.append("the zone was rebuilt since the contrast report: re-run mob_contrast.gd")
	if unlit and report.get("own_light", true):
		out.append("measured with --lit: his own light hides what the ground does not do")
	var packs: Dictionary = report.get("packs", {})
	for marker in zone.get_node("Markers/Packs").get_children():
		var id := String(marker.name)
		# An ambusher hides under water until it strikes; the hero fights it from the bank.
		if marker.get_meta("tier", "") == "ambusher" and not hero:
			continue
		if not packs.has(id):
			out.append("%s was not measured" % id)
			continue
		out.append_array(_too_close(id, packs[id], hero))
	return out
