extends "res://tests/test_case.gd"
## The hero's hit reactions: which clip answers a hit, that it shows on the next frame, what may
## interrupt what, and that the shipped clips are what the metadata says they are.

const FRAME := 1.0 / 60.0
const UPPER: Array[String] = ["Spine", "Chest", "UpperChest", "Neck", "Head", "LeftUpperArm"]
const LEGS: Array[String] = [
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"
]

var hero: Node3D
var skeleton: Skeleton3D
var reactions: HitReactions
## Bone poses as drawn: Skeleton3D puts the unmodified pose back after the modifiers ran.
var drawn: Dictionary = {}
var markers: Array[StringName] = []


func before_each() -> void:
	hero = load("res://assets/animation/hero_hits.glb").instantiate()
	tree.root.add_child(hero)
	skeleton = hero.find_children("*", "Skeleton3D", true, false)[0]
	reactions = HitReactions.new()
	skeleton.add_child(reactions)
	reactions.modification_processed.connect(_record)
	reactions.marker_reached.connect(func(marker: StringName) -> void: markers.append(marker))


func after_each() -> void:
	hero.free()


func _record() -> void:
	for bone in skeleton.get_bone_count():
		drawn[skeleton.get_bone_name(bone)] = skeleton.get_bone_global_pose(bone)


## Runs the modifier for some time without waiting for real frames.
func _advance(frames: int) -> void:
	for i in frames:
		skeleton.advance(FRAME)
		skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)  # else at the frame's end


func _hit(side: Vector3, weight: HitReactions.Weight) -> StringName:
	return reactions.react(Transform3D.IDENTITY, side, weight)


func _head() -> Vector3:
	return (drawn["Head"] as Transform3D).origin


func _setup_manual() -> void:
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL


func test_side_is_read_from_the_heros_facing() -> void:
	var facing_north := Transform3D.IDENTITY
	assert_eq(HitReactions.side_of(facing_north, Vector3(0, 0, -2)), &"front")
	assert_eq(HitReactions.side_of(facing_north, Vector3(0, 0, 2)), &"back")
	assert_eq(HitReactions.side_of(facing_north, Vector3(-2, 0, 0.5)), &"left")
	assert_eq(HitReactions.side_of(facing_north, Vector3(2, 0, 0.5)), &"right")
	# the same attacker, once the hero has turned and moved
	var yaw := Player.facing_yaw(Vector3(1, 0, 0))
	var facing_east := Transform3D(Basis(Vector3.UP, yaw), Vector3(5, 0, 5))
	assert_eq(HitReactions.side_of(facing_east, Vector3(8, 0, 5)), &"front")
	assert_eq(HitReactions.side_of(facing_east, Vector3(5, 0, 8)), &"right")
	assert_eq(HitReactions.side_of(facing_east, Vector3(5, 0, 2)), &"left")
	assert_eq(HitReactions.side_of(facing_east, facing_east.origin), &"front", "on top of the hero")


func test_clip_follows_side_and_weight_and_flinches_alternate() -> void:
	assert_eq(_hit(Vector3(0, 0, -1), HitReactions.Weight.LIGHT), &"flinch_front_a")
	assert_eq(_hit(Vector3(0, 0, -1), HitReactions.Weight.LIGHT), &"flinch_front_b")
	assert_eq(_hit(Vector3(-1, 0, 0), HitReactions.Weight.LIGHT), &"flinch_left_a")
	assert_eq(_hit(Vector3(1, 0, 0), HitReactions.Weight.HEAVY), &"stagger_right")
	assert_eq(_hit(Vector3(0, 0, 1), HitReactions.Weight.KILL), &"death_back")


func test_flinch_never_cuts_a_stagger_and_nothing_cuts_a_death() -> void:
	_setup_manual()
	_hit(Vector3(0, 0, -1), HitReactions.Weight.HEAVY)
	_advance(5)
	assert_eq(_hit(Vector3(0, 0, -1), HitReactions.Weight.LIGHT), &"")
	assert_eq(reactions.current_kind(), &"stagger")
	assert_eq(_hit(Vector3(1, 0, 0), HitReactions.Weight.HEAVY), &"stagger_right", "restarts")
	assert_eq(_hit(Vector3(0, 0, -1), HitReactions.Weight.KILL), &"death_front")
	_advance(200)
	for weight: HitReactions.Weight in HitReactions.Weight.values():
		assert_eq(_hit(Vector3(0, 0, 1), weight), &"", "dead bodies don't react")
	assert_eq(reactions.current_kind(), &"death")
	reactions.revive()
	assert_eq(_hit(Vector3(0, 0, 1), HitReactions.Weight.LIGHT), &"flinch_back_a")


func test_every_reaction_shows_on_the_very_next_frame() -> void:
	_setup_manual()
	var sides := [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]
	for weight: HitReactions.Weight in HitReactions.Weight.values():
		for side: Vector3 in sides:
			reactions.revive()
			var before := _pose_heads()
			var clip := _hit(side, weight)
			_advance(1)
			var moved := 0.0
			for bone: String in before:
				var now := (drawn[bone] as Transform3D).origin
				moved = maxf(moved, now.distance_to(before[bone]))
			assert_true(moved > 0.04, "%s moved %.3f m on its first frame" % [clip, moved])


func _pose_heads() -> Dictionary:
	var at := {}
	for bone: String in ["Head", "LeftHand", "RightHand"]:
		at[bone] = skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
	return at


func test_it_shows_in_the_running_game_without_help() -> void:
	# no manual stepping: a hit between two frames is in the next frame's pose
	var rest := skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin
	await tree.process_frame
	_hit(Vector3(0, 0, -1), HitReactions.Weight.LIGHT)
	drawn.clear()
	await tree.process_frame
	await tree.process_frame
	assert_true(drawn.has("Head"), "the modifier ran")
	if drawn.has("Head"):
		assert_true(_head().distance_to(rest) > 0.04, "the head has moved")


func test_flinch_leaves_the_legs_and_hips_to_the_animation_below() -> void:
	_setup_manual()
	# a made-up stride underneath
	var knee := skeleton.find_bone("LeftLowerLeg")
	skeleton.set_bone_pose_rotation(
		knee, skeleton.get_bone_pose_rotation(knee) * Quaternion(Vector3.RIGHT, 0.6)
	)
	var before := {}
	for bone in LEGS + ["Hips"] as Array[String]:
		before[bone] = skeleton.get_bone_global_pose(skeleton.find_bone(bone))
	_hit(Vector3(0, 0, -1), HitReactions.Weight.LIGHT)
	assert_false(reactions.is_full_body())
	for i in 24:
		_advance(1)
		for bone: String in before:
			var off := (drawn[bone] as Transform3D).origin.distance_to(before[bone].origin)
			assert_true(off < 0.0001, "%s moved %.4f m" % [bone, off])


func test_flinch_adds_to_the_pose_below_and_gives_it_back() -> void:
	_setup_manual()
	var chest := skeleton.find_bone("Chest")
	var bent := skeleton.get_bone_pose_rotation(chest) * Quaternion(Vector3.RIGHT, 0.4)
	skeleton.set_bone_pose_rotation(chest, bent)
	var before := skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin
	var clip := _hit(Vector3(0, 0, -1), HitReactions.Weight.LIGHT)
	_advance(4)
	assert_true(_head().distance_to(before) > 0.12, "peaks within 4 frames")
	_advance(int(reactions.metadata(clip)["frames"]))
	assert_eq(reactions.current_kind(), &"", "the body is free again")
	assert_true(skeleton.get_bone_pose_rotation(chest).is_equal_approx(bent), "base untouched")
	assert_true(_head().distance_to(before) < 0.005, "ends where the animation below is")


func test_a_new_flinch_restarts_without_a_jump_back() -> void:
	_setup_manual()
	var rest := skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin
	_hit(Vector3(0, 0, -1), HitReactions.Weight.LIGHT)
	_advance(5)
	var bent := _head().distance_to(rest)
	_hit(Vector3(0, 0, -1), HitReactions.Weight.LIGHT)
	_advance(1)
	assert_true(_head().distance_to(rest) > bent, "the second hit drives on from the first")


func test_stagger_starts_from_the_pose_the_hero_was_in() -> void:
	_setup_manual()
	var knee := skeleton.find_bone("RightLowerLeg")
	skeleton.set_bone_pose_rotation(
		knee, skeleton.get_bone_pose_rotation(knee) * Quaternion(Vector3.RIGHT, 1.2)
	)
	var foot := skeleton.get_bone_global_pose(skeleton.find_bone("RightFoot")).origin
	_hit(Vector3(0, 0, -1), HitReactions.Weight.HEAVY)
	_advance(1)
	var jump := (drawn["RightFoot"] as Transform3D).origin.distance_to(foot)
	assert_true(jump < 0.12, "the lifted foot jumped %.2f m" % jump)


func test_stagger_travel_matches_its_metadata_and_direction() -> void:
	_setup_manual()
	var yaw := Player.facing_yaw(Vector3(1, 0, 0))
	var facing_east := Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
	var clip := reactions.react(facing_east, Vector3(3, 0, 0), HitReactions.Weight.HEAVY)
	var moved := Vector3.ZERO
	for i in 70:
		_advance(1)
		moved += reactions.take_travel()
	var distance: float = reactions.metadata(clip)["root_travel"]["distance"]
	assert_true(distance >= 0.5 and distance <= 1.0, "spec 0002's knockback range")
	assert_almost_eq(moved, Vector3(-distance, 0, 0), 0.01, "away from the attacker")


func test_stagger_keeps_planted_feet_still_when_the_hero_is_moved_by_it() -> void:
	_setup_manual()
	for side: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		reactions.revive()
		var clip := _hit(side, HitReactions.Weight.HEAVY)
		reactions._carry_hips = Vector3.ZERO
		# the clip's own first pose, so only the clip is measured
		_pose_from(clip)
		var facing := Basis(Vector3.UP, PI)  # the model faces +Z, the hero -Z
		var root := Vector3.ZERO
		var tracks := {"l": [], "r": []}
		for i in 57:
			_advance(1)
			root += reactions.take_travel()
			for foot: String in tracks:
				var toes := "LeftToes" if foot == "l" else "RightToes"
				tracks[foot].append(facing * (drawn[toes] as Transform3D).origin + root)
		for foot: String in tracks:
			for stance: Array in reactions.metadata(clip)["planted_frames"][foot]:
				# the last frames hand over to the animation below
				var held: Array = tracks[foot].slice(
					maxi(int(stance[0]) - 1, 0), mini(stance[1], 48)
				)
				for at: Vector3 in held:
					var slid := Vector2(at.x - held[0].x, at.z - held[0].z).length()
					assert_true(slid < 0.003, "%s slides %s by %.4f m" % [clip, foot, slid])


func _pose_from(clip: StringName) -> void:
	var player: AnimationPlayer = hero.find_children("*", "AnimationPlayer", true, false)[0]
	var animation := player.get_animation(clip)
	for i in animation.get_track_count():
		var bone := skeleton.find_bone(animation.track_get_path(i).get_concatenated_subnames())
		if animation.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			skeleton.set_bone_pose_rotation(bone, animation.rotation_track_interpolate(i, 0.0))
		elif animation.track_get_type(i) == Animation.TYPE_POSITION_3D:
			skeleton.set_bone_pose_position(bone, animation.position_track_interpolate(i, 0.0))


func test_death_lies_still_on_the_ground_until_revived() -> void:
	_setup_manual()
	for side: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		reactions.revive()
		var clip := _hit(side, HitReactions.Weight.KILL)
		_advance(int(reactions.metadata(clip)["frames"]))
		var end := _head()
		assert_true(end.y < 0.35, "%s: the head is down (%.2f m)" % [clip, end.y])
		_advance(120)
		assert_true(_head().distance_to(end) < 0.0001, "%s holds its last frame" % clip)
		assert_true(reactions.is_full_body())


func test_cancelled_stagger_hands_the_body_back() -> void:
	_setup_manual()
	var before := skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin
	_hit(Vector3(0, 0, -1), HitReactions.Weight.HEAVY)
	_advance(6)
	reactions.cancel_stagger()
	_advance(10)
	assert_eq(reactions.current_kind(), &"")
	_advance(1)
	assert_true(_head().distance_to(before) < 0.005, "back on the animation below")


func test_a_stagger_keeps_the_grip_on_a_weapon() -> void:
	_setup_manual()
	var finger := skeleton.find_bone("RightIndexProximal")
	var closed := skeleton.get_bone_pose_rotation(finger) * Quaternion(Vector3.RIGHT, 1.0)
	skeleton.set_bone_pose_rotation(finger, closed)
	var seen: Array[Quaternion] = []
	reactions.modification_processed.connect(
		func() -> void: seen.append(skeleton.get_bone_pose_rotation(finger))
	)
	_hit(Vector3(0, 0, -1), HitReactions.Weight.HEAVY)
	_advance(3)
	assert_true(seen[2].is_equal_approx(closed), "the finger stays closed")


func test_held_arms_follow_the_chest_only() -> void:
	_setup_manual()
	reactions.hold_arms = true
	var arm := skeleton.find_bone("LeftUpperArm")
	var own := skeleton.get_bone_pose_rotation(arm)
	var seen: Array[Quaternion] = []
	reactions.modification_processed.connect(
		func() -> void: seen.append(skeleton.get_bone_pose_rotation(arm))
	)
	_hit(Vector3(0, 0, -1), HitReactions.Weight.LIGHT)
	_advance(6)
	assert_eq(seen.size(), 6)
	for turn in seen:
		assert_true(turn.is_equal_approx(own), "the arm keeps its hold on the weapon")


func test_markers_fire_once_and_in_order() -> void:
	var clip := _hit(Vector3(0, 0, -1), HitReactions.Weight.HEAVY)
	_setup_manual()
	_advance(70)
	await tree.process_frame
	var expected: Array[StringName] = []
	for e: Dictionary in reactions.metadata(clip)["sound_events"]:
		expected.append(StringName(e["marker"]))
	assert_eq(expected[0], &"effort")
	assert_eq(markers, expected)


func test_every_clip_is_in_the_asset_at_60_fps_with_every_bone() -> void:
	var player: AnimationPlayer = hero.find_children("*", "AnimationPlayer", true, false)[0]
	var meta: Dictionary = reactions.clip_data.data
	assert_eq(meta.size(), 16, "8 flinches, 4 staggers, 4 deaths")
	for clip: String in meta:
		assert_true(player.has_animation(clip), clip)
		var animation := player.get_animation(clip)
		assert_almost_eq(animation.length, meta[clip]["duration"], 0.001, clip)
		var tracks: Array[String] = []
		for i in animation.get_track_count():
			tracks.append(animation.track_get_path(i).get_concatenated_subnames())
		var bones: Array = meta[clip]["bones"]
		for bone: String in bones:
			assert_true(bone in tracks, "%s has no %s track" % [clip, bone])
		for bone in UPPER:
			assert_true(bone in bones, "%s has no %s" % [clip, bone])
		for bone in LEGS:
			assert_eq(bone in bones, meta[clip]["kind"] != "flinch", "%s: %s" % [clip, bone])
		assert_eq("LeftIndexDistal" in bones, meta[clip]["kind"] == "death", "%s: grip" % clip)
