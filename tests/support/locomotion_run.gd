extends RefCounted
## Runs one lab scenario on the committed clips with no window and measures what
## the body did. Everything is read back from the bones of the skeleton, not from
## what the animator says about itself: whether a foot is on the ground is judged
## by where its sole is.

## A sole point lower than this that hardly rises or falls is on the floor.
const CONTACT_HEIGHT := 0.012
const CONTACT_RISE := 0.25
## A sole this low that goes this fast (metres a second) skims, contact or not.
const SKIM_HEIGHT := 0.025
const SKIM_SPEED := 0.5
const SIDE_NAMES: Array[String] = ["left", "right"]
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
	## How far the foot turned over the ground since it landed, in radians.
	var spin := 0.0
	var heading := NAN


var contacts: Array[Contact] = []
## Longest skim as a foot came down or left, and longest slide in between, metres.
var worst_skim := 0.0
var worst_slide := 0.0
var worst_skim_at := ""
var worst_slide_at := ""
## Metres the soles skimmed low and fast in one go at most, and all told per foot.
var longest_low_skim := 0.0
var longest_low_skim_at := ""
var low_skims: Array[float] = [0.0, 0.0]
## Furthest a foot on the floor was turned from where the clip points it under the
## hips, in radians. (A resting foot points outward by itself.)
var most_foot_twist := 0.0
var most_foot_twist_at := ""
## Furthest a foot turned over the ground while it stood there, in radians.
var most_spin := 0.0
var most_spin_at := ""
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
## How long the scenario ran.
var seconds := 0.0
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
var _low_skim: Array[float] = [0.0, 0.0]


func _init(library: ClipLibrary, body: String, settings: LocomotionSettings) -> void:
	_scene = ClipLibrary.load_scene(body)
	_skeleton = _scene.find_children("*", "Skeleton3D", true, false)[0]
	animator = HeroAnimator.new()
	animator.settings = settings
	animator.breath = BreathCycle.new()
	animator.setup(_skeleton, library)
	_body = HeroBody.new(animator.rig, animator.feet, settings)
	_pose = animator.rig.new_pose()
	_old_pose = animator.rig.new_pose()
	_turning.resize(animator.rig.bones.size())


func free_scene() -> void:
	animator.free()
	_scene.free()


func run(scenario: StringName, rate: int) -> void:
	drive(
		LocomotionScenarios.LENGTHS[scenario],
		rate,
		func(t: float, delta: float) -> LocomotionScenarios.Inputs:
			return LocomotionScenarios.inputs_for(scenario, t + 0.0001, delta)
	)


## Runs any script of inputs: ask(t, delta) gives the Inputs of the tick at t.
func drive(length: float, rate: int, ask: Callable) -> void:
	var delta := 1.0 / rate
	seconds = length
	var replied := false
	_read_pose()
	for tick in int(length * rate):
		var t := tick * delta
		var inputs: LocomotionScenarios.Inputs = ask.call(t, delta)
		# Out of breath all the way: the deepest and fastest his chest ever moves.
		animator.breath.exertion = 1.0
		animator.breath.step(delta, 1.0)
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
		var touches := false
		var height := INF
		var pace := INF
		for i in points.size():
			lowest = minf(lowest, points[i].y)
			if _seen == 0:
				continue
			var move := points[i] - _points[side][i]
			height = minf(height, points[i].y)
			pace = minf(pace, LocomotionMath.flat(move).length() / delta)
			if points[i].y < CONTACT_HEIGHT:
				# A foot may turn on a point that still settles while another rests.
				touches = touches or absf(move.y) < CONTACT_RISE * delta
				slowest = minf(slowest, LocomotionMath.flat(move).length())
		_measure_low_skim(side, height, pace, delta, t)
		if touches:
			_measure_foot_twist(side, t)
			if _open[side] == null:
				_open[side] = Contact.new()
				_open[side].side = side
				_open[side].start = t
				_landed = t
			_open[side].moves.append(slowest)
			_measure_spin(_open[side], points[1] - points[0], t)
		else:
			_close(side, delta)
		_points[side] = points
		trail[side] = LocomotionMath.flat(points[1] - capsule.position).dot(ahead)
		least_knee = minf(least_knee, rig.knee_bend(_pose, side))
		most_ankle = maxf(most_ankle, rig.ankle_bend(_pose, side))
	if trail[0] * trail[1] > 0.0:
		worst_trail = maxf(worst_trail, minf(absf(trail[0]), absf(trail[1])))


func _measure_low_skim(side: int, height: float, pace: float, delta: float, t: float) -> void:
	if height >= SKIM_HEIGHT or pace < SKIM_SPEED:
		_low_skim[side] = 0.0
		return
	_low_skim[side] += pace * delta
	low_skims[side] += pace * delta
	if _low_skim[side] > longest_low_skim:
		longest_low_skim = _low_skim[side]
		longest_low_skim_at = "%s foot at %.2f s" % [SIDE_NAMES[side], t]


func _measure_foot_twist(side: int, t: float) -> void:
	var foot := animator.feet[side]
	var twist := foot.turned_from(animator.hips_yaw)
	if foot.mode == HeroFoot.Mode.PLANTED and twist > most_foot_twist:
		most_foot_twist = twist
		most_foot_twist_at = "%s foot at %.2f s" % [SIDE_NAMES[side], t]


## along is from the heel to the ball. A foot up on its toes has no clear heading.
func _measure_spin(contact: Contact, along: Vector3, t: float) -> void:
	if LocomotionMath.flat(along).length() < along.length() * 0.7:
		return
	var heading := LocomotionMath.yaw_of(along)
	if not is_nan(contact.heading):
		contact.spin += absf(wrapf(heading - contact.heading, -PI, PI))
	contact.heading = heading
	if contact.spin > most_spin:
		most_spin = contact.spin
		most_spin_at = "%s foot at %.2f s" % [SIDE_NAMES[contact.side], t]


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
	var where := "%s foot from %.2f s" % [SIDE_NAMES[side], contact.start]
	if maxf(skims[0], skims[1]) > worst_skim:
		worst_skim = maxf(skims[0], skims[1])
		worst_skim_at = where
	if slide > worst_slide:
		worst_slide = slide
		worst_slide_at = where
