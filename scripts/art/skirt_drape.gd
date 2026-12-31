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

var _thighs := PackedInt32Array()
var _hips := -1
## The middle in front and the one behind.
var _middles := PackedInt32Array()


func _ready() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		push_error("SkirtDrape must be a child of the character's Skeleton3D")
		return
	_hips = skeleton.find_bone("Hips")
	_thighs = [skeleton.find_bone("LeftUpperLeg"), skeleton.find_bone("RightUpperLeg")]
	_middles = [skeleton.find_bone("SkirtFront1"), skeleton.find_bone("SkirtBack1")]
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
		skeleton.set_bone_global_pose(_middles[i], move * rest)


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
