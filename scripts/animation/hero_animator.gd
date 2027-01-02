class_name HeroAnimator
extends Node
## Moves the hero's body to match what the capsule does. Gameplay owns the
## capsule; this only watches it, so animation can never delay the controls.
##
## Call setup() once and advance() at the end of every tick, after the capsule
## has moved. Each tick it blends the walking and running loops in step with one
## shared phase, turns the hips toward the travel and the chest toward the aim,
## leans into the real acceleration, and bends the legs so planted feet stay
## where they landed. Changes of state fade out the difference to the new pose
## (inertialisation) instead of cross-fading, so the reply starts at once.
##
## Bones are written straight to the Skeleton3D. An AnimationTree with a bone
## filter can play attacks or grips on top, and ClothRig runs after both.

## A foot came down: side is 0 for left, 1 for right.
signal foot_planted(side: int, at: Vector3)
## A named moment of the dodge clip was reached (takeoff, land, vanish, ...). It
## comes on the tick advance() is called, which may be a drawn frame: use it for
## looks and sound, never for rules (see play_dodge).
signal dodge_event(event: StringName)
## The dodge is over, or it was cancelled.
signal dodge_ended
## Another clip took over on this tick; the old pose fades with this halflife.
signal clip_changed(halflife: float)

enum State { STANDING, MOVING, DODGING, SWINGING }

const IDLE := &"idle_sway"
const SIDES: Array[int] = [HeroRig.LEFT, HeroRig.RIGHT]
const PLANTED := HeroFoot.Mode.PLANTED

@export var settings: LocomotionSettings

var state := State.STANDING
var rig: HeroRig
var feet: Array[HeroFoot] = []
## Shared phase of the loops: 0 is the left foot touching down.
var phase := 0.0
var hips_yaw: float:
	get:
		return _hips.yaw
var backward: bool:
	get:
		return _hips.backward
var dodge: HeroDodge
## The attack being played, while he swings.
var swing: HeroSwing
## The clock his chest breathes by. Whoever owns it runs it; without one the chest
## is still.
var breath: BreathCycle

var _library: ClipLibrary
var _mixer: LoopMixer
var _idle: Array[ClipLibrary.Clip] = []
## The clip of the skill he is in, alone.
var _skill_clip: Array[ClipLibrary.Clip] = [null]
var _alone := PackedFloat32Array([1.0])
var _phase_step := 0.0
## Speed the choice of loops is at; eases after the real one so arms never flick.
var _loop_speed := 0.0

## Place, aim and turn of his body.
var _hips := HeroHips.new()
## How his feet stand, step and run.
var _feet: HeroFeet
## The dodge or the swing he is in, if any.
var _skill: HeroSkill
var _velocity := Vector3.ZERO
## Direction of the last movement, kept through a standstill.
var _heading := Vector3.BACK
var _wish := Vector3.ZERO
## His chest keeps to the aim, whichever way he runs.
var _aims := true
## True while the capsule speeds up the way the player wants. Sliding along a wall
## it does not, however far it falls short.
var _gains := false
## How much he hurries his steps through a corner, 0 to 1.
var _cornering := 0.0
var _still := 0.0
var _lean := HeroLean.new()
## Moved by something other than the player's wish, and for how long.
var _shoved := false
var _shoved_time := 0.0

## How much faster the loops run to get a foot down for a pivot.
var _hurry := 1.0

var _blend: PoseBlend
var _body: HeroBody
var _clip_pose: HeroRig.Pose
var _scratch: HeroRig.Pose
var _switched := false
var _cut := false


## Hands over the skeleton to move and the clips to move it with, and puts the
## hero into the idle at position. facing is the player's rotation.y.
func setup(
	skeleton: Skeleton3D, library: ClipLibrary, position := Vector3.ZERO, facing := 0.0
) -> void:
	if settings == null:
		settings = LocomotionSettings.new()
	if not library.has(IDLE) or library.loops().is_empty():
		push_error("The clip library needs %s and walking or running loops" % IDLE)
		return
	_library = library
	rig = HeroRig.new(skeleton)
	_idle = [library.clip(IDLE)]
	_hips.settings = settings
	_mixer = LoopMixer.new(library, rig)
	_clip_pose = rig.new_pose()
	_scratch = rig.new_pose()
	rig.sample(_scratch, _idle, _alone, 0.0)
	_feet = HeroFeet.new(rig, _hips, _mixer, _scratch)
	_feet.planted.connect(func(side: int, at: Vector3) -> void: foot_planted.emit(side, at))
	feet = _feet.feet
	_hips.feet = feet
	_blend = PoseBlend.new(rig)
	_body = HeroBody.new(rig, feet, settings)
	_body.breathing = BreathLayer.new(rig, library, settings)
	reset(position, facing)


## Puts the hero into the idle at once, with no blending (spawning, teleports).
## Nothing of what went before is left: the next ticks are those of a new hero.
func reset(position: Vector3, facing: float) -> void:
	var was_dodging := state == State.DODGING
	state = State.STANDING
	dodge = null
	swing = null
	_skill = null
	phase = 0.0
	_hips.reset(position, wrapf(facing + PI, -PI, PI))
	_heading = LocomotionMath.direction_of(_hips.look)
	_loop_speed = 0.0
	_still = 0.0
	_velocity = Vector3.ZERO
	_gains = false
	_cornering = 0.0
	_wish = Vector3.ZERO
	_lean.reset()
	_shoved = false
	_shoved_time = 0.0
	_hurry = 1.0
	_switched = false
	_cut = false
	_body.reset()
	_body.breathing.reset(breath)
	rig.sample(_clip_pose, _idle, _alone, 0.0)
	_blend.reset(_clip_pose)
	_feet.reset(_clip_pose)
	_compose(0.0)
	if was_dodging:
		dodge_ended.emit()


## Moves the body on by one tick. position, facing (rotation.y, front along -Z)
## and velocity are the player's after it moved; wish is the velocity the player
## is asking for (direction times wanted speed, zero for none). With aims the
## chest keeps to the facing and only the hips follow the travel; without, as in
## click to move, the whole body follows the travel.
func advance(
	delta: float, position: Vector3, facing: float, velocity: Vector3, wish: Vector3, aims := true
) -> void:
	if delta <= 0.0 or rig == null:
		return
	var planar := LocomotionMath.flat(velocity)
	var accel := (planar - _velocity) / delta
	var last_root := _hips.root
	var last_yaw := _hips.yaw
	_hips.root = position
	_hips.look = wrapf(facing + PI, -PI, PI)
	_wish = wish
	_aims = aims
	_feet.foresee_stop(planar, accel)
	_choose_state(delta, planar, wish)
	_velocity = planar
	_gains = accel.dot(wish) > settings.corner_push * wish.length()
	if planar.length() > 0.001:
		_heading = planar.normalized()
	_advance_dodge(delta)
	_advance_hips(delta)
	_choose_clips(delta)
	_lean.advance(delta, accel if state == State.MOVING else Vector3.ZERO, settings)
	_sample(delta)
	_advance_feet(delta, last_root, last_yaw)
	_compose(delta)
	_switched = false
	_cut = false


## Starts a dodge on this tick: kind is leap, dash or blink. Move the capsule
## yourself by the dodge's travel(); its events() and cancel_from() hold the rest.
## The rules (travel, invulnerable time, the landing hit, when he may move again)
## belong to Gameplay's own count of physics ticks, not to dodge.seconds.
## With no direction it goes where the hero faces. A leap or a dash away from the aim
## goes backward, with his face to it, just as he would run there.
func play_dodge(kind: StringName, direction: Vector3, distance: float) -> HeroDodge:
	var toward := LocomotionMath.flat(direction)
	if toward.length() < 0.001:
		toward = LocomotionMath.direction_of(_hips.look)
	var travel := wrapf(LocomotionMath.yaw_of(toward) - _hips.look, -PI, PI)
	var backs_off := _aims and absf(travel) > settings.backward_enter
	var next := HeroDodge.create(_library, kind, toward, distance, backs_off)
	if next == null:
		push_error("No clips for the dodge %s" % kind)
		return null
	dodge = next
	_skill = dodge
	# He runs on out of it the same way round.
	_hips.backward = _hips.backward or dodge.backward
	dodge.reached.connect(func(event: StringName) -> void: dodge_event.emit(event))
	_feet.drop_brake()
	_shoved = false
	swing = null
	_switch(State.DODGING, settings.dodge_halflife, settings.start_kick)
	_blend.hips_halflife = (
		settings.blink_hips_halflife if dodge.teleports() else settings.dodge_hips_halflife
	)
	_blend.fall_speed = settings.blink_fall_speed if dodge.teleports() else INF
	return dodge


## Tells him before the next tick where the player aims, when the capsule has not been
## turned there yet. The next dodge then goes forward or backward from that aim.
func look_toward(aim: Vector3) -> void:
	_hips.look = wrapf(LocomotionMath.yaw_of(aim), -PI, PI)


## Hands the body back to idle or running, whichever the capsule is doing.
func end_dodge() -> void:
	if state == State.DODGING:
		dodge = null
		_skill = null
		if _velocity.length() > 0.02 and _wish.length() > 0.05:
			_start_moving(_velocity)
		else:
			_stop(Vector3.ZERO)
		dodge_ended.emit()


## Starts an attack clip on this tick, from whatever he is doing. Then set
## swing.seconds before every advance(): the attack's rule owns the clock. aim is the
## yaw of the blow.
func play_swing(clip_name: StringName, aim: float) -> void:
	var was_dodging := state == State.DODGING
	dodge = null
	swing = HeroSwing.new(rig, _library.clip(clip_name), aim)
	_skill = swing
	_feet.drop_brake()
	_shoved = false
	_switch(State.SWINGING, settings.swing_halflife, settings.start_kick)
	for foot in feet:
		foot.lands_still = true
	if was_dodging:
		dodge_ended.emit()


## Lets the legs go again: he runs off out of the follow-through, or stands.
func end_swing() -> void:
	if state != State.SWINGING:
		return
	var over := swing.is_over()
	swing = null
	_skill = null
	if _velocity.length() > 0.02 and _wish.length() > 0.05:
		_start_moving(_velocity)
	elif over:
		# The clip comes to rest in the stance itself: no braking step to take.
		_switch(State.STANDING, settings.blend_halflife)
		phase = 0.0
		_feet.rest()
	else:
		_stop(Vector3.ZERO)


## The clips' own pose on this tick, before the old one has faded out of it.
func clip_pose() -> HeroRig.Pose:
	return _clip_pose


## True while a blink has the body out of sight.
func is_hidden() -> bool:
	return state == State.DODGING and dodge.is_hidden()


## Largest yaw between chest and hips right now, for tests and tuning.
func twist() -> float:
	return _hips.twist


func final_pose() -> HeroRig.Pose:
	return _body.out


func _choose_state(delta: float, planar: Vector3, wish: Vector3) -> void:
	# Turning round passes through a standstill, which is not a stop. Pushing
	# against a wall is one.
	_still = 0.0 if planar.length() > 0.02 else _still + delta
	var wants := wish.length() > 0.05
	var moving := _still == 0.0 and wants
	match state:
		State.STANDING:
			# A stop slides for a moment too; only a longer one is a push.
			var sliding := not wants and planar.length() > settings.shove_speed
			_shoved_time = _shoved_time + delta if sliding else 0.0
			_shoved = (
				_shoved_time > settings.shove_delay or (sliding and _feet.is_left_behind(planar))
			)
			if moving or _shoved:
				_start_moving(planar)
		State.MOVING:
			if wants:
				_shoved = false
			var pushed := _shoved and planar.length() > settings.shove_speed * 0.7
			if not (wants or pushed) or _still > 0.05:
				_shoved = false
				_shoved_time = 0.0
				_stop(_velocity)
		State.DODGING:
			if dodge.is_over() or (moving and dodge.can_cancel()):
				_velocity = planar
				end_dodge()
		State.SWINGING:
			if swing.is_over():
				_velocity = planar
				end_swing()


func _switch(to: State, halflife: float, kick := 0.0) -> void:
	state = to
	_switched = true
	clip_changed.emit(halflife)
	_blend.halflife = halflife
	_blend.hips_halflife = halflife
	_blend.fall_speed = INF
	_blend.kick = kick


func _start_moving(planar: Vector3) -> void:
	var from_dodge := state == State.DODGING
	var from_rest := state == State.STANDING and _feet.standing_time > 0.3
	_hips.travel_yaw = LocomotionMath.yaw_of(planar)
	_heading = planar.normalized()
	_feet.drop_brake()
	_switch(State.MOVING, settings.blend_halflife, settings.start_kick if from_rest else 0.0)
	_loop_speed = maxf(planar.length(), 1.0)
	if from_dodge:
		# He comes up out of a crouch over a leg that pushes, not in the air.
		_blend.hips_halflife = settings.rise_halflife
		_loop_speed = maxf(_loop_speed, _wish.length())
	_mixer.choose(_loop_speed, _hips.yaw - _hips.travel_yaw, 0.0)
	phase = _push_off_phase(0.3 if from_dodge else 0.6)
	_feet.forgive_contacts()


## Phase in which a foot that stands on the ground pushes off while the other
## swings through. latest is how far that push may be over already, 0 to 1.
func _push_off_phase(latest: float) -> float:
	var down := SIDES.map(func(side: int) -> bool: return feet[side].mode == PLANTED)
	if not (down[0] or down[1]):
		return _mixer.closest_phase(
			_hips.to_local(feet[0].position), _hips.to_local(feet[1].position)
		)
	var ahead := LocomotionMath.direction_of(_hips.travel_yaw)
	var gap := (feet[0].position - feet[1].position).dot(ahead)
	# The foot further back swings first, as it would in the middle of a run.
	var push := HeroRig.LEFT if gap > 0.0 else HeroRig.RIGHT
	var sideways := LocomotionMath.direction_of(_feet.stance_yaw + PI / 2.0).dot(ahead)
	if absf(sideways) > 0.6:
		# Setting off sideways opens with the foot on that side.
		push = HeroRig.RIGHT if sideways > 0.0 else HeroRig.LEFT
	if not down[push]:
		push = 1 - push
	var window := _mixer.window(push)
	var sweep := maxf(_mixer.stride.length() * window.y, 0.05)
	var along := (feet[push].position - _hips.root).dot(ahead)
	var over := clampf(0.5 - along / sweep, 0.0, latest)
	return fposmod(window.x + window.y * over, 1.0)


## Comes to a halt: the weight goes on a little, and the feet take it (see HeroFeet).
func _stop(momentum: Vector3) -> void:
	_switch(State.STANDING, settings.blend_halflife)
	phase = 0.0
	_lean.carry_on(momentum, settings)
	_feet.stop(momentum)


func _advance_dodge(delta: float) -> void:
	if state == State.DODGING:
		var part := dodge.clip
		dodge.advance(delta)
		# Between two parts the body is hidden somewhere else: no blending.
		_cut = dodge.clip != part


## Asks whatever he is doing where the hips should turn, and turns them.
func _advance_hips(delta: float) -> void:
	_hips.begin(delta)
	match state:
		State.MOVING:
			_hips.travel_yaw = LocomotionMath.yaw_of(_wish if _wish.length() > 0.05 else _velocity)
			if _is_reversing():
				_hips.halflife = settings.pivot_turn_halflife
			_hips.follow_travel(_aims or _shoved, _loop_speed)
		State.STANDING:
			_feet.aim_hips()
		_:
			_skill.aim_hips(_hips, delta)
	_hips.advance(delta, state == State.MOVING)


func _choose_clips(delta: float) -> void:
	match state:
		State.STANDING:
			_phase_step = delta / _idle[0].length
		State.MOVING:
			_choose_loops(delta)
		_:
			phase = _skill.phase()
			_phase_step = 0.0
			_skill_clip[0] = _skill.clip


func _choose_loops(delta: float) -> void:
	var speed := _velocity.length()
	var look_ahead := settings.anticipation
	if _is_reversing():
		look_ahead = settings.pivot_anticipation
	var ahead := maxf(speed, lerpf(speed, _wish.length(), look_ahead))
	var halflife := settings.loop_halflife
	if ahead < _loop_speed and _gains and _wish.length() > _loop_speed - 0.5:
		# Only slow because the path bends: he keeps the arms and the stride of a run
		# through the corner instead of easing into a trot and out again.
		halflife = settings.corner_halflife
	_loop_speed = LocomotionMath.damp(_loop_speed, ahead, halflife, delta)
	# Eased too: at the standstill of a pivot the direction flips at once.
	var keep := exp(-LocomotionMath.LN2 * delta / settings.loop_halflife)
	_mixer.choose(_loop_speed, _hips.yaw - LocomotionMath.yaw_of(_heading), keep)
	var path_keep := exp(-LocomotionMath.LN2 * delta / 0.02)
	# Short quick steps through a corner, not long slow ones.
	var corner := smoothstep(0.5, 2.5, _loop_speed - speed) if _gains else 0.0
	_cornering = LocomotionMath.damp(_cornering, corner, settings.loop_halflife, delta)
	var rates := Vector2(lerpf(settings.min_rate, 1.0, _cornering), settings.max_rate)
	var own := maxf(_mixer.stride.length(), 0.3)
	var split := LocomotionMath.rate_and_stride(
		speed, own, _mixer.cadence, rates, settings.max_stride
	)
	var cycles := split.x * _mixer.cadence
	# Get a foot down at once to push back from. Eased, or a leg that is reaching
	# out would snap in.
	var hurries := _is_reversing() and not _has_planted_foot()
	_hurry = LocomotionMath.damp(
		_hurry, settings.pivot_hurry if hurries else 1.0, settings.pivot_hurry_halflife, delta
	)
	cycles *= _hurry
	_phase_step = cycles * delta
	var travel := Quaternion(Vector3.UP, -_hips.yaw) * _velocity / maxf(cycles, 0.01)
	if _switched:
		path_keep = 0.0
	_mixer.fit(travel, settings.max_stride, settings.max_path_turn, path_keep)
	# Slower than the path itself, which flips over at the standstill of a pivot.
	var turned := _mixer.turn * 0.5
	if not _switched:
		turned = LocomotionMath.damp(_hips.path_turn, turned, settings.foot_lead_halflife, delta)
	_hips.path_turn = turned


## True while the capsule still slides one way and the player wants the other.
func _is_reversing() -> bool:
	return _velocity.dot(_wish) < -0.3 * _velocity.length() * _wish.length()


func _has_planted_foot() -> bool:
	return feet[0].mode == PLANTED or feet[1].mode == PLANTED


func _sample_clips(pose: HeroRig.Pose) -> void:
	match state:
		State.STANDING:
			rig.sample(pose, _idle, _alone, phase)
		State.MOVING:
			rig.sample(pose, _mixer.loops, _mixer.weights, phase)
		_:
			rig.sample(pose, _skill_clip, _alone, phase)


## Samples the clips and lays the fading difference to the old pose on top.
func _sample(delta: float) -> void:
	if _switched:
		_sample_clips(_scratch)
	phase = fposmod(phase + _phase_step, 1.0)
	_sample_clips(_clip_pose)
	if _switched:
		_blend.start(_scratch, _clip_pose, delta)
	if _cut:
		_blend.stop()
	_blend.advance(_clip_pose, delta)


## Tells the feet all that this tick holds for them, and moves them on.
func _advance_feet(delta: float, last_root: Vector3, last_yaw: float) -> void:
	var tick := _feet.tick
	tick.runs = state == State.MOVING
	tick.skill = _skill
	tick.pose = _clip_pose
	tick.old_pose = _scratch
	tick.old_root = last_root
	tick.old_yaw = last_yaw
	tick.switched = _switched
	tick.cut = _cut
	tick.phase = phase
	tick.phase_step = _phase_step
	tick.velocity = _velocity
	tick.wish = _wish
	tick.loop_speed = _loop_speed
	tick.stretch = _body.stretch
	_feet.advance(delta)


## Puts hips, spine and legs together and writes the skeleton.
func _compose(delta: float) -> void:
	_body.dip = 0.0
	_body.fall_speed = _blend.fall_speed if state == State.DODGING else INF
	if state == State.MOVING and _is_reversing():
		_body.dip = settings.pivot_dip
	elif _feet.brake_left > 0.0:
		_feet.brake_left -= delta
		_body.dip = settings.brake_dip * _feet.brake_load
	_body.breathing.advance(breath, delta, _room_to_breathe(), state == State.STANDING)
	_body.pose(delta, _blend.pose, _hips.root, _hips.yaw, _hips.twist, _lean.lean, _lean.carry)
	for side in SIDES:
		if _body.overstretched[side]:
			var reached := _hips.to_world(_body.reached[side])
			_feet.let_go(side, reached, state == State.STANDING, state == State.MOVING)
	_body.face(wrapf(_hips.yaw - _hips.look, -PI, PI))
	rig.write(_body.out)


## Share of a breath that shows: the stride has the trunk busy, and a dodge or a
## swing leaves no room for one.
func _room_to_breathe() -> float:
	match state:
		State.MOVING:
			return settings.breath_on_the_move
		State.DODGING, State.SWINGING:
			return 0.0
	return 1.0
