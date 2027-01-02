extends "res://tests/test_case.gd"
## Guards the Drowned Strand's way-marks (strand_marks.gd): every burning one has its lamp
## on its embers, the cold ones have none, and none stands in a fight or in the way.

const ZONE := "res://scenes/zones/act1/drowned_strand.tscn"
const LAYOUT := "res://data/world/levels/act1/drowned_strand.json"
const FROM_A_PACK := 7.0
const MAX_REACH := 8.0


func test_each_mark_burns_with_its_own_lamp_or_is_cold() -> void:
	var zone := (load_once(ZONE) as PackedScene).instantiate() as Node3D
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var lamps := {}
	for n in zone.get_node("Lights").get_children():
		if n is OmniLight3D and String(n.get_meta("why", "")).begins_with("way-mark ember: "):
			lamps[String(n.get_meta("why")).get_slice(": ", 1)] = n
	var kinds := {}
	var cold := 0
	for q: Array in layout["strand"]["way_marks"]:
		kinds[q[1]] = true
		var mark := zone.get_node_or_null("Props/WayMark_%s" % q[0]) as Node3D
		assert_true(mark is StaticBody3D, "%s stands there and is solid" % q[0])
		var odd := 0
		for v: Vector3 in (mark.get_node("Mesh") as MeshInstance3D).mesh.get_faces():
			odd += 0 if v.is_finite() else 1
		assert_eq(odd, 0, "every corner of %s is somewhere" % q[0])
		var flame := zone.get_node_or_null("Atmosphere/Flame_mark_%s" % q[0]) as Node3D
		assert_eq(flame != null, int(q[6]) > 0, "%s has a flame if it burns" % q[0])
		assert_eq(lamps.has(q[0]), int(q[6]) > 0, "%s has a lamp if it burns" % q[0])
		if flame == null or not lamps.has(q[0]):
			cold += 1
			continue
		var lamp: OmniLight3D = lamps[q[0]]
		assert_true(lamp.position.distance_to(flame.position) < 1.6, "%s lamp at its fire" % q[0])
		assert_true(lamp.omni_range <= MAX_REACH, "%s pool is small" % q[0])
		assert_true(lamp.light_color.g > 0.55, "%s is amber, not an attack's red" % q[0])
		assert_true(not lamp.shadow_enabled, "%s casts no lamp shadow" % q[0])
	assert_true(kinds.size() >= 4, "marks differ, %d kinds" % kinds.size())
	assert_true(cold >= 1 and cold < lamps.size(), "%d of them burnt out" % cold)
	zone.free()


func test_marks_keep_out_of_the_fights() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	for q: Array in layout["strand"]["way_marks"]:
		var at := Vector2(q[2], q[3])
		for p: Dictionary in layout["packs"]:
			var off := at.distance_to(Vector2(p["pos"][0], p["pos"][1]))
			assert_true(off >= FROM_A_PACK, "%s is %.1f m from %s" % [q[0], off, p["id"]])
		var ringed := false
		for o: Array in layout["obstacles"]:
			ringed = ringed or at.distance_to(Vector2(o[0], o[1])) < 0.1
		assert_true(ringed, "the paths go round %s" % q[0])
