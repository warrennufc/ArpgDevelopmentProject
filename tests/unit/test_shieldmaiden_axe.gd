extends "res://tests/unit/test_hero_axe.gd"
## The two-handed axe in the shieldmaiden's hands (#249): every test of his, on her own
## skeleton with her own clips, and the numbers of her swing that the rules ask for.

## Most a wrist may bend, in degrees (docs/animation/weapon-handling.md).
const MOST_BEND := 60.0


func _init() -> void:
	body = HeroKind.FEMALE


func test_her_swing_has_his_times() -> void:
	var his := HeroModel.library(HeroKind.MALE).clip(PlayerAttack.CLIP)
	var hers := HeroModel.library(HeroKind.FEMALE).clip(PlayerAttack.CLIP)
	assert_true(hers.animation != his.animation, "a clip of her own")
	assert_eq(hers.contact, his.contact)
	assert_eq(hers.cancel_from, his.cancel_from)
	assert_eq(hers.length, his.length)
	assert_eq(hers.contacts, his.contacts)
	assert_eq(hers.grip, his.grip)


func test_her_wrists_stay_near_straight() -> void:
	await _open()
	var worst := [0.0, 0.0]
	var skeleton := stage.player.model.skeleton
	stage.player.model.held.modification_processed.connect(
		func() -> void:
			for side in 2:
				var joints := ["LowerArm", "Hand", "MiddleProximal"].map(
					func(part: String) -> Vector3:
						var bone := skeleton.find_bone(["Left", "Right"][side] + part)
						return skeleton.get_bone_global_pose(bone).origin
				)
				var bend: float = (joints[1] - joints[0]).angle_to(joints[2] - joints[1])
				worst[side] = maxf(worst[side], rad_to_deg(bend))
	)
	await stage.tap(&"attack_primary")
	await stage.seconds(1.3)
	await _run_and_dodge("warrior_leap", [&"move_up", &"move_down"])
	for side in 2:
		var who: String = ["left", "right"][side]
		assert_true(worst[side] <= MOST_BEND, "%s wrist bent %.0f degrees" % [who, worst[side]])
