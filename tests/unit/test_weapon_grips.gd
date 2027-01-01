extends "res://tests/test_case.gd"
## Design's grip limits for the stand/walk/run holds of every character kit
## (PR 32 review, PROPOSED): handle within 25 deg (+2 tolerance) of the knuckle
## line, weapon wrist within 10 deg of the forearm line, and no one-frame hand
## turn more than 2.5 deg above the clip's typical frame in stand and walk.
## Finger skin touches the handle (gap of 0.5 cm at most), so an item that keeps its
## angle but floats outside the fist fails too, as does a wrist that kinks.
## The palm itself stays within joint_limits.json's grip gap of whatever it holds, on every
## frame (issues #89 and #130, spec 0004 section 5b). The limits, which hand holds what and the
## shipped clips that miss are the files tools/animation/clip_checks.py reads.

const Probe := preload("res://tests/support/kit_grip_probe.gd")
const LIMITS := "res://tools/animation/joint_limits.json"
const SPEC := "res://tools/animation/hold_spec.json"
const KNOWN := "res://tools/animation/known_failures.json"
const KNUCKLE_MAX := 27.0
const WRIST_MAX := 10.0
const TURN_MAX := 2.5
const FINGER_GAP_MAX := 0.5
const GAITS := ["idle", "walk", "run"]
## kit -> [hand, held item, knuckle check]. The wand is a pinch grip and the
## focus is not gripped, so neither is held to the knuckle line.
const HOLDS := {
	"warrior": [["Right", "MainHand_Sparth", true], ["Left", "MainHand_Sparth", true]],
	"warrior_alt": [["Right", "MainHand_BeardedAxe", true]],
	"ranger": [["Left", "MainHand_Longbow", true]],
	"ranger_alt": [["Right", "MainHand_Skean", true], ["Left", "OffHand_Skean", true]],
	"mage": [["Right", "MainHand_Staff", true]],
	"mage_alt": [["Right", "MainHand_Wand", false], ["Left", "OffHand_Focus", false]],
}


func _check_kit(kit: String) -> void:
	var probe := Probe.new()
	assert_true(probe.load_kit("res://assets/characters/%s.glb" % kit, tree.root), kit + " loads")
	for hold in HOLDS[kit]:
		for gait in GAITS:
			var m: Dictionary = probe.sample(gait, hold[0], hold[1])
			var tag := "%s %s %s (%s)" % [kit, gait, hold[0], hold[1]]
			# guard: a clip that never poses the skeleton would pass every limit
			assert_true(Probe.peak(m["turn"]) > 0.05, tag + " clip does not move the hand")
			var wrist: float = Probe.peak(m["wrist"])
			assert_true(
				wrist <= WRIST_MAX, "%s wrist bend %.1f deg > %.0f" % [tag, wrist, WRIST_MAX]
			)
			if hold[2]:
				var k: float = Probe.peak(m["knuckle"])
				assert_true(
					k <= KNUCKLE_MAX,
					"%s handle %.1f deg off the knuckle line > %.0f" % [tag, k, KNUCKLE_MAX]
				)
				var gap: float = probe.finger_gap(gait, hold[0], hold[1])
				assert_true(
					gap <= FINGER_GAP_MAX,
					"%s fingers %.1f cm off the handle > %.1f" % [tag, gap, FINGER_GAP_MAX]
				)
			if gait != "run":
				var t: float = Probe.turn_excess(m["turn"])
				assert_true(
					t <= TURN_MAX, "%s hand jumps %.1f deg in one frame > %.1f" % [tag, t, TURN_MAX]
				)
	probe.free_kit()


func test_two_handed_axe_grip() -> void:
	_check_kit("warrior")


func test_one_handed_axe_grip() -> void:
	_check_kit("warrior_alt")


func test_bow_grip() -> void:
	_check_kit("ranger")


func test_skean_grips() -> void:
	_check_kit("ranger_alt")


func test_staff_grip() -> void:
	_check_kit("mage")


func test_wand_and_focus() -> void:
	_check_kit("mage_alt")


func test_every_palm_stays_on_what_it_holds() -> void:
	var limits := _read(LIMITS)
	var measured := 0
	for setup: Dictionary in _read(SPEC)["setups"].values():
		var kit: String = setup["kit"]
		var probe := Probe.new()
		assert_true(
			probe.load_kit("res://assets/characters/%s.glb" % kit, tree.root), kit + " loads"
		)
		for grip: Dictionary in setup["grips"]:
			if grip["kind"] == "strapped" or grip.has("when"):
				continue  # a shield on the forearm, or a hand that only casts
			var side: String = grip["hand"]
			var item: String = grip["items"][0]
			var palm := probe.palm_point(side, limits["palm_depth_m"], limits["palm_back_m"])
			for gait: String in GAITS:
				var gap := Probe.peak(probe.palm_gaps(gait, side, item, palm))
				var limit := _gap_limit(kit, gait, side, limits["grip_gap_cm"])
				assert_true(
					gap <= limit,
					"%s %s %s palm %.2f cm off %s > %.1f" % [kit, gait, side, gap, item, limit]
				)
				measured += 1
		probe.free_kit()
	assert_eq(measured, 27, "three gaits for each of the nine hands that hold something")


func test_point_gap_to_a_cylinder() -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.02
	cylinder.bottom_radius = 0.02
	cylinder.height = 1.0
	cylinder.radial_segments = 128
	var faces := cylinder.get_faces()
	for turn: float in [0.0, 1.0, 2.5, 4.0]:
		var out := Vector3(cos(turn), 0.0, sin(turn))
		assert_almost_eq(
			Probe.point_gap(out * 0.05 + Vector3.UP * 0.2, faces), 0.03, 1e-4, "beside it"
		)
	assert_almost_eq(Probe.point_gap(Vector3.UP * 0.7, faces), 0.2, 1e-4, "past its end")


## The limit, or how far an approved hold in known_failures.json already is: no worse than that.
func _gap_limit(kit: String, clip: String, side: String, limit: float) -> float:
	for known: Dictionary in _read(KNOWN)["failures"]:
		if (
			[known["file"], known["clip"], known["hand"], known["check"]]
			== [kit, clip, side, "grip"]
		):
			return known["worst"]
	return limit


static func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))
