extends "res://tests/test_case.gd"
## The chaser's blow with the oar, posed on its own body by the game's importer (spec 0007).

const CLIPS := "res://assets/animation/sluagh_attacks.glb"
const BODY := "res://assets/characters/sluagh.glb"
const OAR := "res://assets/models/mobs/oar.glb"
const CHASER := "res://data/enemies/chaser.tres"
## Metres of the oar's tip above the top of the head, and the top of the head above its joint.
const RAISED := 0.6
const HEAD_TOP := 0.13

var body: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var tip := Vector3.ZERO
var grip := Transform3D.IDENTITY


func test_the_blow_lands_when_the_wind_up_ends() -> void:
	var strike := ClipLibrary.open(CLIPS).clip(&"sluagh_strike")
	var chaser: ChaserData = load(CHASER)
	assert_false(strike.loop)
	assert_eq(strike.events["contact"], chaser.windup_time, "the contact is the rule's own moment")
	assert_almost_eq(
		strike.length, chaser.windup_time + chaser.rest_time, 0.001, "over when it may strike again"
	)


func test_the_feet_stand_from_the_end_of_the_turn() -> void:
	var strike := ClipLibrary.open(CLIPS).clip(&"sluagh_strike")
	var chaser: ChaserData = load(CHASER)
	for foot in 2:
		for time: float in [chaser.strike_turn_time + 0.001, 0.4, chaser.windup_time, 1.0]:
			assert_true(
				strike.is_planted(foot, time / strike.length), "foot %d at %.2f s" % [foot, time]
			)


func test_the_oar_goes_up_and_comes_down_in_the_circle() -> void:
	_dress()
	var chaser: ChaserData = load(CHASER)
	var time := 0.2
	while time <= 0.481:
		var at := _tip_at(time)
		var head := skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin.y + HEAD_TOP
		assert_true(at.y - head >= RAISED, "%.2f m over the head at %.3f s" % [at.y - head, time])
		time += 1.0 / 60.0
	var landed := _tip_at(chaser.windup_time)
	assert_true(landed.z >= 2.0 and landed.z <= 2.4, "%.2f m ahead" % landed.z)
	assert_true(landed.y > -0.02 and landed.y < 0.12, "%.2f m above the floor" % landed.y)
	var from_middle := Vector2(landed.x, landed.z - chaser.strike_ahead).length()
	assert_true(
		from_middle <= chaser.strike_radius, "%.2f m from the circle's middle" % from_middle
	)
	body.free()


func test_it_is_spent_after_the_blow() -> void:
	_dress()
	var chaser: ChaserData = load(CHASER)
	var time := chaser.windup_time
	while time <= chaser.windup_time + 0.601:
		var at := _tip_at(time)
		var waist := skeleton.get_bone_global_pose(skeleton.find_bone("Spine")).origin.y
		assert_true(at.y < waist, "tip at %.2f m, waist at %.2f m, %.2f s" % [at.y, waist, time])
		time += 1.0 / 60.0
	body.free()


func _dress() -> void:
	body = (load(BODY) as PackedScene).instantiate()
	tree.root.add_child(body)
	skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	player = body.find_children("*", "AnimationPlayer", true, false)[0]
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var library := AnimationLibrary.new()
	library.add_animation("strike", ClipLibrary.open(CLIPS).clip(&"sluagh_strike").animation)
	player.add_animation_library("oar", library)
	player.play("oar/strike")
	var hang: Dictionary = (
		ClipLibrary.read_json(CLIPS.get_basename() + ".clips.json")["sluagh_strike"]["weapon_grip"]
	)
	var p: Array = hang["position"]
	var q: Array = hang["quaternion"]
	grip = Transform3D(Basis(Quaternion(q[0], q[1], q[2], q[3])), Vector3(p[0], p[1], p[2]))
	var oar: Node = (load(OAR) as PackedScene).instantiate()
	var mesh: MeshInstance3D = oar.find_children("*", "MeshInstance3D", true, false)[0]
	tip = Vector3(0.0, mesh.get_aabb().end.y, 0.0)
	oar.free()


func _tip_at(time: float) -> Vector3:
	player.seek(time, true)
	return skeleton.get_bone_global_pose(skeleton.find_bone("RightHand")) * grip * tip
