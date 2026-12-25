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
## A named moment of the dodge clip was reached (takeoff, land, vanish, ...).
signal dodge_event(event: StringName)
## The dodge is over, or it was cancelled.
signal dodge_ended

enum State { STANDING, MOVING, DODGING }

const IDLE := &"idle_sway"
const SIDES: Array[int] = [HeroRig.LEFT, HeroRig.RIGHT]

@export var settings: LocomotionSettings

var state := State.STANDING
var rig: HeroRig
var feet: Array[HeroFoot] = []
## Shared phase of the loops: 0 is the left foot touching down.
var phase := 0.0
var hips_yaw := 0.0
var backward := false
## Lean as a ground vector: direction and radians.
var lean := Vector3.ZERO
var dodge: HeroDodge

var _library: ClipLibrary
var _idle: Array[ClipLibrary.Clip] = []
var _loops: Array[ClipLibrary.Clip] = []
var _quarters: Array[Array] = [[], [], [], []]
var _clips: Array[ClipLibrary.Clip] = []
var _weights := PackedFloat32Array()
var _phase_step := 0.0
var _stride := 1.0
## Seconds one full stride takes right now.
var _cycle := 1.0
## Speed the choice of loops is at; eases after the real one so arms never flick.
var _loop_speed := 0.0
## Shares of the forward, right, backward and left loops.
var _shares := Vector4(1, 0, 0, 0)

var _root := Vector3.ZERO
var _look := 0.0
var _velocity := Vector3.ZERO
## Direction of the last movement, kept through a standstill.
var _heading := Vector3.BACK
var _wish := Vector3.ZERO
var _travel_yaw := 0.0
var _hips_velocity := 0.0
var _still := 0.0
var _twist := 0.0
var _lean_velocity := Vector3.ZERO
var _carry := Vector3.ZERO
var _carry_velocity := Vector3.ZERO

var _stance_yaw := 0.0
var _standing_time := 10.0
var _turning := false
var _brace: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _skip_contact: Array[bool] = [false, false]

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
	if not library.has(IDLE) or library.loops(0).is_empty():
		push_error("The clip library needs %s and forward loops" % IDLE)
		return
	_library = library
	rig = HeroRig.new(skeleton)
	_idle = [library.clip(IDLE)]
	_loops.clear()
	for quarter in 4:
		_quarters[quarter] = library.loops(quarter)
		_loops.append_array(_quarters[quarter])
	_clip_pose = rig.new_pose()
	_scratch = rig.new_pose()
	feet = [HeroFoot.new(), HeroFoot.new()]
	_blend = PoseBlend.new(rig)
	_body = HeroBody.new(rig, feet, settings)
	reset(position, facing)


## Puts the hero into the idle at once, with no blending (spawning, teleports).
func reset(position: Vector3, facing: float) -> void:
	state = State.STANDING
	dodge = null
	_root = position
	_look = facing + PI
	_stance_yaw = _look
	hips_yaw = _look
	_velocity = Vector3.ZERO
	lean = Vector3.ZERO
	_carry = Vector3.ZERO
	_carry_velocity = Vector3.ZERO
	_clips = _idle
	_weights = PackedFloat32Array([1.0])
	rig.sample(_clip_pose, _clips, _weights, 0.0)
	_blend.reset(_clip_pose)
	for side in SIDES:
		var foot := feet[side]
		var clip := rig.foot_pose(_clip_pose, side)
		foot.clip_position = _to_world(clip.ball)
		foot.position = _home(side, _look)
		foot.velocity = Vector3.ZERO
		foot.yaw = _look
		foot.foot = clip.foot
		foot.toes = clip.toes
		foot.rebase(clip.foot, clip.toes)
		foot.plant()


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
	var last_root := _root
	var last_yaw := hips_yaw
	_root = position
	_look = wrapf(facing + PI, -PI, PI)
	_wish = wish
	_choose_state(delta, planar, wish)
	_velocity = planar
	if planar.length() > 0.001:
		_heading = planar.normalized()
	_advance_dodge(delta)
	_advance_hips(delta, wish, aims)
	_choose_clips(delta, wish)
	_advance_lean(delta, accel)
	_sample(delta)
	_advance_feet(delta, last_root, last_yaw)
	_compose(delta)
	_switched = false
	_cut = false


## Starts a dodge on this tick: kind is leap, dash or blink. Move the capsule
## yourself by the dodge's travel(); its events() and cancel_from() hold the rest.
func play_dodge(kind: StringName, direction: Vector3, distance: float) -> HeroDodge:
	var next := HeroDodge.create(_library, kind, direction, distance)
	if next == null:
		push_error("No clips for the dodge %s" % kind)
		return null
	dodge = next
	dodge.reached.connect(func(event: StringName) -> void: dodge_event.emit(event))
	_switch(State.DODGING, settings.dodge_halflife, settings.start_kick)
	return dodge


## Hands the body back to idle or running, whichever the capsule is doing.
func end_dodge() -> void:
	if state == State.DODGING:
		dodge = null
		if _velocity.length() > 0.02 and _wish.length() > 0.05:
			_start_moving(_velocity)
		else:
			_stop(_velocity * 0.5)
		dodge_ended.emit()


## True while a blink has the body out of sight.
func is_hidden() -> bool:
	return state == State.DODGING and dodge.is_hidden()


## Largest yaw between chest and hips right now, for tests and tuning.
func twist() -> float:
	return _twist


func final_pose() -> HeroRig.Pose:
	return _body.out


func _choose_state(delta: float, planar: Vector3, wish: Vector3) -> void:
	# Turning round passes through a standstill, which is not a stop. Pushing
	# against a wall is one.
	_still = 0.0 if planar.length() > 0.02 else _still + delta
	var moving := _still == 0.0 and wish.length() > 0.05
	match state:
		State.STANDING:
			if moving:
				_start_moving(planar)
		State.MOVING:
			if wish.length() <= 0.05 or _still > 0.05:
				_stop(_velocity)
		State.DODGING:
			if dodge.is_over() or (moving and dodge.can_cancel()):
				_velocity = planar
				end_dodge()


func _switch(to: State, halflife: float, kick := 0.0) -> void:
	state = to
	_switched = true
	_blend.halflife = halflife
	_blend.kick = kick


func _start_moving(planar: Vector3) -> void:
	var from_rest := state == State.STANDING and _standing_time > 0.3
	_travel_yaw = LocomotionMath.yaw_of(planar)
	_switch(State.MOVING, settings.blend_halflife, settings.start_kick if from_rest else 0.0)
	_loop_speed = maxf(planar.length(), 1.0)
	_shares = Vector4(1, 0, 0, 0)
	_weigh_loops(_loop_speed)
	var planted := feet.filter(func(f: HeroFoot) -> bool: return f.mode == HeroFoot.Mode.PLANTED)
	if from_rest and planted.size() > 0:
		phase = _push_off_phase()
	else:
		phase = _closest_phase()
	_skip_contact = [false, false]


## Phase that has one planted foot pushing off and the other swinging through.
func _push_off_phase() -> float:
	var ahead := LocomotionMath.direction_of(_travel_yaw)
	var gap := (feet[0].position - feet[1].position).dot(ahead)
	# The foot further back swings first, as it would in the middle of a run.
	var push := HeroRig.LEFT if gap > 0.0 else HeroRig.RIGHT
	var sideways := LocomotionMath.direction_of(_stance_yaw + PI / 2.0).dot(ahead)
	if absf(sideways) > 0.6:
		# Setting off sideways opens with the foot on that side.
		push = HeroRig.RIGHT if sideways > 0.0 else HeroRig.LEFT
	for side in SIDES:
		if feet[side].mode != HeroFoot.Mode.PLANTED:
			push = 1 - side
	var window := _window(push)
	return fposmod(window.x + window.y * 0.55, 1.0)


## Phase whose feet are nearest to where the feet are now.
func _closest_phase() -> float:
	var best := 0.0
	var best_cost := INF
	for i in 24:
		var at := i / 24.0
		rig.sample(_scratch, _loops, _weights, at)
		var cost := 0.0
		for side in SIDES:
			var ball := rig.foot_pose(_scratch, side).ball
			cost += ball.distance_squared_to(_to_local(feet[side].position))
		if cost < best_cost:
			best_cost = cost
			best = at
	return best


func _stop(momentum: Vector3) -> void:
	_switch(State.STANDING, settings.blend_halflife)
	phase = 0.0
	_standing_time = 0.0
	_turning = false
	_carry_velocity += momentum * settings.stop_carry
	_carry_velocity.y -= momentum.length() * settings.stop_dip
	_stance_yaw = hips_yaw
	if absf(wrapf(_look - hips_yaw, -PI, PI)) > settings.step_angle:
		_stance_yaw = _look
	var next := settings.catch_time
	var order: Array[int] = [0, 1]
	if feet[1].position.y < feet[0].position.y:
		order = [1, 0]
	for side in order:
		if feet[side].mode != HeroFoot.Mode.PLANTED:
			_brace[side] = (momentum * 0.02).limit_length(0.1)
			_step(side, next, 0.0)
			next *= 1.7


func _advance_dodge(delta: float) -> void:
	if state == State.DODGING:
		var part := dodge.clip
		dodge.advance(delta)
		# Between two parts the body is hidden somewhere else: no blending.
		_cut = dodge.clip != part


func _advance_hips(delta: float, wish: Vector3, aims: bool) -> void:
	var goal := hips_yaw
	var halflife := settings.hips_turn_halflife
	var twist_goal := 0.0
	match state:
		State.MOVING:
			_travel_yaw = LocomotionMath.yaw_of(wish if wish.length() > 0.05 else _velocity)
			if _is_reversing():
				halflife = settings.pivot_turn_halflife
			goal = _travel_yaw
			if aims:
				var travel := wrapf(_travel_yaw - _look, -PI, PI)
				backward = LocomotionMath.is_backward(
					travel, backward, settings.backward_enter, settings.backward_leave
				)
				goal = _look + LocomotionMath.hips_offset(travel, backward, settings.twist_limit)
				twist_goal = wrapf(_look - hips_yaw, -PI, PI)
			else:
				backward = false
		State.STANDING:
			var left := feet[0].yaw
			var mean := left + wrapf(feet[1].yaw - left, -PI, PI) * 0.5
			var left_over := wrapf(_look - mean, -PI, PI)
			goal = mean + clampf(left_over * 0.3, -0.35, 0.35)
			halflife = settings.hips_turn_halflife * 1.3
			twist_goal = wrapf(_look - hips_yaw, -PI, PI)
		State.DODGING:
			goal = LocomotionMath.yaw_of(dodge.direction)
			halflife = settings.dodge_turn_halflife
	var gap := wrapf(hips_yaw - goal, -PI, PI)
	if absf(gap) > 2.8 and gap * _hips_velocity > 0.0:
		# Nearly opposite: keep turning the way the hips already go.
		gap -= signf(gap) * TAU
	var s := LocomotionMath.spring_decay(gap, _hips_velocity, halflife, delta)
	hips_yaw = wrapf(goal + float(s[0]), -PI, PI)
	_hips_velocity = s[1]
	twist_goal = clampf(twist_goal, -settings.twist_limit, settings.twist_limit)
	_twist = LocomotionMath.damp(_twist, twist_goal, 0.03, delta)


func _advance_lean(delta: float, accel: Vector3) -> void:
	var goal := Vector3.ZERO
	if state == State.MOVING:
		goal = LocomotionMath.lean_from_acceleration(accel, settings.lean_gain, settings.lean_limit)
	var s := LocomotionMath.spring_decay(lean - goal, _lean_velocity, settings.lean_halflife, delta)
	lean = goal + s[0]
	_lean_velocity = s[1]
	s = LocomotionMath.spring_decay(_carry, _carry_velocity, settings.settle_halflife, delta)
	_carry = s[0]
	_carry_velocity = s[1]


func _choose_clips(delta: float, wish: Vector3) -> void:
	_stride = 1.0
	match state:
		State.STANDING:
			_clips = _idle
			_weights = PackedFloat32Array([1.0])
			_phase_step = delta / _idle[0].length
		State.DODGING:
			_clips = [dodge.clip]
			_weights = PackedFloat32Array([1.0])
			phase = dodge.phase()
			_phase_step = 0.0
		State.MOVING:
			var speed := _velocity.length()
			var look_ahead := settings.anticipation
			if _is_reversing():
				look_ahead = settings.pivot_anticipation
			var ahead := maxf(speed, lerpf(speed, wish.length(), look_ahead))
			_loop_speed = LocomotionMath.damp(_loop_speed, ahead, settings.loop_halflife, delta)
			var clockwise := hips_yaw - LocomotionMath.yaw_of(_heading)
			# Eased too: at the standstill of a pivot the direction flips at once.
			var shares := LocomotionMath.direction_weights(clockwise)
			var keep := exp(-LocomotionMath.LN2 * delta / settings.loop_halflife)
			_shares = shares.lerp(_shares, keep)
			_weigh_loops(_loop_speed)
			var stride := 0.0
			var cadence := 0.0
			for i in _loops.size():
				stride += _weights[i] * _loops[i].native_speed * _loops[i].length
				cadence += _weights[i] / _loops[i].length
			var split := LocomotionMath.rate_and_stride(
				speed,
				stride,
				cadence,
				Vector2(settings.min_rate, settings.max_rate),
				settings.max_stride
			)
			if _is_reversing() and not _has_planted_foot():
				# Get a foot down at once to push back from.
				split.x *= settings.pivot_hurry
			_phase_step = split.x * cadence * delta
			_cycle = 1.0 / maxf(split.x * cadence, 0.01)
			_stride = split.y


## True while the capsule still slides one way and the player wants the other.
func _is_reversing() -> bool:
	return _velocity.dot(_wish) < -0.3 * _velocity.length() * _wish.length()


func _has_planted_foot() -> bool:
	return feet.any(func(f: HeroFoot) -> bool: return f.mode == HeroFoot.Mode.PLANTED)


func _weigh_loops(speed: float) -> void:
	_clips = _loops
	_weights.resize(_loops.size())
	var at := 0
	for quarter in 4:
		var speeds := PackedFloat32Array()
		for loop: ClipLibrary.Clip in _quarters[quarter]:
			speeds.append(loop.native_speed)
		for weight in LocomotionMath.speed_weights(speeds, speed):
			_weights[at] = weight * _shares[quarter]
			at += 1


## Planted window of a foot in the blended loops, as (start, length). When the
## ground goes by faster than the leg can sweep, the stance shortens round its
## middle and the hero spends longer in the air, as a real sprinter does.
func _window(side: int) -> Vector2:
	var starts := PackedFloat32Array()
	var length := 0.0
	for i in _clips.size():
		var window := _clips[i].window(side)
		starts.append(window.x)
		length += window.y * _weights[i]
	var start := LocomotionMath.blend_wrapped(starts, _weights, 1.0)
	var sweep := _velocity.length() * length * _cycle
	if sweep > settings.max_sweep:
		var kept := length * settings.max_sweep / sweep
		start = fposmod(start + (length - kept) * 0.5, 1.0)
		length = kept
	return Vector2(start, length)


## Samples the clips and lays the fading difference to the old pose on top.
func _sample(delta: float) -> void:
	if _switched:
		rig.sample(_scratch, _clips, _weights, phase)
	phase = fposmod(phase + _phase_step, 1.0)
	rig.sample(_clip_pose, _clips, _weights, phase)
	if _switched:
		_blend.start(_scratch, _clip_pose, delta)
	if _cut:
		_blend.stop()
	_blend.advance(_clip_pose, delta)


func _advance_feet(delta: float, last_root: Vector3, last_yaw: float) -> void:
	var root := _root
	var yaw := hips_yaw
	for side in SIDES:
		var foot := feet[side]
		var clip := rig.foot_pose(_clip_pose, side)
		if _switched:
			var before := rig.foot_pose(_scratch, side)
			_root = last_root
			hips_yaw = last_yaw
			foot.clip_position = _to_world(_strided(before.ball))
			_root = root
			hips_yaw = yaw
		var at := _to_world(_strided(clip.ball))
		foot.clip_velocity = (at - foot.clip_position) / delta
		if _switched:
			foot.rebase(clip.foot, clip.toes)
		var was_planted := foot.mode == HeroFoot.Mode.PLANTED
		match state:
			State.MOVING:
				_plan_moving_foot(side)
			State.DODGING:
				_plan_dodging_foot(side)
		foot.clip_position = at
		if _cut:
			foot.jump_to_clip(clip.foot, clip.toes, hips_yaw)
		if foot.mode == HeroFoot.Mode.STEP and foot.step_progress < 0.5:
			_aim_step(side)
		foot.advance(
			delta,
			hips_yaw,
			clip.foot,
			clip.toes,
			settings.foot_release_halflife,
			settings.foot_twist_limit
		)
		if foot.mode == HeroFoot.Mode.PLANTED and not was_planted:
			foot_planted.emit(side, foot.position)
	if state == State.STANDING:
		_plan_standing_feet(delta)


func _plan_moving_foot(side: int) -> void:
	var window := _window(side)
	var progress := fposmod(phase - window.x, 1.0) / maxf(window.y, 0.001)
	_follow_window(side, progress < 1.0, progress)


func _plan_dodging_foot(side: int) -> void:
	_follow_window(side, dodge.clip.is_planted(side, phase), 0.0)


## Plants and releases a foot as the clip does, unless it had to let go early.
func _follow_window(side: int, down: bool, progress: float) -> void:
	var foot := feet[side]
	if not down:
		_skip_contact[side] = false
	if foot.mode == HeroFoot.Mode.PLANTED:
		var error := LocomotionMath.flat(foot.position - foot.clip_position).length()
		if not down or error > settings.max_lock_error:
			_skip_contact[side] = down
			foot.release(hips_yaw)
	elif foot.mode == HeroFoot.Mode.STEP:
		foot.release(hips_yaw)
	elif down and not _skip_contact[side] and progress < 0.5:
		if foot.position.y < foot.clip_position.y + 0.03 and _body.stretch[side] < 0.0:
			foot.plant()


## Idle: feet stay put while the chest turns, then step round one at a time.
func _plan_standing_feet(delta: float) -> void:
	_standing_time += delta
	var off_aim := absf(wrapf(_look - _stance_yaw, -PI, PI))
	if off_aim > (settings.step_angle * 0.4 if _turning else settings.turn_angle):
		_turning = true
		_stance_yaw = _look
	if feet[0].is_stepping() or feet[1].is_stepping():
		return
	if _standing_time < settings.settle_delay:
		return
	var tight := 0.45 if _turning else 1.0
	var worst := -1
	var worst_error := 1.0
	for side in SIDES:
		var gap := LocomotionMath.flat(feet[side].position - _home(side, _stance_yaw)).length()
		var turn := wrapf(_stance_yaw - feet[side].yaw, -PI, PI)
		var error := maxf(
			gap / (settings.step_distance * tight), absf(turn) / (settings.step_angle * tight)
		)
		# Turning opens with the foot on the side of the turn.
		if _turning and (turn > 0.0) == (side == HeroRig.LEFT):
			error *= 1.5 if error > 1.0 else 1.0
		if error > worst_error:
			worst = side
			worst_error = error
	if worst < 0:
		_turning = false
		return
	_brace[worst] = Vector3.ZERO
	var heading := _step_heading(worst)
	var reach := LocomotionMath.flat(feet[worst].position - _home(worst, heading)).length()
	var height := settings.step_height * clampf(0.5 + reach * 2.0, 0.6, 1.3)
	# A hero far off the aim hurries round.
	var hurry := remap(clampf(off_aim, 1.0, 2.5), 1.0, 2.5, 1.0, 0.65)
	_step(worst, settings.step_time * hurry, height)


func _step(side: int, seconds: float, height: float) -> void:
	_aim_step(side)
	feet[side].step_to(seconds, height)


func _aim_step(side: int) -> void:
	feet[side].step_yaw = _step_heading(side)
	feet[side].step_target = _home(side, feet[side].step_yaw) + _brace[side]


## Heading for a stepping foot: the stance, but never twisted too far from the
## other foot, so a big turn takes several steps.
func _step_heading(side: int) -> float:
	var other := feet[1 - side].yaw
	var turn := wrapf(_stance_yaw - other, -PI, PI)
	return other + clampf(turn, -settings.widest_step_turn, settings.widest_step_turn)


## Where a standing foot belongs: its place in the idle, under the capsule.
func _home(side: int, heading: float) -> Vector3:
	var pose := _clip_pose if state == State.STANDING and not _switched else _idle_pose()
	var ball := rig.foot_pose(pose, side).ball
	ball.y = rig.legs[side].ball_height
	return _root + Quaternion(Vector3.UP, heading) * ball


func _idle_pose() -> HeroRig.Pose:
	rig.sample(_scratch, _idle, PackedFloat32Array([1.0]), 0.0)
	return _scratch


## Stretches or shortens a foot's reach along the travel (stride scaling).
func _strided(ball: Vector3) -> Vector3:
	if state != State.MOVING:
		return ball
	var along := Quaternion(Vector3.UP, -hips_yaw) * _heading
	return ball + along * (ball.dot(along) * (_stride - 1.0))


## Puts hips, spine and legs together and writes the skeleton.
func _compose(delta: float) -> void:
	_body.dip = settings.pivot_dip if state == State.MOVING and _is_reversing() else 0.0
	_body.pose(delta, _blend.pose, _root, hips_yaw, _twist, lean, _carry)
	for side in SIDES:
		if _body.overstretched[side]:
			# The leg is at full stretch: let go from where it really reaches.
			feet[side].position = _to_world(_body.reached[side])
			if state == State.STANDING:
				_step(side, settings.catch_time * 1.7, settings.step_height * 0.6)
			else:
				feet[side].release(hips_yaw)
				_skip_contact[side] = true
	_body.face(wrapf(hips_yaw - _look, -PI, PI))
	rig.write(_body.out)


func _to_world(local: Vector3) -> Vector3:
	return _root + Quaternion(Vector3.UP, hips_yaw) * local


func _to_local(world: Vector3) -> Vector3:
	return Quaternion(Vector3.UP, -hips_yaw) * (world - _root)
