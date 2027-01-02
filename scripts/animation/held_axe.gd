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
## Of the left arm's length: how far steadying the axe may stretch it, and where the
## fist begins to slide along the haft instead.
const EASY_REACH := 0.94
const FAR_REACH := 0.95
const REACH_SOFT := 0.02
const SHARE_SOFT := 0.08
## Radians a second the left elbow opens or closes at most.
const ELBOW_SPEED := 10.5
## Lean of the chest, in radians, at which the arm starts to give it back, and from which
## it gives back all of it.
const STANDING_LEAN := Vector2(0.25, 0.4)
## Metres the butt of the haft stays above the ground, and how softly, in radians.
const CLEAR := 0.05
const SOFT := 0.05
## Metres from the haft to the middle of a knee behind it, and how softly.
const KNEE := 0.10
const KNEE_SOFT := 0.012
## Metres from the right shoulder to the fist in the hold, about.
const ARM := 0.45

## The axe, its butt at the origin, haft along +Y and edge along +Z.
var axe: Node3D
## Metres from the butt to the right fist, as shown.
var grip := 0.0

var _animator: HeroAnimator
var _chest := -1
var _chest_rest := Quaternion.IDENTITY
var _hips := -1
var _hips_rest := Quaternion.IDENTITY
var _knees := PackedInt32Array()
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
## Bend of the left elbow in radians as last shown, -1 for none.
var _bend := -1.0
var _halflife := 0.05
var _changed := false
var _fresh := true
## How much of the carry shows: 1, but 0 in a swing, which moves the axe by itself.
var _carries := 1.0
## Radians a dodge has the axe swung down (or up, below 0) about the right shoulder.
var _heave := 0.0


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
	_chest = skeleton.find_bone("UpperChest")
	_chest_rest = skeleton.get_bone_global_rest(_chest).basis.get_rotation_quaternion()
	_hips = skeleton.find_bone("Hips")
	_hips_rest = skeleton.get_bone_global_rest(_hips).basis.get_rotation_quaternion()
	for side in 2:
		_knees.append(skeleton.find_bone(SIDES[side] + "LowerLeg"))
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
		_bend = -1.0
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

	_carries = LocomotionMath.damp(_carries, 1.0 if swing == null else 0.0, _halflife, delta)
	_steady(skeleton)
	_swing_through(skeleton, delta)
	var right := skeleton.get_bone_global_pose(_bones[1][3]).orthonormalized()
	axe.transform = right * _in_hand(grip)
	_over_the_knees(skeleton)
	right = skeleton.get_bone_global_pose(_bones[1][3]).orthonormalized()
	axe.transform = right * _in_hand(grip)
	_off_the_ground(skeleton)
	right = skeleton.get_bone_global_pose(_bones[1][3]).orthonormalized()
	axe.transform = right * _in_hand(grip)
	_reach(skeleton, _within_reach(skeleton, axe.transform * _fist, delta))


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


## He carries the axe upright as he leans into a run or a dodge: the right arm gives back
## what the chest leans, or the haft would swing down between his legs.
func _steady(skeleton: Skeleton3D) -> void:
	var chest := skeleton.get_bone_global_pose(_chest).basis.get_rotation_quaternion()
	var up := chest * _chest_rest.inverse() * Vector3.UP
	var lean := up.angle_to(Vector3.UP)
	# Standing he leans too, and the hold M approved has that in it.
	var back := lean * smoothstep(STANDING_LEAN.x, STANDING_LEAN.y, lean) * _carries
	if back < 0.001:
		return
	var about := up.cross(Vector3.UP).normalized()
	back *= _share_in_reach(skeleton, about, back)
	_turn_bone(skeleton, _bones[1][1], Quaternion(about, back))


## In a Leap he heaves the axe up and brings it down with his weight as he lands. Seen
## from above that is the one part of him that sticks out.
func _swing_through(skeleton: Skeleton3D, delta: float) -> void:
	var dodge := _animator.dodge
	if dodge != null:
		_heave = DodgeAccent.heave(dodge)
	else:
		_heave = LocomotionMath.damp(_heave, 0.0, _halflife, delta)
	if absf(_heave) < 0.001:
		return
	var hips := skeleton.get_bone_global_pose(_hips).basis.get_rotation_quaternion()
	var aside := (hips * _hips_rest.inverse() * Vector3.RIGHT).normalized()
	_turn_bone(skeleton, _bones[1][1], Quaternion(aside, _heave * _carries))


## How much of that turn of the right arm leaves the left elbow bent (0 to 1).
func _share_in_reach(skeleton: Skeleton3D, about: Vector3, back: float) -> float:
	var pivot := skeleton.get_bone_global_pose(_bones[1][1]).origin
	var right := skeleton.get_bone_global_pose(_bones[1][3]).orthonormalized()
	var fist := (right * _in_hand(grip) * _fist).origin - pivot
	var to := skeleton.get_bone_global_pose(_bones[0][1]).origin - pivot
	var most := _arm_length(skeleton) * EASY_REACH
	var low := 0.0
	var high := 2.0
	for i in 12:
		var middle := (low + high) * 0.5
		if (Quaternion(about, back * middle) * fist).distance_to(to) <= most:
			low = middle
		else:
			high = middle
	return low - SHARE_SOFT * _soft((low - 1.0) / SHARE_SOFT)


func _arm_length(skeleton: Skeleton3D) -> float:
	var upper := skeleton.get_bone_rest(_bones[0][2]).origin.length()
	return upper + skeleton.get_bone_rest(_bones[0][3]).origin.length()


## A knee that comes up high pushes the axe ahead of it, instead of going through.
func _over_the_knees(skeleton: Skeleton3D) -> void:
	var haft := axe.transform.basis.y.normalized()
	var hips := skeleton.get_bone_global_pose(_hips).basis.get_rotation_quaternion()
	var ahead := LocomotionMath.flat(hips * _hips_rest.inverse() * Vector3.BACK).normalized()
	var out := (ahead - haft * ahead.dot(haft)).normalized()
	var near := INF
	for knee in _knees:
		var to := axe.transform.origin - skeleton.get_bone_global_pose(knee).origin
		near = minf(near, to.dot(out))
	var push := _soft((KNEE - near) / KNEE_SOFT) * KNEE_SOFT * _carries
	var aside := Vector3.UP.cross(ahead)
	_turn_bone(skeleton, _bones[1][1], Quaternion(aside, -minf(push / ARM, 0.6)))


## Zero well below 0, the number itself well above it, and a smooth bend between.
static func _soft(x: float) -> float:
	return x if x > 20.0 else log(1.0 + exp(x))


## Low in a crouch he lays the axe flatter, so its butt stays out of the ground.
func _off_the_ground(skeleton: Skeleton3D) -> void:
	var haft := axe.transform.basis.y.normalized()
	var fist := axe.transform.origin.y + haft.y * grip
	var steep := asin(clampf(haft.y, -1.0, 1.0))
	var most := asin(clampf((fist - CLEAR) / grip, -1.0, 1.0))
	# A soft limit: it starts to give a little before the butt is down.
	var over := (steep - most) / SOFT
	var less := SOFT * _soft(over) * _carries
	var aside := haft.cross(Vector3.UP)
	if less < 0.001 or aside.length() < 0.05:
		return
	_turn_bone(skeleton, _bones[1][3], Quaternion(aside.normalized(), -less))


func _turn_bone(skeleton: Skeleton3D, bone: int, turn: Quaternion) -> void:
	var above := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone))
	var now := skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion()
	var local := above.basis.get_rotation_quaternion().inverse() * turn * now
	skeleton.set_bone_pose_rotation(bone, local.normalized())


## Between two clips the haft may pass out of the left hand's reach. The fist then
## slides along it to the nearest spot he can hold, instead of letting go.
func _within_reach(skeleton: Skeleton3D, goal: Transform3D, delta: float) -> Transform3D:
	var shoulder := skeleton.get_bone_global_pose(_bones[0][1]).origin
	var arm := _arm_length(skeleton)
	var haft := axe.transform.basis.y.normalized()
	var to := goal.origin - shoulder
	var far := to.length() / arm
	# A soft limit: the elbow never locks, and never snaps open again.
	far -= _soft((far - FAR_REACH) / REACH_SOFT) * REACH_SOFT
	# When clip and body part too fast for the elbow, the fist slides instead.
	var bend := 2.0 * acos(clampf(far, 0.0, 1.0))
	if _bend >= 0.0:
		bend = clampf(bend, _bend - ELBOW_SPEED * delta, _bend + ELBOW_SPEED * delta)
	var most := cos(bend * 0.5) * arm
	var along := to.dot(haft)
	var room := most * most - (to - haft * along).length_squared()
	# Of the stretch of haft within reach, its nearer end.
	var spot := signf(along) * sqrt(maxf(room, 0.0))
	goal.origin += haft * (spot - along)
	_bend = 2.0 * acos(clampf(goal.origin.distance_to(shoulder) / arm, 0.0, 1.0))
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
