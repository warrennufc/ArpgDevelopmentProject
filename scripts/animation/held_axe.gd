class_name HeldAxe
extends SkeletonModifier3D
## Puts the two-handed axe in the hero's fists. The right hand carries it, sliding
## along the haft as the clip says; the left arm then bends so that its fist is on
## the haft too, whatever blends, breath or flinches did to the chest and arms.
##
## Add as a child of the character's Skeleton3D after everything that moves the body
## (HitReactions) and before JointHelpers, then call setup().

const SIDES: Array[String] = ["Left", "Right"]
const CHAIN: Array[String] = ["Shoulder", "UpperArm", "LowerArm", "Hand"]
## Share of the arm's full length the left fist may reach for, so it never locks.
const REACH := 0.998

## The axe, its butt at the origin, haft along +Y and edge along +Z.
var axe: Node3D
## Metres from the butt to the right fist, as shown.
var grip := 0.0

var _animator: HeroAnimator
var _seat: Transform3D
var _seat_grip := 0.0
var _bones: Array[PackedInt32Array] = [[], []]
var _in_rig: Array[PackedInt32Array] = [[], []]
## The left fist on the haft: place and turn against the axe.
var _fist := Transform3D.IDENTITY
var _fist_turn := Quaternion.IDENTITY
## What is left of the old clip's grip after a change of clips.
var _slide_left := 0.0
var _place_left := Vector3.ZERO
var _turn_left := Quaternion.IDENTITY
var _halflife := 0.05
var _changed := false
var _fresh := true


## info is the "axe" entry of hero_axe.clips.json.
func setup(animator: HeroAnimator, model: Node3D, info: Dictionary) -> void:
	_animator = animator
	axe = model
	var place: Array = info["place"]
	var turn: Array = info["turn"]
	_seat = Transform3D(
		Basis(Quaternion(turn[0], turn[1], turn[2], turn[3]).normalized()),
		Vector3(place[0], place[1], place[2])
	)
	_seat_grip = info["grip_right"]
	grip = _seat_grip
	var skeleton := get_skeleton()
	skeleton.add_child(axe)
	for side in 2:
		for part in CHAIN:
			_bones[side].append(skeleton.find_bone(SIDES[side] + part))
			_in_rig[side].append(animator.rig.names.find(SIDES[side] + part))
	animator.clip_changed.connect(_on_clip_changed)


func _on_clip_changed(halflife: float) -> void:
	_changed = true
	_halflife = halflife


## The axe against the right hand with that fist grip metres from the butt.
func _in_hand(along: float) -> Transform3D:
	return _seat.translated_local(Vector3.DOWN * (along - _seat_grip))


func _process_modification_with_delta(delta: float) -> void:
	if _animator == null:
		return
	var skeleton := get_skeleton()
	var swing := _animator.swing
	var wanted_grip := swing.grip_along(_seat_grip) if swing != null else _seat_grip
	var wanted := _clip_fist(wanted_grip)
	var wanted_turn := wanted.basis.get_rotation_quaternion()
	if _fresh:
		_fresh = false
		_changed = false
	elif _changed:
		_changed = false
		_slide_left = grip - wanted_grip
		_place_left = _fist.origin - wanted.origin
		_turn_left = (_fist_turn * wanted_turn.inverse()).normalized()
	var kept := exp(-LocomotionMath.LN2 * delta / _halflife)
	_slide_left *= kept
	_place_left *= kept
	_turn_left = Quaternion.IDENTITY.slerp(_turn_left, kept)
	grip = wanted_grip + _slide_left
	_fist_turn = (_turn_left * wanted_turn).normalized()
	_fist = Transform3D(Basis(_fist_turn), wanted.origin + _place_left)

	var right := skeleton.get_bone_global_pose(_bones[1][3]).orthonormalized()
	axe.transform = right * _in_hand(grip)
	_reach(skeleton, _within_reach(skeleton, axe.transform * _fist))


## Left hand against the axe in the clip itself.
func _clip_fist(along: float) -> Transform3D:
	var pose := _animator.clip_pose()
	var hands: Array[Transform3D] = []
	for side in 2:
		var at := Transform3D.IDENTITY
		for i in CHAIN.size():
			var place := get_skeleton().get_bone_rest(_bones[side][i]).origin
			at *= Transform3D(Basis(pose.rotations[_in_rig[side][i]]), place)
		hands.append(at)
	return (hands[1] * _in_hand(along)).affine_inverse() * hands[0]


## Between two clips the haft may pass out of the left hand's reach. The fist then
## slides along it to the nearest spot he can hold, instead of letting go.
func _within_reach(skeleton: Skeleton3D, goal: Transform3D) -> Transform3D:
	var arm := _bones[0]
	var shoulder := skeleton.get_bone_global_pose(arm[1]).origin
	var most := skeleton.get_bone_rest(arm[2]).origin.length()
	most = (most + skeleton.get_bone_rest(arm[3]).origin.length()) * REACH
	var haft := axe.transform.basis.y.normalized()
	var to := goal.origin - shoulder
	if to.length() <= most:
		return goal
	var along := to.dot(haft)
	var room := most * most - (to - haft * along).length_squared()
	# Of the stretch of haft within reach, its nearer end.
	var spot := signf(along) * sqrt(maxf(room, 0.0))
	goal.origin += haft * (spot - along)
	return goal


## Bends the left arm so its hand is at goal, keeping the way the elbow points.
func _reach(skeleton: Skeleton3D, goal: Transform3D) -> void:
	var arm := _bones[0]
	var upper := skeleton.get_bone_global_pose(arm[1]).orthonormalized()
	var lower := skeleton.get_bone_global_pose(arm[2]).orthonormalized()
	var hand := skeleton.get_bone_global_pose(arm[3]).orthonormalized()
	var a := upper.origin.distance_to(lower.origin)
	var b := lower.origin.distance_to(hand.origin)
	var line := goal.origin - upper.origin
	var far := clampf(line.length(), absf(a - b) + 0.02, (a + b) * REACH)
	line = line.normalized()
	var was := (hand.origin - upper.origin).normalized()
	var swing := Quaternion(was, line)
	var bow := swing * (lower.origin - upper.origin)
	bow = (bow - line * bow.dot(line)).normalized()
	var along := (a * a + far * far - b * b) / (2.0 * far)
	var elbow := line * along + bow * sqrt(maxf(a * a - along * along, 0.0))
	var old_upper := swing * (lower.origin - upper.origin)
	var upper_turn := Quaternion(old_upper.normalized(), elbow.normalized()) * swing
	upper_turn = upper_turn * upper.basis.get_rotation_quaternion()
	var old_lower := (
		upper_turn * skeleton.get_bone_pose_rotation(arm[2]) * skeleton.get_bone_rest(arm[3]).origin
	)
	var lower_turn := Quaternion(old_lower.normalized(), (line * far - elbow).normalized())
	lower_turn = lower_turn * upper_turn * skeleton.get_bone_pose_rotation(arm[2])
	var above := skeleton.get_bone_global_pose(arm[0]).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(arm[1], (above.inverse() * upper_turn).normalized())
	skeleton.set_bone_pose_rotation(arm[2], (upper_turn.inverse() * lower_turn).normalized())
	skeleton.set_bone_pose_rotation(
		arm[3], (lower_turn.inverse() * goal.basis.get_rotation_quaternion()).normalized()
	)
