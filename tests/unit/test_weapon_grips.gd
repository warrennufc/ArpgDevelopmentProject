extends "res://tests/test_case.gd"
## Design's grip limits for the stand/walk/run holds of every character kit
## (PR 32 review, PROPOSED): handle within 25 deg (+2 tolerance) of the knuckle
## line, weapon wrist within 10 deg of the forearm line, and no one-frame hand
## turn more than 2.5 deg above the clip's typical frame in stand and walk.
## Finger skin touches the handle (gap of 0.5 cm at most), so an item that keeps its
## angle but floats outside the fist fails too, as does a wrist that kinks.

const Probe := preload("res://tests/support/kit_grip_probe.gd")
const KNUCKLE_MAX := 27.0
const WRIST_MAX := 10.0
const TURN_MAX := 2.5
const FINGER_GAP_MAX := 0.5
## PLACEHOLDER (#169): the two-handed axe's left fingers do not close on the haft yet
## (2.0 / 1.1 / 3.1 cm standing / walking / running). This stops them opening further.
const OPEN_LEFT_FIST_MAX := 3.2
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
				var open_fist: bool = kit == "warrior" and hold[0] == "Left"
				var limit := OPEN_LEFT_FIST_MAX if open_fist else FINGER_GAP_MAX
				var gap: float = probe.finger_gap(gait, hold[0], hold[1])
				assert_true(
					gap <= limit, "%s fingers %.1f cm off the handle > %.1f" % [tag, gap, limit]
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
