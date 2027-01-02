class_name StaggerFeet
extends RefCounted
## Keeps the hero's boots on top of the floor while one full-body pose melts into another.
##
## Halfway between a stride and a stance each joint is halfway, and that puts a foot up to 11 cm
## under the ground (#449). This bends the leg of such a foot until its sole lies on the floor; the
## hips, the trunk and the way the foot points stay as they are. A foot the melt carries a long way
## over the ground is lifted on the way, as in a step, instead of being dragged along it.
##
## The floor is flat, at the height of the hero: the skeleton's own 0 is where the bare foot of
## every clip stands, and whoever shows the body lifts it by the boot's sole (boot_sole).

## Half the width of the sole at the heel, the ball and the toes, in metres.
const HALF_WIDTHS := Vector3(0.025, 0.045, 0.025)
## Metres of sole under the bare foot, a little less than either hero's boot has. It matters only
## for a foot that is tilted: a flat one stands right whatever the thickness.
const SOLE := 0.02
## Metres the boot reaches ahead of the bare toes.
const TOE_CAP := 0.01
## A leg is never pulled straighter than this share of its length.
const MAX_REACH := 0.995

var _skeleton: Skeleton3D
var _rig: HeroRig
var _pose: HeroRig.Pose
var _foot := HeroRig.FootPose.new()
## Per side: points under the heel and the ball from the ball of the foot, in the foot's frame,
## and under the tip, in the toes' frame.
var _sole_points: Array[PackedVector3Array] = []
var _tip_points: Array[PackedVector3Array] = []
## Metres each foot is lifted at the top of its way.
var _lifts: Array[float] = [0.0, 0.0]


func _init(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton
	_rig = HeroRig.new(skeleton)
	_pose = _rig.new_pose()
	for leg in _rig.legs:
		var ankle := skeleton.get_bone_global_rest(_rig.bones[leg.foot])
		var ball := skeleton.get_bone_global_rest(_rig.bones[leg.toes])
		var sole := PackedVector3Array()
		var tip := PackedVector3Array()
		for edge: float in [-1.0, 1.0]:
			var heel_edge := ankle.basis.inverse() * Vector3(edge * HALF_WIDTHS.x, -SOLE, 0.0)
			sole.append(leg.heel - leg.ball + heel_edge)
			var under_ball := Vector3(edge * HALF_WIDTHS.y, -ball.origin.y - SOLE, 0.0)
			sole.append(ankle.basis.inverse() * under_ball)
			tip.append(
				leg.tip + ball.basis.inverse() * Vector3(edge * HALF_WIDTHS.z, -SOLE, TOE_CAP)
			)
		_sole_points.append(sole)
		_tip_points.append(tip)


## Where the pose now on the skeleton has the two feet, as input for [method plan].
func places() -> PackedVector3Array:
	_read()
	var out := PackedVector3Array()
	for side in _rig.legs.size():
		out.append(_rig.foot_pose(_pose, side, _foot).ball)
	return out


## Call as a melt begins: a foot that has further to go over the ground than free metres will be
## lifted by a share of the rest, and by no more than most metres.
func plan(
	from: PackedVector3Array, to: PackedVector3Array, free: float, share: float, most: float
) -> void:
	for side in _lifts.size():
		var way := LocomotionMath.flat(to[side] - from[side]).length()
		_lifts[side] = clampf((way - free) * share, 0.0, most)


func forget() -> void:
	_lifts.fill(0.0)


## Raises any foot of the pose now on the skeleton that is too low. [param melted] is how far the
## melt is, 0 to 1. Returns the turns it changed, by bone index.
func keep_up(melted: float) -> Dictionary:
	_read()
	var changed := {}
	for side in _rig.legs.size():
		var leg := _rig.legs[side]
		_rig.foot_pose(_pose, side, _foot)
		var missing := _lifts[side] * pow(sin(PI * clampf(melted, 0.0, 1.0)), 2.0) - _height(side)
		if missing <= 0.0:
			continue
		var ankle := _foot.ball - _foot.foot * leg.ball + Vector3.UP * missing
		_rig.solve_leg(_pose, side, ankle, _foot.foot, _foot.toes, MAX_REACH, 0.0)
		for i: int in [leg.thigh, leg.shin, leg.foot, leg.toes]:
			_skeleton.set_bone_pose_rotation(_rig.bones[i], _pose.rotations[i])
			changed[_rig.bones[i]] = _pose.rotations[i]
	return changed


## Height of the lowest point of one sole.
func _height(side: int) -> float:
	var low := INF
	for point in _sole_points[side]:
		low = minf(low, (_foot.foot * point).y)
	for point in _tip_points[side]:
		low = minf(low, (_foot.toes * point).y)
	return _foot.ball.y + low + SOLE


func _read() -> void:
	_pose.hips = _skeleton.get_bone_pose_position(_rig.bones[_rig.hips])
	_read_turn(_rig.hips)
	for leg in _rig.legs:
		for i: int in [leg.thigh, leg.shin, leg.foot, leg.toes]:
			_read_turn(i)


func _read_turn(i: int) -> void:
	_pose.rotations[i] = _skeleton.get_bone_pose_rotation(_rig.bones[i])
