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
const REPORTS := "res://docs/world/levels/"
## Reports from before the finished picture was painted over (#465), so their numbers are
## of a picture no player sees (#469). The heroes' wait for Art and Design (#452).
## Take a report out when it is measured again; never add one.
const UNPAINTED: Array[String] = [
	"act1/ballywrack/hero_contrast.json",
	"act1/drowned_strand/hero_contrast.json",
	"act1/wrack_mothers_lair/hero_contrast.json",
	"act2/barrowdeep/hero_contrast.json",
	"act2/dunkeel/hero_contrast.json",
	"act2/ember_mines/hero_contrast.json",
	"act2/slieve_morne/hero_contrast.json",
	"act3/doirewood/hero_contrast_lit.json",
	"act3/kilfarrow/hero_contrast.json",
	"act3/thorn_abbey/hero_contrast.json",
	"act3/thorn_abbey/mob_contrast.json",
	"act4/hospice_last_lantern/hero_contrast.json",
	"act4/queens_rath/hero_contrast.json",
	"act4/queens_rath/mob_contrast.json",
	"act4/rathsolas/hero_contrast.json",
	"act4/solasi_quarter/hero_contrast.json",
]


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
	out.append_array(_other_picture(report_path, report))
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


static func picture_sha256(
	scene_path: String,
	looks := PaintedPicture.looks(),
	shader_path := PaintedPicture.SHADER.resource_path
) -> String:
	## One hash for what paints a zone's finished picture: its own look, the shader and the
	## curve the shader is given. Another zone's look is not in it.
	var look: Dictionary = looks.get(zone_id(scene_path), looks[PaintedPicture.SANDBOX])
	var curve := [PaintedPicture.PIVOT, PaintedPicture.CONTRAST]
	return (JSON.stringify([look, curve], "", true) + _shader_text(shader_path)).sha256_text()


static func zone_id(scene_path: String) -> String:
	## res://scenes/zones/act3/doirewood.tscn is act3_doirewood in zone_pictures.json.
	return "%s_%s" % [scene_path.get_base_dir().get_file(), scene_path.get_file().get_basename()]


static func _shader_text(path: String) -> String:
	## A shader with all it includes, the same whichever line endings git checked out.
	var text := FileAccess.get_file_as_string(path).replace("\r\n", "\n")
	var include := RegEx.create_from_string('(?m)^\\s*#include\\s+"([^"]+)"')
	for found in include.search_all(text):
		var other := found.get_string(1)
		if other.is_relative_path():
			other = path.get_base_dir().path_join(other)
		text += _shader_text(other)
	return text


static func _other_picture(report_path: String, report: Dictionary) -> Array[String]:
	if not report.has("picture_sha256") and report_path.trim_prefix(REPORTS) in UNPAINTED:
		return []
	if report.get("picture_sha256", "") == picture_sha256(report.get("zone", "")):
		return []
	return ["the zone is painted otherwise since the contrast report: re-run mob_contrast.gd"]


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
	out.append_array(_other_picture(report_path, report))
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
