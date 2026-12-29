extends "res://tests/test_case.gd"
## tools/world/levels/mob_contrast.gd --hero: the same spot gets the same answer, whatever
## was measured before it and wherever the mouse is (#291). His lit side and his dark side
## differ by up to 8 L*, as much as the whole limit.

const TOOL := preload("res://tools/world/levels/mob_contrast.gd")
const REPORTS := "res://docs/world/levels"
## Hero reports from before the four facings. Their weakest spots were read again on #291.
## Take a zone out when it is measured again; never add one.
const ONE_FACING: Array[String] = [
	"act1/ballywrack",
	"act1/drowned_strand",
	"act1/wrack_mothers_lair",
	"act2/barrowdeep",
	"act2/dunkeel",
	"act2/ember_mines",
	"act2/slieve_morne",
	"act3/doirewood",
	"act3/kilfarrow",
	"act3/thorn_abbey",
	"act4/hospice_last_lantern",
	"act4/queens_rath",
	"act4/rathsolas",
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
