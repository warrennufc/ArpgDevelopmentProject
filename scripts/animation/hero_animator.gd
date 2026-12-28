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
var hips_yaw := 0.0
var backward := false
## Lean as a ground vector: direction and radians.
var lean := Vector3.ZERO
var dodge: HeroDodge
## The attack clip being played, and where in it he is, in the clip's own seconds.
var swing: ClipLibrary.Clip
var swing_seconds := 0.0
## The clock his chest breathes by. Whoever owns it runs it; without one the chest
## is still.
var breath: BreathCycle

var _library: ClipLibrary
var _mixer: LoopMixer
var _idle: Array[ClipLibrary.Clip] = []
var _dodge_part: Array[ClipLibrary.Clip] = []
var _swing_part: Array[ClipLibrary.Clip] = []
var _alone := PackedFloat32Array([1.0])
var _phase_step := 0.0
## Speed the choice of loops is at; eases after the real one so arms never flick.
var _loop_speed := 0.0

var _root := Vector3.ZERO
var _look := 0.0
var _velocity := Vector3.ZERO
## Direction of the last movement, kept through a standstill.
var _heading := Vector3.BACK
var _wish := Vector3.ZERO
## True while the capsule speeds up the way the player wants. Sliding along a wall
## it does not, however far it falls short.
var _gains := false
## How much he hurries his steps through a corner, 0 to 1.
var _cornering := 0.0
var _travel_yaw := 0.0
var _hips_velocity := 0.0
## How long he still turns slowly, as he comes out of a dodge.
var _dodge_turn_left := 0.0
## Where the hips are turning to, and how quickly.
var _hips_goal := 0.0
var _hips_halflife := 0.1
var _hips_fastest := INF
## How far ahead of the hips each foot in the air points, for the turn that is
## still to come once it stands.
var _foot_lead: Array[float] = [0.0, 0.0]
var _foot_lead_speed: Array[float] = [0.0, 0.0]
## Turn of the feet along a bent path.
var _path_turn := 0.0
var _still := 0.0
var _twist := 0.0
var _lean_velocity := Vector3.ZERO
var _carry := Vector3.ZERO
var _carry_velocity := Vector3.ZERO
## Moved by something other than the player's wish, and for how long.
var _shoved := false
var _shoved_time := 0.0

var _stance_yaw := 0.0
var _standing_time := 10.0
var _turning := false
## Standing with the other foot in front than the idle has.
var _mirrored := false
var _brace: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## How much faster the loops run to get a foot down for a pivot.
var _hurry := 1.0
## Which way round a foot steps about the other one: 1 to the left, -1 to the right.
var _step_way: Array[float] = [0.0, 0.0]
## Foot that takes the load of a stop when it lands (-1: none), how hard, and
## how long the knees still give.
var _brake_side := -1
var _brake_load := 0.0
var _brake_left := 0.0
## Where a braking capsule will come to rest, from where it is.
var _coast := Vector3.ZERO
var _skip_contact: Array[bool] = [false, false]

var _blend: PoseBlend
var _body: HeroBody
var _clip_pose: HeroRig.Pose
var _scratch: HeroRig.Pose
var _clip_foot := HeroRig.FootPose.new()
var _spot_pose: HeroRig.Pose
var _spot_foot := HeroRig.FootPose.new()
var _idle_balls: Array[Vector3] = []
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
	_mixer = LoopMixer.new(library, rig)
	_clip_pose = rig.new_pose()
	_scratch = rig.new_pose()
	_spot_pose = rig.new_pose()
	feet = [HeroFoot.new(rig.legs[0], settings), HeroFoot.new(rig.legs[1], settings)]
	_blend = PoseBlend.new(rig)
	_body = HeroBody.new(rig, feet, settings)
	_body.breathing = BreathLayer.new(rig, library, settings)
	rig.sample(_scratch, _idle, _alone, 0.0)
	_idle_balls.clear()
	for side in SIDES:
		_idle_balls.append(LocomotionMath.flat(rig.foot_pose(_scratch, side, _clip_foot).ball))
	reset(position, facing)


## Puts the hero into the idle at once, with no blending (spawning, teleports).
## Nothing of what went before is left: the next ticks are those of a new hero.
func reset(position: Vector3, facing: float) -> void:
	var was_dodging := state == State.DODGING
	state = State.STANDING
	dodge = null
	swing = null
	phase = 0.0
	backward = false
	_root = position
	_look = wrapf(facing + PI, -PI, PI)
	_stance_yaw = _look
	hips_yaw = _look
	_travel_yaw = _look
	_heading = LocomotionMath.direction_of(_look)
	_loop_speed = 0.0
	_hips_velocity = 0.0
	_dodge_turn_left = 0.0
	_hips_fastest = INF
	_hips_goal = _look
	_foot_lead = [0.0, 0.0]
	_foot_lead_speed = [0.0, 0.0]
	_twist = 0.0
	_still = 0.0
	_velocity = Vector3.ZERO
	_gains = false
	_cornering = 0.0
	_path_turn = 0.0
	_wish = Vector3.ZERO
	lean = Vector3.ZERO
	_lean_velocity = Vector3.ZERO
	_carry = Vector3.ZERO
	_carry_velocity = Vector3.ZERO
	_shoved = false
	_shoved_time = 0.0
	_standing_time = 10.0
	_turning = false
	_hurry = 1.0
	_mirrored = false
	_brace = [Vector3.ZERO, Vector3.ZERO]
	_brake_side = -1
	_brake_left = 0.0
	_coast = Vector3.ZERO
	_skip_contact = [false, false]
	_switched = false
	_cut = false
	_body.reset()
	_body.breathing.reset(breath)
	rig.sample(_clip_pose, _idle, _alone, 0.0)
	_blend.reset(_clip_pose)
	for side in SIDES:
		var clip := rig.foot_pose(_clip_pose, side, _clip_foot)
		feet[side].reset(_home(side, _look), _look, clip)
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
	var last_root := _root
	var last_yaw := hips_yaw
	_root = position
	_look = wrapf(facing + PI, -PI, PI)
	_wish = wish
	_foresee_stop(planar, accel)
	_choose_state(delta, planar, wish)
	_velocity = planar
	_gains = accel.dot(wish) > settings.corner_push * wish.length()
	if planar.length() > 0.001:
		_heading = planar.normalized()
	_advance_dodge(delta)
	_advance_hips(delta, wish, aims)
	_choose_clips(delta)
	_advance_lean(delta, accel)
	_sample(delta)
	_advance_feet(delta, last_root, last_yaw)
	_compose(delta)
	_switched = false
	_cut = false


## The heading nearest to goal that wrings no planted foot under the hips. A dodge
## pushes off from feet that stay where they are, so the hips cannot come all the way
## round before he leaves the ground.
func _within_reach_of_feet(goal: float, most: float) -> float:
	var turn := wrapf(goal - hips_yaw, -PI, PI)
	for side in SIDES:
		if feet[side].mode == PLANTED:
			turn = feet[side].limit_hips_turn(_path_yaw(), turn, most)
	return hips_yaw + turn


## Starts a dodge on this tick: kind is leap, dash or blink. Move the capsule
## yourself by the dodge's travel(); its events() and cancel_from() hold the rest.
## The rules (travel, invulnerable time, the landing hit, when he may move again)
## belong to Gameplay's own count of physics ticks, not to dodge.seconds.
## With no direction it goes where the hero faces.
func play_dodge(kind: StringName, direction: Vector3, distance: float) -> HeroDodge:
	var toward := LocomotionMath.flat(direction)
	if toward.length() < 0.001:
		toward = LocomotionMath.direction_of(_look)
	var next := HeroDodge.create(_library, kind, toward, distance)
	if next == null:
		push_error("No clips for the dodge %s" % kind)
		return null
	dodge = next
	dodge.reached.connect(func(event: StringName) -> void: dodge_event.emit(event))
	_dodge_part = [dodge.clip]
	_brake_side = -1
	_brake_left = 0.0
	_shoved = false
	_switch(State.DODGING, settings.dodge_halflife, settings.start_kick)
	_blend.hips_halflife = (
		settings.blink_hips_halflife if dodge.teleports() else settings.dodge_hips_halflife
	)
	_blend.fall_speed = settings.blink_fall_speed if dodge.teleports() else INF
	return dodge


## Hands the body back to idle or running, whichever the capsule is doing.
func end_dodge() -> void:
	if state == State.DODGING:
		dodge = null
		if _velocity.length() > 0.02 and _wish.length() > 0.05:
			_start_moving(_velocity)
		else:
			_stop(Vector3.ZERO)
		dodge_ended.emit()


## Starts an attack clip on this tick, from whatever he is doing. Then give its time
## with set_swing_time() before every advance(): the attack's rule owns the clock.
func play_swing(clip_name: StringName) -> void:
	var was_dodging := state == State.DODGING
	dodge = null
	swing = _library.clip(clip_name)
	_swing_part = [swing]
	swing_seconds = 0.0
	_brake_side = -1
	_brake_left = 0.0
	_shoved = false
	_switch(State.SWINGING, settings.swing_halflife, settings.start_kick)
	for foot in feet:
		foot.lands_still = true
	if was_dodging:
		dodge_ended.emit()


func set_swing_time(seconds: float) -> void:
	swing_seconds = maxf(seconds, 0.0)


## Lets the legs go again: he runs off out of the follow-through, or stands.
func end_swing() -> void:
	if state != State.SWINGING:
		return
	var over := swing_seconds >= swing.length
	swing = null
	if _velocity.length() > 0.02 and _wish.length() > 0.05:
		_start_moving(_velocity)
	elif over:
		# The clip comes to rest in the stance itself: no braking step to take.
		_switch(State.STANDING, settings.blend_halflife)
		phase = 0.0
		_standing_time = settings.settle_delay
		_turning = false
		_mirrored = false
		_stance_yaw = hips_yaw
		_brace = [Vector3.ZERO, Vector3.ZERO]
	else:
		_stop(Vector3.ZERO)


## Where along the haft the right fist is in the clip, or fallback outside a swing.
func grip_along(fallback: float) -> float:
	if state != State.SWINGING or swing.grip.is_empty():
		return fallback
	var at := clampf(swing_seconds * 60.0, 0.0, swing.grip.size() - 1.0)
	var i := mini(int(at), swing.grip.size() - 2)
	return lerpf(swing.grip[i], swing.grip[i + 1], at - i)


## The clips' own pose on this tick, before the old one has faded out of it.
func clip_pose() -> HeroRig.Pose:
	return _clip_pose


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
	var wants := wish.length() > 0.05
	var moving := _still == 0.0 and wants
	match state:
		State.STANDING:
			# A stop slides for a moment too; only a longer one is a push.
			var sliding := not wants and planar.length() > settings.shove_speed
			_shoved_time = _shoved_time + delta if sliding else 0.0
			_shoved = _shoved_time > settings.shove_delay or (sliding and _is_left_behind(planar))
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
			if swing_seconds >= swing.length:
				_velocity = planar
				end_swing()


## True when a foot he stands on trails too far behind a push. The slide at the
## end of a run is over before that counts.
func _is_left_behind(planar: Vector3) -> bool:
	if _standing_time < settings.settle_delay:
		return false
	var ahead := planar.normalized()
	return SIDES.any(
		func(side: int) -> bool:
			var gap := (_root - feet[side].position).dot(ahead)
			return feet[side].mode == PLANTED and gap > settings.shove_reach
	)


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
	var from_rest := state == State.STANDING and _standing_time > 0.3
	_travel_yaw = LocomotionMath.yaw_of(planar)
	_heading = planar.normalized()
	_brake_left = 0.0
	_brake_side = -1
	_switch(State.MOVING, settings.blend_halflife, settings.start_kick if from_rest else 0.0)
	_loop_speed = maxf(planar.length(), 1.0)
	if from_dodge:
		# He comes up out of a crouch over a leg that pushes, not in the air.
		_blend.hips_halflife = settings.rise_halflife
		_loop_speed = maxf(_loop_speed, _wish.length())
	_mixer.choose(_loop_speed, hips_yaw - _travel_yaw, 0.0)
	phase = _push_off_phase(0.3 if from_dodge else 0.6)
	_skip_contact = [false, false]


## Phase in which a foot that stands on the ground pushes off while the other
## swings through. latest is how far that push may be over already, 0 to 1.
func _push_off_phase(latest: float) -> float:
	var down := SIDES.map(func(side: int) -> bool: return feet[side].mode == PLANTED)
	if not (down[0] or down[1]):
		return _mixer.closest_phase(_to_local(feet[0].position), _to_local(feet[1].position))
	var ahead := LocomotionMath.direction_of(_travel_yaw)
	var gap := (feet[0].position - feet[1].position).dot(ahead)
	# The foot further back swings first, as it would in the middle of a run.
	var push := HeroRig.LEFT if gap > 0.0 else HeroRig.RIGHT
	var sideways := LocomotionMath.direction_of(_stance_yaw + PI / 2.0).dot(ahead)
	if absf(sideways) > 0.6:
		# Setting off sideways opens with the foot on that side.
		push = HeroRig.RIGHT if sideways > 0.0 else HeroRig.LEFT
	if not down[push]:
		push = 1 - push
	var window := _mixer.window(push)
	var sweep := maxf(_mixer.stride.length() * window.y, 0.05)
	var along := (feet[push].position - _root).dot(ahead)
	var over := clampf(0.5 - along / sweep, 0.0, latest)
	return fposmod(window.x + window.y * over, 1.0)


## Works out how far a braking capsule still slides, so feet land where it stops.
func _foresee_stop(planar: Vector3, accel: Vector3) -> void:
	var speed := planar.length()
	_coast = Vector3.ZERO
	if speed > 0.05:
		var braking := -accel.dot(planar) / speed
		if braking > 5.0:
			_coast = (planar * speed / (2.0 * braking)).limit_length(0.35)


## Comes to a halt: a foot in the air reaches ahead and takes the load, and the
## other follows into the stance.
func _stop(momentum: Vector3) -> void:
	_switch(State.STANDING, settings.blend_halflife)
	phase = 0.0
	_standing_time = 0.0
	_turning = false
	_mirrored = false
	_carry_velocity += momentum * settings.stop_carry
	_stance_yaw = hips_yaw
	if absf(wrapf(_look - hips_yaw, -PI, PI)) > settings.step_angle:
		_stance_yaw = _look
	_brace = [Vector3.ZERO, Vector3.ZERO]
	var speed := momentum.length()
	var ahead := momentum / speed if speed > 0.01 else Vector3.ZERO
	var first := _brake_foot(ahead)
	_brake_side = first
	_brake_load = clampf(speed / 6.0, 0.0, 1.0)
	_mirror_for(first, ahead)
	_brace[first] = ahead * settings.brake_reach * _brake_load
	if feet[first].mode == PLANTED:
		_land_brake(first)
	var wait := 0.0
	for side: int in [first, 1 - first]:
		if feet[side].mode != PLANTED:
			var gap := LocomotionMath.flat(_home(side, _stance_yaw) - feet[side].position).length()
			var times := settings.catch_times
			var seconds := clampf(gap / 6.0, times.x, times.y) + wait
			_step(side, seconds, settings.catch_height.x + minf(gap, 1.0) * settings.catch_height.y)
			wait = 0.09


## The foot to brake with: one that already stands in front, or else the one in
## the air that is further ahead.
func _brake_foot(ahead: Vector3) -> int:
	var reach: Array[float] = [0.0, 0.0]
	for side in SIDES:
		reach[side] = (feet[side].position - _root).dot(ahead)
		if feet[side].mode != PLANTED:
			reach[side] += clampf(feet[side].velocity.dot(ahead) * 0.05, 0.0, 0.5)
	return HeroRig.LEFT if reach[0] >= reach[1] else HeroRig.RIGHT


## Swaps the places of the stance if the braking foot is not the one the idle has
## on that side; a step puts it right once the hero has settled.
func _mirror_for(first: int, ahead: Vector3) -> void:
	var along := LocomotionMath.direction_of(_stance_yaw).dot(ahead)
	if absf(along) > 0.6:
		var front := HeroRig.LEFT if _idle_balls[0].z > _idle_balls[1].z else HeroRig.RIGHT
		_mirrored = (first == front) != (along > 0.0)


func _land_brake(side: int) -> void:
	if side == _brake_side:
		_brake_side = -1
		_brake_left = settings.brake_time


func _advance_dodge(delta: float) -> void:
	if state == State.DODGING:
		var part := dodge.clip
		dodge.advance(delta)
		# Between two parts the body is hidden somewhere else: no blending.
		_cut = dodge.clip != part
		_dodge_part[0] = dodge.clip


func _advance_hips(delta: float, wish: Vector3, aims: bool) -> void:
	var goal := hips_yaw
	var most := INF
	var fastest := _exit_turn_speed(delta)
	var halflife := settings.hips_turn_halflife
	var twist_goal := 0.0
	match state:
		State.MOVING:
			_travel_yaw = LocomotionMath.yaw_of(wish if wish.length() > 0.05 else _velocity)
			if _is_reversing():
				halflife = settings.pivot_turn_halflife
			goal = _travel_yaw
			most = settings.stance_turn_limit
			if aims or _shoved:
				var travel := wrapf(_travel_yaw - _look, -PI, PI)
				backward = LocomotionMath.is_backward(
					travel, backward, settings.backward_enter, settings.backward_leave
				)
				var share := lerpf(
					settings.walk_hips_share,
					settings.run_hips_share,
					smoothstep(1.8, 4.0, _loop_speed)
				)
				goal = (
					_look
					+ LocomotionMath.hips_offset(travel, backward, share, settings.twist_limit)
				)
				twist_goal = wrapf(_look - hips_yaw, -PI, PI)
			else:
				backward = false
				# The hips may have to wait for a foot; the chest and head do not.
				twist_goal = clampf(
					wrapf(goal - hips_yaw, -PI, PI), -settings.chest_lead, settings.chest_lead
				)
		State.STANDING:
			var left := feet[0].yaw
			var mean := left + wrapf(feet[1].yaw - left, -PI, PI) * 0.5 - _splay()
			var left_over := wrapf(_look - mean, -PI, PI)
			goal = mean + clampf(left_over * 0.3, -0.35, 0.35)
			halflife = settings.hips_turn_halflife * 1.3
			twist_goal = wrapf(_look - hips_yaw, -PI, PI)
		State.DODGING:
			goal = LocomotionMath.yaw_of(dodge.direction)
			halflife = settings.dodge_turn_halflife
			# A foot he pushes off or lands on holds the hips back; the chest and head
			# go ahead of them.
			most = settings.stance_turn_limit
			var dashes := dodge.kind == &"dash"
			fastest = settings.dash_turn_speed if dashes else settings.dodge_turn_speed
			_dodge_turn_left = settings.dodge_exit_seconds
			twist_goal = clampf(
				wrapf(goal - hips_yaw, -PI, PI), -settings.chest_lead, settings.chest_lead
			)
			if dodge.has_vanished():
				# Out of sight he turns the rest of the way at once, even if a slow
				# frame went past the moment he was hidden.
				hips_yaw = goal
				_hips_velocity = 0.0
				twist_goal = 0.0
				_twist = 0.0
		State.SWINGING:
			# The clip turns pelvis and chest by itself, from the aim.
			goal = _look
			halflife = settings.swing_turn_halflife
			fastest = settings.swing_turn_speed
	_hips_goal = goal
	if is_finite(most):
		goal = _within_reach_of_feet(goal, most)
	var gap := wrapf(hips_yaw - goal, -PI, PI)
	if absf(gap) > 2.8 and gap * _hips_velocity > 0.0:
		# Nearly opposite: keep turning the way the hips already go.
		gap -= signf(gap) * TAU
	# Half a turn takes a little longer than a glance aside, so the feet keep up.
	# In a dodge the limit on the speed does that, and he has to be off at once.
	if state != State.DODGING:
		halflife *= 1.0 + 0.5 * smoothstep(1.2, 2.6, absf(gap))
	_hips_halflife = halflife
	_hips_fastest = fastest
	# Pulled toward a point only so far ahead, the spring never gets past fastest.
	var pull := fastest * halflife / LocomotionMath.LN2
	gap = clampf(gap, -pull, pull)
	var s := LocomotionMath.spring_decay(gap, _hips_velocity, halflife, delta)
	hips_yaw = wrapf(hips_yaw + float(s[0]) - gap, -PI, PI)
	_hips_velocity = s[1]
	twist_goal = clampf(twist_goal, -settings.twist_limit, settings.twist_limit)
	# The turn of the chest over the ground is the hips' and the spine's together.
	var turned := float(s[0]) - gap
	var chest := turned + LocomotionMath.damp(_twist, twist_goal, 0.03, delta) - _twist
	var most_chest := fastest * settings.dodge_chest_share * delta
	_twist += clampf(chest, -most_chest, most_chest) - turned


## Fastest the hips may turn right after a dodge. The limit loosens toward the end
## instead of dropping all at once in the middle of a turn.
func _exit_turn_speed(delta: float) -> float:
	_dodge_turn_left = maxf(_dodge_turn_left - delta, 0.0)
	var held := smoothstep(0.0, 0.3, _dodge_turn_left / settings.dodge_exit_seconds)
	return settings.dodge_exit_turn_speed / held if held > 0.0 else INF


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


func _choose_clips(delta: float) -> void:
	match state:
		State.STANDING:
			_phase_step = delta / _idle[0].length
		State.DODGING:
			phase = dodge.phase()
			_phase_step = 0.0
		State.SWINGING:
			phase = clampf(swing_seconds / swing.length, 0.0, 0.9999)
			_phase_step = 0.0
		State.MOVING:
			_choose_loops(delta)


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
	_mixer.choose(_loop_speed, hips_yaw - LocomotionMath.yaw_of(_heading), keep)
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
	var travel := Quaternion(Vector3.UP, -hips_yaw) * _velocity / maxf(cycles, 0.01)
	if _switched:
		path_keep = 0.0
	_mixer.fit(travel, settings.max_stride, settings.max_path_turn, path_keep)
	# Slower than the path itself, which flips over at the standstill of a pivot.
	var turned := _mixer.turn * 0.5
	if not _switched:
		turned = LocomotionMath.damp(_path_turn, turned, settings.foot_lead_halflife, delta)
	_path_turn = turned


## True while the capsule still slides one way and the player wants the other.
func _is_reversing() -> bool:
	return _velocity.dot(_wish) < -0.3 * _velocity.length() * _wish.length()


func _has_planted_foot() -> bool:
	return feet[0].mode == PLANTED or feet[1].mode == PLANTED


## Planted window of a foot in the blended loops, as (start, length). When the
## ground goes by faster than the leg can sweep, the stance shortens round its
## middle and the hero spends longer in the air, as a real sprinter does.
func _window(side: int, delta: float) -> Vector2:
	var window := _mixer.window(side)
	var sweep := _velocity.length() * window.y * delta / maxf(_phase_step, 0.0001)
	if sweep > settings.max_sweep:
		var kept := window.y * settings.max_sweep / sweep
		return Vector2(fposmod(window.x + (window.y - kept) * 0.5, 1.0), kept)
	return window


func _sample_clips(pose: HeroRig.Pose) -> void:
	match state:
		State.STANDING:
			rig.sample(pose, _idle, _alone, phase)
		State.DODGING:
			rig.sample(pose, _dodge_part, _alone, phase)
		State.SWINGING:
			rig.sample(pose, _swing_part, _alone, phase)
		State.MOVING:
			rig.sample(pose, _mixer.loops, _mixer.weights, phase)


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


func _advance_feet(delta: float, last_root: Vector3, last_yaw: float) -> void:
	for side in SIDES:
		var foot := feet[side]
		_lead_foot(side, delta)
		var path_yaw := _path_yaw() + _foot_lead[side]
		var old_foot := Quaternion.IDENTITY
		var old_toes := Quaternion.IDENTITY
		if _switched:
			var old := _follow_clip(foot, side, _scratch, last_root, last_yaw)
			old_foot = old.foot
			old_toes = old.toes
			foot.change_clip()
		var before := foot.clip_position
		var clip := _follow_clip(foot, side, _clip_pose, _root, hips_yaw)
		var after := foot.clip_position
		foot.clip_velocity = (after - before) / delta
		if _switched:
			foot.clip_position = before
			foot.rebase(old_foot, old_toes, clip, delta)
			foot.clip_position = after
		match state:
			State.MOVING:
				_plan_moving_foot(side, delta, path_yaw)
			State.DODGING:
				var part := dodge.clip
				var until := part.until_landing(side, phase) * part.length
				_follow_window(side, part.is_planted(side, phase), 0.0, until, path_yaw)
				if dodge.is_hidden():
					# Out of sight on the way to where a blink ends: nothing to land on.
					foot.until_landing = INF
			State.SWINGING:
				_plan_swinging_foot(side, delta)
		if _cut:
			foot.reset(foot.clip_position, hips_yaw, clip)
		if foot.mode == HeroFoot.Mode.STEP and foot.step_progress < 0.6:
			_aim_step(side, 1.0 - exp(-LocomotionMath.LN2 * delta / 0.02))
		# A foot that reappears after a blink comes down there, new to the ground.
		var was_planted := foot.mode == PLANTED and not _cut
		foot.advance(delta, path_yaw, clip, _root.y)
		if foot.mode == HeroFoot.Mode.FREE and foot.until_landing <= 0.0 and foot.height < 0.003:
			if _body.stretch[side] < 0.02:
				foot.plant()
			else:
				_skip_contact[side] = true
		if foot.mode == PLANTED and not was_planted:
			_land_brake(side)
			foot_planted.emit(side, foot.position)
	if state == State.STANDING:
		_plan_standing_feet(delta)


## Points a foot in the air the way it will have to point in the middle of its next
## stance, as a runner does who puts his foot down already turned. It then has
## little left to pivot while he stands on it.
func _lead_foot(side: int, delta: float) -> void:
	var foot := feet[side]
	if state != State.MOVING or foot.mode == PLANTED:
		_foot_lead[side] = 0.0
		_foot_lead_speed[side] = 0.0
		return
	var seconds := foot.until_landing if is_finite(foot.until_landing) else 0.0
	seconds += _mixer.window(side).y * 0.5 * delta / maxf(_phase_step, 0.0001)
	var gap := wrapf(hips_yaw - _hips_goal, -PI, PI)
	var left: float = LocomotionMath.spring_decay(gap, _hips_velocity, _hips_halflife, seconds)[0]
	var turn := clampf(left - gap, -_hips_fastest * seconds, _hips_fastest * seconds)
	# The legs come round against the hips in about the same time.
	var speed := maxf(_wish.length(), _loop_speed)
	var legs := _mixer.heading_to_come(side, speed, _hips_goal - _travel_yaw)
	turn += legs * (1.0 - exp(-LocomotionMath.LN2 * seconds / _hips_halflife))
	var now := _mixer.heading(side)
	var most := maxf(settings.foot_twist_limit, absf(now))
	var lead := clampf(now + turn, -most, most) - now
	lead = clampf(lead, -settings.most_foot_lead, settings.most_foot_lead)
	# Hardly while the sole is close to the floor: turning there scrapes the heel.
	var time := delta * smoothstep(0.0, settings.fast_clearance, foot.height)
	var s := LocomotionMath.spring_decay(
		_foot_lead[side] - lead, _foot_lead_speed[side], settings.foot_lead_halflife, time
	)
	_foot_lead[side] = lead + float(s[0])
	_foot_lead_speed[side] = s[1]


## Heading the clip's feet are laid on: they point some of the way along a path
## that was turned.
func _path_yaw() -> float:
	return hips_yaw + (_path_turn if state == State.MOVING else 0.0)


## Tells a foot where a clip pose has it, for a place and heading of the hips.
func _follow_clip(
	foot: HeroFoot, side: int, pose: HeroRig.Pose, root: Vector3, yaw: float
) -> HeroRig.FootPose:
	var clip := rig.foot_pose(pose, side, _clip_foot)
	foot.clip_height = clip.ball.y - rig.legs[side].ball_over_floor(clip.foot, clip.toes)
	var ball := _mixer.bend(clip.ball, side) if state == State.MOVING else clip.ball
	foot.clip_position = root + Quaternion(Vector3.UP, yaw) * ball
	return clip


func _plan_moving_foot(side: int, delta: float, path_yaw: float) -> void:
	var window := _window(side, delta)
	var since := fposmod(phase - window.x, 1.0)
	var until := (1.0 - since) * delta / maxf(_phase_step, 0.0001)
	_follow_window(side, since < window.y, since / maxf(window.y, 0.001), until, path_yaw)


## Plants and releases a foot as the clip does, unless it had to let go early or
## comes too late. until is the time in seconds to the clip's next landing.
func _follow_window(side: int, down: bool, progress: float, until: float, path_yaw: float) -> void:
	var foot := feet[side]
	# A blink gathers on the spot: its feet stop dead like any others, and stand
	# wherever they come down until it vanishes.
	var stays := state == State.DODGING and dodge.teleports()
	foot.lands_still = stays or state != State.DODGING
	if not down or stays:
		_skip_contact[side] = false
	elif state == State.DODGING and foot.mode != PLANTED and _is_turning_in_flight():
		_skip_contact[side] = true
	if foot.mode == PLANTED:
		var error := LocomotionMath.flat(foot.position - foot.clip_position).length()
		var wrung := foot.turned_from(hips_yaw) > settings.foot_let_go
		if not down or (not stays and (wrung or error > settings.max_lock_error)):
			_skip_contact[side] = down
			foot.release(path_yaw)
	elif foot.mode == HeroFoot.Mode.STEP:
		foot.release(path_yaw)
	var lands := down and not _skip_contact[side] and progress < settings.latest_landing
	foot.until_landing = 0.0 if lands else until


## In an attack each foot stands or steps where the clip has it, seen from the aim.
## A foot that starts out somewhere else (from a run, or facing away) steps there
## first, one after the other where time allows.
func _plan_swinging_foot(side: int, delta: float) -> void:
	var foot := feet[side]
	var stands := swing.is_planted(side, phase)
	var left := swing.until_landing(side, phase) * swing.length
	var spot := _swing_spot(side)
	if foot.mode == HeroFoot.Mode.STEP:
		var share := 1.0 - exp(-LocomotionMath.LN2 * delta / 0.02)
		foot.step_yaw += wrapf(_look - foot.step_yaw, -PI, PI) * share
		foot.step_target = foot.step_target.lerp(spot, share)
		return
	var gap := LocomotionMath.flat(foot.position - spot).length()
	var turn := absf(wrapf(foot.yaw - _look, -PI, PI))
	var off := maxf(gap / settings.swing_step_distance, turn / settings.step_angle)
	var seconds := settings.swing_step_time
	if stands:
		if foot.mode == PLANTED and off < 1.0:
			return
		if feet[1 - side].is_stepping() and feet[1 - side].step_progress < 0.4:
			return
	else:
		seconds = maxf(left, 0.08)
	foot.step_yaw = _look
	foot.step_target = spot
	foot.step_to(seconds, settings.step_height * clampf(0.5 + gap * 1.5, 0.6, 1.3), _look)


## Where the clip has a foot stand now, or land next.
func _swing_spot(side: int) -> Vector3:
	var at := phase
	if not swing.is_planted(side, phase):
		at = minf(phase + swing.until_landing(side, phase), 0.9999)
	rig.sample(_spot_pose, _swing_part, _alone, at)
	var ball := rig.foot_pose(_spot_pose, side, _spot_foot).ball
	return _root + Quaternion(Vector3.UP, _look) * LocomotionMath.flat(ball)


## True on the way of a dash or a leap while the hips are still far from facing it:
## a stride taken now would push off across the way and jerk the knee.
func _is_turning_in_flight() -> bool:
	var off := wrapf(hips_yaw - LocomotionMath.yaw_of(dodge.direction), -PI, PI)
	return not dodge.has_landed() and absf(off) > settings.stance_turn_limit


## Idle: feet stay put while the chest turns, then step round one at a time.
func _plan_standing_feet(delta: float) -> void:
	_standing_time += delta
	var off_aim := absf(wrapf(_look - _stance_yaw, -PI, PI))
	if off_aim > (settings.step_angle * 0.4 if _turning else settings.turn_angle):
		_turning = true
		_stance_yaw = _look
	if feet[0].is_stepping() or feet[1].is_stepping():
		return
	# Only between steps: a foot in the air must not find its place moved.
	if _mirrored and _standing_time > settings.unmirror_delay:
		_mirrored = false
	if _standing_time < settings.settle_delay:
		return
	var tight := 0.45 if _turning else 1.0
	var worst := -1
	var worst_error := 1.0
	for side in SIDES:
		var gap := LocomotionMath.flat(feet[side].position - _home(side, _stance_yaw)).length()
		var turn := wrapf(_stance_yaw + _splay() - feet[side].yaw, -PI, PI)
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
	feet[side].step_to(seconds, height, feet[1 - side].yaw)


## Points a step at its place in the stance; share eases it over from the last aim.
func _aim_step(side: int, share := 1.0) -> void:
	var heading := _step_heading(side)
	var foot := feet[side]
	foot.step_yaw += wrapf(heading + _splay() - foot.step_yaw, -PI, PI) * share
	foot.step_target = foot.step_target.lerp(_home(side, heading) + _brace[side] + _coast, share)


## Heading of the stance for a stepping foot, but never twisted too far from the
## other foot, so a big turn takes several steps.
func _step_heading(side: int) -> float:
	var other := feet[1 - side].yaw - _splay()
	var turn := wrapf(_stance_yaw - other, -PI, PI)
	if not feet[side].is_stepping() or absf(turn) < PI * 0.5:
		_step_way[side] = signf(turn)
	elif turn * _step_way[side] < 0.0:
		# Nearly opposite: finish the step the way round it was started.
		turn += _step_way[side] * TAU
	return other + clampf(turn, -settings.widest_step_turn, settings.widest_step_turn)


## Where a standing foot belongs: its place in the idle, under the capsule. The
## mirrored stance is the same the other way round and less deep.
func _home(side: int, heading: float) -> Vector3:
	var ball := _idle_balls[side]
	if _mirrored:
		ball = _idle_balls[1 - side] * Vector3(-1.0, 0.0, 0.6)
	return _root + Quaternion(Vector3.UP, heading) * ball


## Turn of both feet in the mirrored stance: the front foot points ahead there
## and the rear one out, each with the other's angle.
func _splay() -> float:
	return 0.7 if _mirrored else 0.0


## Puts hips, spine and legs together and writes the skeleton.
func _compose(delta: float) -> void:
	_body.dip = 0.0
	_body.fall_speed = _blend.fall_speed if state == State.DODGING else INF
	if state == State.MOVING and _is_reversing():
		_body.dip = settings.pivot_dip
	elif _brake_left > 0.0:
		_brake_left -= delta
		_body.dip = settings.brake_dip * _brake_load
	_body.breathing.advance(breath, delta, _room_to_breathe(), state == State.STANDING)
	_body.pose(delta, _blend.pose, _root, hips_yaw, _twist, lean, _carry)
	for side in SIDES:
		if _body.overstretched[side]:
			# The leg is at full stretch: let go from where it really reaches.
			var reached := _to_world(_body.reached[side])
			feet[side].position = Vector3(reached.x, feet[side].position.y, reached.z)
			if state == State.STANDING:
				_step(side, settings.catch_times.y * 1.5, settings.step_height * 0.6)
			else:
				feet[side].release(_path_yaw() + _foot_lead[side])
				_skip_contact[side] = true
	_body.face(wrapf(hips_yaw - _look, -PI, PI))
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


func _to_world(local: Vector3) -> Vector3:
	return _root + Quaternion(Vector3.UP, hips_yaw) * local


func _to_local(world: Vector3) -> Vector3:
	return Quaternion(Vector3.UP, -hips_yaw) * (world - _root)
