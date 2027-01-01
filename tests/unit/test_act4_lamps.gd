extends "res://tests/test_case.gd"
## Act 4's street lamps and the ground between its fights: no long dark patch lies on the
## way through (docs/world/levels/act4/<zone>/way_ground.json), no burning globe is stuck
## in a house front, no dead lamp stands beside a burning one, and both leat bridges carry
## their lamps on the piers.

const SCENE := "res://scenes/zones/act4/%s.tscn"
const LAYOUT := "res://data/world/levels/act4/%s.json"
const GROUND := "res://docs/world/levels/act4/%s/way_ground.json"
const ZONES: Array[String] = ["rathsolas", "solasi_quarter", "queens_rath", "hospice_last_lantern"]
const LAMPLIT: Array[String] = ["solasi_quarter", "queens_rath"]
## PROPOSED limits. Darker ground than this (CIE L*) hides the hero and wakes his own
## light, which then hides him on the paler ground behind it (#452).
const DARK := 38.0
## Metres in a row: one or two are a gate's jamb or a fallen wall behind him.
const DARK_RUN := 2
## Below this he still reads, but only just; so much of the way may be like that.
const DIM := 42.0
const DIM_SHARE := 0.05
## The first and last metre read lie this close to the entrance and the exit.
const MISSED := 2.0
## Rays start just outside a globe's own cradle and end REACH from its middle; the face of
## any wall they meet must pass the middle at least AWAY from it.
const CRADLE := 0.4
const AWAY := 0.34
const REACH := 0.7
const RAYS := 16
## A lamp's light stands this far from its globe, toward the camera (solasi_light.gd).
const LIGHT_OFF := Vector3(0.495, 0.0, 0.495)
const TWO_LAMPS := 4.0


func test_no_long_dark_patch_lies_on_the_way() -> void:
	## Read with tools/world/levels/way_ground.gd; run it again after a rebuild.
	for id in ZONES:
		var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GROUND % id))
		var built := ZoneLoadReport.built_sha256(SCENE % id)
		assert_eq(report["built_sha256"], built, "%s: read again after the last build" % id)
		var metres: Array = report["metres"]
		var longest := 0
		var run := 0
		var dim := 0
		var where := []
		for m: Array in metres:
			run = run + 1 if m[3] < DARK else 0
			dim += int(m[3] < DIM)
			if run > longest:
				longest = run
				where = m
		assert_true(longest <= DARK_RUN, "%s: %d dark metres up to %s" % [id, longest, where])
		assert_true(dim <= metres.size() * DIM_SHARE, "%s: %d dim metres" % [id, dim])


func test_the_ground_was_read_from_end_to_end() -> void:
	for id in ZONES:
		var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GROUND % id))
		var metres: Array = report["metres"]
		var zone: Node3D = (load_once(SCENE % id) as PackedScene).instantiate()
		var way: Array[Vector3] = [
			_at(zone.get_node("Markers/PlayerSpawn")), _at(zone.get_node("Markers/Exit"))
		]
		for i in range(2):
			var m: Array = metres[-i]
			var off := Vector2(m[1] - way[i].x, -m[2] - way[i].z).length()
			assert_true(off <= MISSED, "%s: read up to %.1f m from its end" % [id, off])
		for i in range(metres.size()):
			if int(metres[i][0]) != i:
				assert_eq(int(metres[i][0]), i, "%s: a metre was left out" % id)
				break
		zone.free()


func test_no_burning_globe_is_stuck_in_a_wall() -> void:
	for id in LAMPLIT:
		var zone: Node3D = (load_once(SCENE % id) as PackedScene).instantiate()
		tree.root.add_child(zone)
		var walls := ZoneSight.new(zone, ["City", "Props"]).walls
		var globes := 0
		for lamp: Node3D in zone.get_node("Lights").find_children("Spark_*", "OmniLight3D"):
			globes += 1
			var globe := lamp.global_position - LIGHT_OFF
			assert_true(
				_stands_clear(globe, walls), "%s: %s is in a wall at %s" % [id, lamp.name, globe]
			)
		assert_true(globes > 10, "%s: its street lamps were found" % id)
		zone.free()


func test_no_dead_lamp_stands_beside_a_burning_one() -> void:
	for id in LAMPLIT:
		var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT % id))
		var lamps: Array = layout["solasi"]["lamps"]
		for dead: Array in lamps.filter(func(l: Array) -> bool: return l[2] == 0):
			for lit: Array in lamps.filter(func(l: Array) -> bool: return l[2] > 0):
				var gap := Vector2(dead[0] - lit[0], dead[1] - lit[1]).length()
				assert_true(
					gap >= TWO_LAMPS, "%s: %s and %s are %.1f m apart" % [id, dead, lit, gap]
				)


func test_both_leat_bridges_are_lit_from_their_piers() -> void:
	var zone: Node3D = (load_once(SCENE % "solasi_quarter") as PackedScene).instantiate()
	tree.root.add_child(zone)
	var walls := ZoneSight.new(zone, ["City", "Props"]).walls
	for i in range(4):
		var lamp := zone.get_node_or_null("Lights/Pier_%d" % i) as OmniLight3D
		assert_true(lamp != null and lamp.light_energy > 0.0, "pier lamp %d burns" % i)
		if lamp == null:
			continue
		var globe := lamp.global_position - LIGHT_OFF
		# From just under its cradle there is stone within a hand's breadth.
		var foot := globe + Vector3.DOWN * 0.36
		var stone := not _first_hit(foot, foot + Vector3.DOWN * 0.3, walls).is_empty()
		assert_true(stone, "pier lamp %d stands on its pier" % i)
	zone.free()


func _at(marker: Node) -> Vector3:
	return (marker as Node3D).position


func _stands_clear(globe: Vector3, walls: Array) -> bool:
	for k in range(RAYS):
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / RAYS)
		var hit := _first_hit(globe + out * CRADLE, globe + out * REACH, walls)
		if not hit.is_empty() and absf((hit[0] - globe).dot(hit[1])) < AWAY:
			return false
	return true


## The first face between two points, as [place, normal], or [].
func _first_hit(from: Vector3, to: Vector3, walls: Array) -> Array[Vector3]:
	for w: Array in walls:
		var into: Transform3D = w[0]
		var a := into * from
		var b := into * to
		if (w[1] as AABB).intersects_segment(a, b) == null:
			continue
		var hit := (w[2] as TriangleMesh).intersect_segment(a, b)
		if not hit.is_empty():
			var back := into.affine_inverse()
			return [back * hit["position"], (back.basis * hit["normal"]).normalized()]
	return []
