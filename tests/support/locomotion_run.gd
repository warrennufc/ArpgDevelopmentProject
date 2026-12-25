extends RefCounted
## Runs one lab scenario on the committed clips with no window and measures what
## the body did: planted feet, floor, knees and how fast the bones turned.

## Furthest a planted foot moved over the ground in one stance, metres.
var worst_slide := 0.0
## Lowest point of heel, ball or toes, metres (negative is below the floor).
var lowest := 1.0
## Least knee bend, radians (negative would be past straight).
var least_knee := PI
## Fastest any bone turned about its parent, radians per second.
var fastest_bone := 0.0
var fastest_name := ""
var fastest_time := 0.0
## How many times a foot planted.
var stances := 0
## Pose of a few bones at every whole 1/60 s, to compare tick rates.
var track: Array[Quaternion] = []
var hips_track := PackedVector3Array()
## Turn of the most changed bone over the first tick after the first input.
var first_reply := 0.0
var microseconds := 0
var ticks := 0

var animator: HeroAnimator
var capsule := LocomotionScenarios.Capsule.new()
var trace: Callable

var _scene: Node
var _skeleton: Skeleton3D
var _planted_at := [Vector3.ZERO, Vector3.ZERO]
var _was_planted := [false, false]


func _init(library: ClipLibrary, body: String, settings: LocomotionSettings) -> void:
	_scene = ClipLibrary.load_scene(body)
	_skeleton = _scene.find_children("*", "Skeleton3D", true, false)[0]
	animator = HeroAnimator.new()
	animator.settings = settings
	animator.setup(_skeleton, library)


func free_scene() -> void:
	animator.free()
	_scene.free()


func run(scenario: StringName, rate: int) -> void:
	var length: float = LocomotionScenarios.LENGTHS[scenario]
	var delta := 1.0 / rate
	var before: HeroRig.Pose = animator.rig.new_pose()
	before.copy_from(animator.final_pose())
	var replied := false
	var was_hidden := false
	for tick in int(length * rate):
		var t := tick * delta
		var inputs := LocomotionScenarios.inputs_for(scenario, t + 0.0001, delta)
		var start := Time.get_ticks_usec()
		capsule.drive(animator, inputs, delta)
		microseconds += Time.get_ticks_usec() - start
		ticks += 1
		var pose := animator.final_pose()
		if tick > 0 and not animator.is_hidden() and not was_hidden:
			var turned := _measure_bones(before, pose, delta, t)
			if (inputs.move != Vector3.ZERO or inputs.dodge != &"") and not replied:
				replied = true
				first_reply = turned
		was_hidden = animator.is_hidden()
		before.copy_from(pose)
		_measure_feet()
		if tick % (rate / 60) == rate / 60 - 1:
			track.append(pose.rotations[animator.rig.legs[0].thigh])
			hips_track.append(pose.hips)
		if trace.is_valid():
			trace.call(t, self)


func _measure_bones(before: HeroRig.Pose, now: HeroRig.Pose, delta: float, t: float) -> float:
	var most := 0.0
	for i in now.rotations.size():
		if i == animator.rig.hips:
			continue
		var turned := before.rotations[i].angle_to(now.rotations[i])
		most = maxf(most, turned)
		if turned / delta > fastest_bone:
			fastest_bone = turned / delta
			fastest_name = animator.rig.names[i]
			fastest_time = t
	return most


func _measure_feet() -> void:
	var pose := animator.final_pose()
	var rig := animator.rig
	var body := Quaternion(Vector3.UP, capsule.facing + PI)
	for side in 2:
		var leg := rig.legs[side]
		var at := rig.foot_pose(pose, side)
		var ankle := at.ball - at.foot * leg.ball
		lowest = minf(lowest, (ankle + at.foot * leg.heel).y)
		lowest = minf(lowest, (at.ball + at.toes * leg.tip).y)
		lowest = minf(lowest, at.ball.y - leg.ball_height)
		least_knee = minf(least_knee, rig.knee_bend(pose, side))
		var planted := animator.feet[side].mode == HeroFoot.Mode.PLANTED
		var world := capsule.position + body * at.ball
		if planted and _was_planted[side]:
			var moved := LocomotionMath.flat(world - _planted_at[side]).length()
			worst_slide = maxf(worst_slide, moved)
		elif planted:
			stances += 1
			_planted_at[side] = world
		_was_planted[side] = planted and not animator.is_hidden()
