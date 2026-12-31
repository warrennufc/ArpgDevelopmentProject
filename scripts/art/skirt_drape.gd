class_name SkirtDrape
extends SkeletonModifier3D
## Lays a whole heavy skirt over the leading leg, as cloth lies, and not halfway between both.
##
## Mail and coat follow the thighs. A skirt without a slit has to cross from one leg to the
## other, and what lay between them lagged behind the raised thigh, which came straight through
## it in a long stride. So the middle in front goes with whichever thigh is further forward, and
## the middle behind with the one further back; the skirt crosses over on the other leg's side,
## where nothing is in its way.
##
## A body piece weights those two middles to SkirtFront1 and SkirtBack1 (build_hauberk.py), and
## WornGear runs this while a piece that asks for it is worn. It goes after ClothRig, whose swing it
## replaces there.

## Degrees one thigh has to lead by before the skirt lies on it alone. Less and the cloth snaps
## across as the legs pass; more and the thigh shows before the cloth has come over.
const LEAD := 22.0
## The same behind. The trailing thigh has less room to come through there, and at 22 the back hem
## of heavy mail turned round in a run as sharply as if it weighed nothing.
const LEAD_BEHIND := 35.0
## Metres the cloth in front stands off his lap when both thighs are up, as he lands from a Leap:
## pulled tight from knee to knee, it does not sink in between them.
const LAP := 0.05
## Degrees the lower thigh is raised when that begins and when it is all there.
const LAP_FROM := 25.0
const LAP_FULL := 65.0
## Where a forearm or a fist presses the cloth in front down between the thighs, seen from the
## cloth: metres the arm's middle stays out from the hips' middle, how far aside of the cloth's
## own middle it still counts, and from which height down.
const ARM_OUT := 0.23
const ARM_ASIDE := 0.2
const ARM_TOP := 0.9
## Degrees it gives way at most, or the thighs show.
const GIVES := 25.0
## Metres from the wrist to the end of the fist.
const FIST := 0.09

var _thighs := PackedInt32Array()
var _hips := -1
## The middle in front and the one behind.
var _middles := PackedInt32Array()
## The lower arm and the hand, left and right.
var _arms: Array[Vector2i] = []


func _ready() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		push_error("SkirtDrape must be a child of the character's Skeleton3D")
		return
	_hips = skeleton.find_bone("Hips")
	_thighs = [skeleton.find_bone("LeftUpperLeg"), skeleton.find_bone("RightUpperLeg")]
	_middles = [skeleton.find_bone("SkirtFront1"), skeleton.find_bone("SkirtBack1")]
	for side: String in JointHelpers.SIDES:
		var arm := Vector2i(
			skeleton.find_bone(side + "LowerArm"), skeleton.find_bone(side + "Hand")
		)
		if arm.x >= 0 and arm.y >= 0:
			_arms.append(arm)
	if _hips < 0 or _thighs.has(-1) or _middles.has(-1):
		push_error("SkirtDrape: this skeleton has no thighs or no Skirt bones")
		active = false


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or not active:
		return
	var upright := _moved(skeleton, _hips).basis.inverse()
	var left := _moved(skeleton, _thighs[0])
	var right := _moved(skeleton, _thighs[1])
	var share := left_share(upright * left.basis, upright * right.basis)
	var behind := 1.0 - left_share(upright * left.basis, upright * right.basis, LEAD_BEHIND)
	var lap := lap_share(upright * left.basis, upright * right.basis)
	for i in _middles.size():
		var rest := skeleton.get_bone_global_rest(_middles[i])
		var move := between(right, left, share if i == 0 else behind, rest.origin)
		if i == 0:  # over a lap it spans both knees again, or it folds back with the higher one
			move = between(right, left, lerpf(share, 0.5, lap), rest.origin)
			move.origin += move.basis * Vector3.BACK * LAP * lap
			move = _under_the_arms(skeleton, move, rest.origin)
		skeleton.set_bone_global_pose(_middles[i], move * rest)


## [param move], the cloth's in front, turned down as far as an arm across it needs.
func _under_the_arms(skeleton: Skeleton3D, move: Transform3D, hangs_at: Vector3) -> Transform3D:
	var seen := move.affine_inverse()
	var turn := 0.0
	for arm in _arms:
		var elbow := seen * skeleton.get_bone_global_pose(arm.x).origin
		var wrist := seen * skeleton.get_bone_global_pose(arm.y).origin
		turn = maxf(turn, gives_way(elbow, wrist, hangs_at))
	var down := Transform3D(Basis(Vector3.RIGHT, turn), hangs_at)
	return move * down * Transform3D(Basis.IDENTITY, -hangs_at)


## The angle, in radians, the cloth hanging from [param at] has to turn back to lie under a
## forearm. All three are places on the cloth as it hangs at rest.
static func gives_way(elbow: Vector3, wrist: Vector3, at: Vector3) -> float:
	var most := 0.0
	var fist := wrist + elbow.direction_to(wrist) * FIST
	for i in 6:
		var p := elbow.lerp(fist, i / 5.0)
		var drop := at.y - p.y
		if p.y > ARM_TOP or drop <= 0.0:
			continue
		var need := atan2(ARM_OUT - p.z, drop) * smoothstep(ARM_TOP, ARM_TOP - 0.1, p.y)
		need *= smoothstep(ARM_ASIDE, ARM_ASIDE * 0.5, absf(p.x)) * smoothstep(-0.1, 0.0, p.z)
		most = maxf(most, need)
	return minf(most, deg_to_rad(GIVES))


## How much of the front lies on the left thigh, from how far the two have turned from rest: all of
## it when the left leads by [param lead] degrees, none when the right does.
static func left_share(left: Basis, right: Basis, lead := LEAD) -> float:
	return smoothstep(-lead, lead, rad_to_deg(forward(left) - forward(right)))


## 0 while either thigh hangs down, 1 when both are raised as in a crouch.
static func lap_share(left: Basis, right: Basis) -> float:
	return smoothstep(LAP_FROM, LAP_FULL, rad_to_deg(minf(forward(left), forward(right))))


## The angle, in radians, a thigh that hung straight down is raised forward (+Z) by [param turn].
static func forward(turn: Basis) -> float:
	var down := turn * Vector3.DOWN
	return atan2(down.z, -down.y)


## The movement SHARE of the way from one to the other, as seen at [param at].
static func between(from: Transform3D, to: Transform3D, share: float, at: Vector3) -> Transform3D:
	var a := from.basis.get_rotation_quaternion()
	var turn := Basis(a.slerp(to.basis.get_rotation_quaternion(), share))
	return Transform3D(turn, (from * at).lerp(to * at, share) - turn * at)


static func _moved(skeleton: Skeleton3D, bone: int) -> Transform3D:
	var rest := skeleton.get_bone_global_rest(bone)
	return skeleton.get_bone_global_pose(bone) * rest.affine_inverse()
