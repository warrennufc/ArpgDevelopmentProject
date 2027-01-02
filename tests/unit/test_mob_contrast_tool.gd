extends "res://tests/test_case.gd"
## tools/world/levels/mob_contrast.gd --hero: the same spot gets the same answer, whatever
## was measured before it and wherever the mouse is (#291). His lit side and his dark side
## differ by up to 8 L*, as much as the whole limit.

const TOOL := preload("res://tools/world/levels/mob_contrast.gd")
const REPORTS := "res://docs/world/levels"
const ZONE := "res://scenes/zones/act3/doirewood.tscn"
const SCRATCH := "user://test_mob_contrast"
## Hero reports from before the four facings. Their weakest spots were read again on #291.
## Take a zone out when it is measured again; never add one.
const ONE_FACING: Array[String] = [
	"act1/ballywrack",
	"act1/drowned_strand",
	"act1/wrack_mothers_lair",
	"act2/dunkeel",
	"act2/ember_mines",
	"act2/slieve_morne",
	"act4/hospice_last_lantern",
	"act4/solasi_quarter",
]


## The tool without its run: a test calls its steps one at a time.
class Bench:
	extends "res://tools/world/levels/mob_contrast.gd"

	func _ready() -> void:
		var floor_body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = WorldBoundaryShape3D.new()
		floor_body.add_child(shape)
		add_child(floor_body)
		_rig = Node3D.new()
		_rig.set_script(CAMERA_SCRIPT)
		var cam := Camera3D.new()
		cam.name = "Camera3D"
		cam.current = true
		_rig.add_child(cam)
		add_child(_rig)

	func facing() -> float:
		return wrapf(rad_to_deg(_hero.rotation.y), 0.0, 360.0)

	func pose() -> Array[Transform3D]:
		var out: Array[Transform3D] = []
		var skeleton: Skeleton3D = _hero.find_children("*", "Skeleton3D", true, false)[0]
		for i in range(skeleton.get_bone_count()):
			out.append(skeleton.get_bone_global_pose(i))
		return out


func after_each() -> void:
	PaintedPicture.on = true
	Engine.time_scale = 1.0
	RenderingServer.render_loop_enabled = true


func test_he_keeps_the_way_he_is_turned_at_every_spot() -> void:
	var bench := Bench.new()
	tree.root.add_child(bench)
	for spot: Vector3 in [Vector3.ZERO, Vector3(30, 0, -20)]:
		for facing in TOOL.FACINGS:
			await bench._stand_hero(spot, facing)
			assert_almost_eq(bench.facing(), float(facing), 0.1, "at %s" % spot)
			assert_almost_eq(bench._light.strength, 0.0, 0.001, "his own light is out")
	bench.free()


func test_nothing_of_the_last_spot_is_left_in_his_pose() -> void:
	var bench := Bench.new()
	tree.root.add_child(bench)
	await bench._stand_hero(Vector3.ZERO, 90)
	var first := bench.pose()
	var hero := bench._hero
	await bench._stand_hero(Vector3(30, 0, -20), 270)
	await bench._stand_hero(Vector3(-8, 0, 5), 180)
	await bench._stand_hero(Vector3.ZERO, 90)
	var again := bench.pose()
	assert_false(is_instance_valid(hero), "a new hero stands at every spot")
	var most := 0.0
	for i in range(first.size()):
		most = maxf(most, first[i].origin.distance_to(again[i].origin))
	assert_true(first.size() > 40, "the whole skeleton was read")
	# With --fixed-fps 60 the two are equal. A test run has no fixed clock, so allow a little.
	assert_true(most < 0.01, "a joint stands %.3f m from where it stood" % most)
	bench.free()


func test_a_spot_is_only_as_good_as_its_worst_facing() -> void:
	var looks: Array[Dictionary] = [
		{"mobs": 20.0, "ground": 34.0, "step": 14.0, "shown": 0.5, "colour": 15.0},
		{"mobs": 40.0, "ground": 34.0, "step": -6.0, "shown": 0.9, "colour": 9.0},
		{"mobs": 24.0, "ground": 34.0, "step": 10.0, "shown": 0.8, "colour": 7.0},
	]
	var worst := TOOL.worst(looks)
	assert_eq(worst["step"], -6.0, "the smallest step, whichever way it goes")
	assert_eq(worst["mobs"], 40.0, "with its own lightness")
	assert_eq(worst["shown"], 0.5, "the least outline of any facing")
	assert_eq(worst["colour"], 7.0, "the least colour of any facing")
	assert_eq(worst["by_facing"], [14.0, -6.0, 10.0], "and every step, to see which way")
	assert_eq(looks[1]["shown"], 0.9, "the looks themselves stay as read")


func test_a_new_hero_report_has_all_four_facings() -> void:
	var seen := 0
	for act in DirAccess.get_directories_at(REPORTS):
		for zone in DirAccess.get_directories_at(REPORTS.path_join(act)):
			var folder := REPORTS.path_join(act).path_join(zone)
			for name in DirAccess.get_files_at(folder):
				if not name.begins_with("hero_contrast") or not name.ends_with(".json"):
					continue
				seen += 1
				if act.path_join(zone) in ONE_FACING:
					continue
				var path := folder.path_join(name)
				var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
				var facings: Array = report.get("facings", [])
				assert_eq(facings.size(), TOOL.FACINGS.size(), "%s: facings" % path)
	assert_true(seen >= ONE_FACING.size(), "the reports were found, %d" % seen)


func test_only_its_own_look_makes_a_report_stale() -> void:
	var now := MobContrastReport.picture_sha256(ZONE)
	var looks := PaintedPicture.looks()
	looks["act4_rathsolas"]["exposure"] = 0.1
	looks["sandbox"]["paint"] = 0.1
	looks["act9_new"] = {"exposure": 1.0}
	assert_eq(MobContrastReport.picture_sha256(ZONE, looks), now, "another zone's look")
	for key: String in looks["act3_doirewood"]:
		var other := looks.duplicate(true)
		other["act3_doirewood"][key] = "ffffff" if other["act3_doirewood"][key] is String else 0.01
		assert_true(MobContrastReport.picture_sha256(ZONE, other) != now, "its own %s" % key)


func test_the_shader_and_all_it_includes_make_a_report_stale() -> void:
	var looks := PaintedPicture.looks()
	var code := FileAccess.get_file_as_string(PaintedPicture.SHADER.resource_path)
	var now := MobContrastReport.picture_sha256(ZONE)
	var shader := _scratch("p.gdshader", code.replace("\r\n", "\n"))
	assert_eq(MobContrastReport.picture_sha256(ZONE, looks, shader), now, "the same shader")
	_scratch("p.gdshader", code.replace("\r\n", "\n").replace("\n", "\r\n"))
	assert_eq(MobContrastReport.picture_sha256(ZONE, looks, shader), now, "other line endings")
	_scratch("p.gdshader", code + "uniform float more = 1.0;\n")
	assert_true(MobContrastReport.picture_sha256(ZONE, looks, shader) != now, "a new line")
	_scratch("p.gdshader", '#include "p.gdshaderinc"\n' + code)
	_scratch("p.gdshaderinc", "const float A = 1.0;")
	var before := MobContrastReport.picture_sha256(ZONE, looks, shader)
	_scratch("p.gdshaderinc", "const float A = 2.0;")
	assert_true(MobContrastReport.picture_sha256(ZONE, looks, shader) != before, "an include")


func test_every_kind_of_report_fails_on_another_picture() -> void:
	var zone := Node3D.new()
	var markers := Node3D.new()
	markers.name = "Markers"
	zone.add_child(markers)
	var packs := Node3D.new()
	packs.name = "Packs"
	markers.add_child(packs)
	var report := {
		"zone": ZONE,
		"built_sha256": ZoneLoadReport.built_sha256(ZONE),
		"picture_sha256": MobContrastReport.picture_sha256(ZONE),
	}
	for stale: bool in [false, true]:
		if stale:
			report["picture_sha256"] = "of another look"
		var path := _scratch("report.json", JSON.stringify(report))
		var wrong := 1 if stale else 0
		assert_eq(MobContrastReport.problems(path, zone).size(), wrong, "mobs")
		assert_eq(MobContrastReport.hero_problems(path, zone).size(), wrong, "hero")
		assert_eq(MobContrastReport.way_problems(path, 0).size(), wrong, "way")
	report.erase("picture_sha256")
	var bare := _scratch("report.json", JSON.stringify(report))
	assert_eq(MobContrastReport.problems(bare, zone).size(), 1, "none at all, and not listed")
	zone.free()


func test_a_report_of_an_older_picture_leaves_the_list_once_measured() -> void:
	for name in MobContrastReport.UNPAINTED:
		var path := MobContrastReport.REPORTS + name
		assert_true(FileAccess.file_exists(path), "%s: no such report" % name)
		var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		assert_false(report.has("picture_sha256"), "%s is measured again: unlist it" % name)


func test_every_zone_is_found_in_the_look_file_by_its_scene() -> void:
	for name: String in TestMenu.ZONES:
		var path := TestMenu.zone_scene(name)
		var zone: Node = (load_once(path) as PackedScene).instantiate()
		assert_eq(MobContrastReport.zone_id(path), zone.get_meta("zone_id", ""), path)
		zone.free()


func test_the_tool_reads_the_painted_picture_or_nothing() -> void:
	var bench := Bench.new()
	tree.root.add_child(bench)
	assert_false(TOOL.painted_as(bench._rig, ZONE), "another look: no zone is loaded")
	var picture: PaintedPicture = bench._rig.find_children("*", "PaintedPicture", true, false)[0]
	picture.wear(PaintedPicture.look_of("act3_doirewood"))
	assert_true(TOOL.painted_as(bench._rig, ZONE), "painted in the zone's look")
	PaintedPicture.on = false
	assert_false(TOOL.painted_as(bench._rig, ZONE), "switched off")
	bench.free()


func _scratch(name: String, text: String) -> String:
	DirAccess.make_dir_recursive_absolute(SCRATCH)
	var path := SCRATCH.path_join(name)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	return path
