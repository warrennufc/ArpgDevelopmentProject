extends "res://tests/test_case.gd"
## The hero's chest rises and falls with the breath the player sees and hears.

const CLIPS := "res://assets/animation/hero_locomotion.glb"
const DT := 1.0 / 60.0

static var _library: ClipLibrary

var _scenes: Array[Node] = []
var _animator: HeroAnimator
## The same hero without a clock, who does not breathe.
var _still: HeroAnimator


func test_shoulders_rise_on_the_in_breath_and_sink_on_the_out_breath() -> void:
	for exertion: float in [0.0, 0.5, 1.0]:
		_stand(exertion)
		var clock := _animator.breath
		var highest := -INF
		var full_at := 0.0
		var lowest := INF
		var empty_at := 0.0
		for tick in int(clock.period() / DT):
			var lift := _breathing(exertion)
			if lift > highest:
				highest = lift
				full_at = clock.phase
			if lift < lowest:
				lowest = lift
				empty_at = clock.phase
		_free()
		var name := "at exertion %.1f" % exertion
		assert_true(absf(wrapf(full_at - clock.exhale_start(), -0.5, 0.5)) < 0.12, name + " full")
		assert_true(absf(wrapf(empty_at, -0.5, 0.5)) < 0.12, name + " empty")
		assert_true(highest - lowest > 0.008, name + " it shows")


func test_a_spent_hero_heaves_and_a_rested_one_does_not() -> void:
	var rested := _travel_of_shoulders(0.0)
	var spent := _travel_of_shoulders(1.0)
	assert_true(rested > 0.01 and rested < 0.035, "rested %.1f cm" % (rested * 100.0))
	assert_true(spent > rested * 2.5, "spent %.1f cm" % (spent * 100.0))
	assert_true(spent < 0.14, "spent %.1f cm" % (spent * 100.0))


## 48 breaths a minute were baked into it, whatever the clock said.
func test_the_standing_clip_has_no_breath_of_its_own() -> void:
	_stand(0.0)
	var clip := _clips().clip(HeroAnimator.IDLE)
	var track: int = clip.tracks["UpperChest"]
	var first := clip.animation.rotation_track_interpolate(track, 0.0)
	for tick in int(clip.length / DT):
		var now := clip.animation.rotation_track_interpolate(track, tick * DT)
		assert_true(first.angle_to(now) < deg_to_rad(0.2), "still at %.2f s" % (tick * DT))
	_free()


## A cry starts an out-breath at once, wherever he was in the breath: the chest
## goes along with it but never jumps. From empty lungs he takes a short gasp first,
## never a whole breath.
func test_a_clock_that_is_set_does_not_jolt_the_chest() -> void:
	for phase: float in [0.0, 0.1, 0.25, 0.4, 0.7, 0.9]:
		_stand(1.0)
		var clock := _animator.breath
		while absf(clock.phase - phase) > 0.02:
			_run(1)
		var bone := _animator.rig.skeleton.find_bone("UpperChest")
		var before := _animator.rig.skeleton.get_bone_pose_rotation(bone)
		clock.phase = clock.exhale_start()
		var worst := 0.0
		var start := before.get_euler().x
		var heave := 0.0
		for tick in 60:
			_run(1)
			var now := _animator.rig.skeleton.get_bone_pose_rotation(bone)
			worst = maxf(worst, before.angle_to(now) / DT)
			before = now
			heave = maxf(heave, start - now.get_euler().x)
		assert_true(worst < 0.8, "set from %.2f: %.2f rad/s" % [phase, worst])
		# A whole breath tips it back by 9.
		assert_true(heave < deg_to_rad(6.0), "%.2f: %.1f degrees" % [phase, rad_to_deg(heave)])
		_free()


## The feet stay where he stands, however hard he breathes.
func test_standing_feet_do_not_move() -> void:
	_stand(1.0)
	var toes := _animator.rig.skeleton.find_bone("LeftToes")
	var start := _place(_animator.rig.skeleton, toes)
	for tick in 180:
		_run(1)
		var moved := _place(_animator.rig.skeleton, toes).distance_to(start)
		assert_true(moved < 0.004, "%.1f mm" % (moved * 1000.0))
	_free()


## Moves on by one tick and says how much higher the shoulders are, in metres, than
## those of the same hero without a breath.
func _breathing(exertion: float) -> float:
	_animator.breath.exertion = exertion
	_run(1)
	return _shoulders(_animator.rig.skeleton) - _shoulders(_still.rig.skeleton)


func _travel_of_shoulders(exertion: float) -> float:
	_stand(exertion)
	var low := INF
	var high := -INF
	for tick in int(_animator.breath.period() / DT) + 1:
		var lift := _breathing(exertion)
		low = minf(low, lift)
		high = maxf(high, lift)
	_free()
	return high - low


static func _shoulders(skeleton: Skeleton3D) -> float:
	var height := 0.0
	for side: String in HeroRig.SIDES:
		var joint := skeleton.find_bone(side + "UpperArm")
		height += _place(skeleton, joint).y * 0.5
	return height


## Out of the tree a skeleton does not work out global poses by itself.
static func _place(skeleton: Skeleton3D, bone: int) -> Vector3:
	var at := Transform3D.IDENTITY
	while bone >= 0:
		at = skeleton.get_bone_pose(bone) * at
		bone = skeleton.get_bone_parent(bone)
	return at.origin


func _stand(exertion: float) -> void:
	var clock := BreathCycle.new()
	clock.exertion = exertion
	_animator = _hero(clock)
	_still = _hero(null)
	_run(30)


func _hero(clock: BreathCycle) -> HeroAnimator:
	var scene := ClipLibrary.load_scene(CLIPS)
	_scenes.append(scene)
	var hero := HeroAnimator.new()
	hero.settings = load("res://data/animation/hero_locomotion.tres")
	hero.breath = clock
	hero.setup(scene.find_children("*", "Skeleton3D", true, false)[0], _clips())
	return hero


func _run(count: int) -> void:
	for tick in count:
		_animator.breath.step(DT, _animator.breath.exertion)
		for hero: HeroAnimator in [_animator, _still]:
			hero.advance(DT, Vector3.ZERO, 0.0, Vector3.ZERO, Vector3.ZERO)


func _free() -> void:
	_animator.free()
	_still.free()
	for scene in _scenes:
		scene.free()
	_scenes.clear()


static func _clips() -> ClipLibrary:
	if _library == null:
		_library = ClipLibrary.open(CLIPS)
	return _library
