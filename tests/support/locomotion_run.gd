extends RefCounted
## Runs one lab scenario on the committed clips with no window and measures what
## the body did. Everything is read back from the bones of the skeleton, not from
## what the animator says about itself: whether a foot is on the ground is judged
## by where its sole is.

## A sole point lower than this that hardly rises or falls is on the floor.
const CONTACT_HEIGHT := 0.012
const CONTACT_RISE := 0.25
## The start and the end of a contact, where a little skimming is natural.
const EDGE_SECONDS := 0.05
## A landing may shake the hips this long, in seconds.
const LANDING_SECONDS := 0.12


## One stretch of time a foot was on the floor.
class Contact:
	var side := 0
	var start := 0.0
	## Metres the stillest point of the sole moved over the ground, every tick.
	var moves := PackedFloat32Array()


var contacts: Array[Contact] = []
## Longest skim as a foot came down or left, and longest slide in between, metres.
var worst_skim := 0.0
var worst_slide := 0.0
var worst_skim_at := ""
var worst_slide_at := ""
## Lowest point of heel, ball or toes, metres (negative is below the floor).
var lowest := 1.0
## Least knee bend and most ankle bend, radians.
var least_knee := PI
var most_ankle := 0.0
## Most yaw between shoulders and pelvis, radians.
var most_twist := 0.0
## Fastest any bone turned about its parent, radians per second, and the most
## that speed changed from one tick to the next.
var fastest_bone := 0.0
var fastest_name := ""
var fastest_time := 0.0
var worst_jerk := 0.0
var worst_jerk_at := ""
## Most the hips rose or fell in one tick with a foot on the floor, in metres,
## landings aside.
var worst_hips_step := 0.0
var worst_hips_step_at := ""
## Furthest both feet at once were behind or ahead of the hero, metres.
var worst_trail := 0.0
## Heights of the hips at every whole 1/60 s, to compare tick rates.
var hips_track := PackedVector3Array()
## Turn of the most changed bone over the first tick after the first input.
var first_reply := 0.0
var microseconds := 0
var ticks := 0

var animator: HeroAnimator
var capsule := LocomotionScenarios.Capsule.new()

var _scene: Node
var _skeleton: Skeleton3D
var _body: HeroBody
var _pose: HeroRig.Pose
var _old_pose: HeroRig.Pose
var _turning := PackedVector3Array()
## Ticks measured in a row; a blink out of sight starts again from 0.
var _seen := 0
var _points: Array[PackedVector3Array] = [[], []]
var _open: Array[Contact] = [null, null]
var _landed := -10.0


func _init(library: ClipLibrary, body: String, settings: LocomotionSettings) -> void:
	_scene = ClipLibrary.load_scene(body)
	_skeleton = _scene.find_children("*", "Skeleton3D", true, false)[0]
	animator = HeroAnimator.new()
	animator.settings = settings
	animator.setup(_skeleton, library)
	_body = HeroBody.new(animator.rig, animator.feet, settings)
	_pose = animator.rig.new_pose()
	_old_pose = animator.rig.new_pose()
	_turning.resize(animator.rig.bones.size())


func free_scene() -> void:
	animator.free()
	_scene.free()


func run(scenario: StringName, rate: int) -> void:
	var length: float = LocomotionScenarios.LENGTHS[scenario]
	var delta := 1.0 / rate
	var replied := false
	_read_pose()
	for tick in int(length * rate):
		var t := tick * delta
		var inputs := LocomotionScenarios.inputs_for(scenario, t + 0.0001, delta)
		var start := Time.get_ticks_usec()
		capsule.drive(animator, inputs, delta)
		microseconds += Time.get_ticks_usec() - start
		ticks += 1
		if tick % (rate / 60) == rate / 60 - 1:
			hips_track.append(animator.final_pose().hips)
		if animator.is_hidden():
			_seen = 0
			_close(0)
			_close(1)
			continue
		_old_pose.copy_from(_pose)
		_read_pose()
		_measure_feet(delta, t)
		if _seen > 0:
			var turned := _measure_bones(delta, t)
			_measure_hips(t)
			if (inputs.move != Vector3.ZERO or inputs.dodge != &"") and not replied:
				replied = true
				first_reply = turned
		_seen += 1
	_close(0)
	_close(1)


func _read_pose() -> void:
	var rig := animator.rig
	for i in rig.bones.size():
		_pose.rotations[i] = _skeleton.get_bone_pose_rotation(rig.bones[i])
	_pose.hips = _skeleton.get_bone_pose_position(rig.bones[rig.hips])


func _measure_bones(delta: float, t: float) -> float:
	var most := 0.0
	for i in _pose.rotations.size():
		if i == animator.rig.hips:
			continue
		var change := _pose.rotations[i] * _old_pose.rotations[i].inverse()
		var turned := LocomotionMath.rotation_vector(change)
		most = maxf(most, turned.length())
		var speed := turned / delta
		if speed.length() > fastest_bone:
			fastest_bone = speed.length()
			fastest_name = animator.rig.names[i]
			fastest_time = t
		var jerk := speed.distance_to(_turning[i])
		if _seen > 1 and jerk > worst_jerk:
			worst_jerk = jerk
			worst_jerk_at = "%s at %.2f s" % [animator.rig.names[i], t]
		_turning[i] = speed
	most_twist = maxf(most_twist, absf(_body.chest_yaw(_pose)))
	return most


func _measure_hips(t: float) -> void:
	var step := absf(_pose.hips.y - _old_pose.hips.y)
	var stands := _open[0] != null or _open[1] != null
	if stands and step > worst_hips_step and t - _landed > LANDING_SECONDS:
		worst_hips_step = step
		worst_hips_step_at = "%.2f s" % t


func _measure_feet(delta: float, t: float) -> void:
	var rig := animator.rig
	var body := Transform3D(Basis(Vector3.UP, capsule.facing + PI), capsule.position)
	var ahead := capsule.velocity.normalized()
	var trail: Array[float] = [0.0, 0.0]
	for side in 2:
		var leg := rig.legs[side]
		var at := rig.foot_pose(_pose, side)
		var heel := at.ball + at.foot * (leg.heel - leg.ball)
		var sole := at.ball - Vector3.UP * leg.ball_height
		var points: PackedVector3Array = [
			body * heel, body * sole, body * (at.ball + at.toes * leg.tip)
		]
		var slowest := INF
		for i in points.size():
			lowest = minf(lowest, points[i].y)
			if _seen == 0:
				continue
			var move := points[i] - _points[side][i]
			if points[i].y < CONTACT_HEIGHT and absf(move.y) < CONTACT_RISE * delta:
				slowest = minf(slowest, LocomotionMath.flat(move).length())
		if slowest < INF:
			if _open[side] == null:
				_open[side] = Contact.new()
				_open[side].side = side
				_open[side].start = t
				_landed = t
			_open[side].moves.append(slowest)
		else:
			_close(side, delta)
		_points[side] = points
		trail[side] = LocomotionMath.flat(points[1] - capsule.position).dot(ahead)
		least_knee = minf(least_knee, rig.knee_bend(_pose, side))
		most_ankle = maxf(most_ankle, rig.ankle_bend(_pose, side))
	if trail[0] * trail[1] > 0.0:
		worst_trail = maxf(worst_trail, minf(absf(trail[0]), absf(trail[1])))


func _close(side: int, delta := 1.0 / 60.0) -> void:
	var contact := _open[side]
	if contact == null:
		return
	_open[side] = null
	contacts.append(contact)
	var edge := ceili(EDGE_SECONDS / delta)
	var count := contact.moves.size()
	var skims: Array[float] = [0.0, 0.0]
	var slide := 0.0
	for i in count:
		if i < edge:
			skims[0] += contact.moves[i]
		elif i >= count - edge:
			skims[1] += contact.moves[i]
		else:
			slide += contact.moves[i]
	var where := "%s foot from %.2f s" % ["left" if side == 0 else "right", contact.start]
	if maxf(skims[0], skims[1]) > worst_skim:
		worst_skim = maxf(skims[0], skims[1])
		worst_skim_at = where
	if slide > worst_slide:
		worst_slide = slide
		worst_slide_at = where
