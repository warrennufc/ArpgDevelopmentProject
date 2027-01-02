class_name HeroModel
extends Node3D
## The hero's body in the game. Watches its Player and puts the drawn figure
## where the player is this frame: walks, runs and turns, the class dodges, hits
## and deaths, cloth and the sounds they make. Decides no rules.
##
## The body follows the player's interpolated place by itself (top level, with
## engine interpolation off), so skeleton, eyes and planted feet share one clock.

const BODY := preload("res://assets/models/soldier/soldier.glb")
const LOCOMOTION := "res://assets/animation/hero_locomotion.glb"
const DODGES := "res://assets/animation/hero_dodges.glb"
const AXE := "res://assets/animation/hero_axe.glb"
const SPARTH := preload("res://assets/models/weapons/sparth.glb")
const SETTINGS := preload("res://data/animation/hero_locomotion.tres")
## A jump further than this between two frames is a teleport, not a run.
const TELEPORT := 3.0
## Seconds round the blow in which the blade is fast enough to leave a streak, and
## the two ends of that streak on the axe.
const TRAIL_TIME := Vector2(-0.09, 0.14)
const BLADE_TIP := Vector3(0.0, 1.7, 0.14)
const BLADE_HEEL := Vector3(0.0, 0.85, 0.0)
## Tip of the nose on the rest pose: where breath leaves.
const NOSE := Vector3(0.0, 1.68, 0.185)

## Clips are read once and shared by every hero.
static var _library: ClipLibrary

var animator := HeroAnimator.new()
var reactions := HitReactions.new()
var bridge := AnimationSoundBridge.new()
var voice := HeroVoice.new()
var company := StepCompany.new()
var light := HeroLight.new()
var held := HeldAxe.new()
var trail := BladeTrail.new()
var gear := WornGear.new()
var skeleton: Skeleton3D

var _player: Player
var _body: Node3D
var _clips := PosedClipSource.new()
var _place := Vector3.ZERO
var _nose_in_head := Vector3.ZERO
var _breath: BreathEmitter


static func library() -> ClipLibrary:
	if _library == null:
		_library = ClipLibrary.open(LOCOMOTION)
		_library.add(DODGES)
		var sounds := SoundEventTable.from_clips(
			ClipLibrary.read_json(DODGES.get_basename() + ".clips.json")
		)
		for clip: StringName in _library.clips:
			sounds.install_clip(clip, _library.clip(clip).animation)
		_hold_axe(_library)
	return _library


## Every loop and dodge carries the axe in the hold M approved. PLACEHOLDER (#11): all
## classes do, until bows and staffs are in the game.
static func _hold_axe(with: ClipLibrary) -> void:
	with.add(AXE)
	for clip: StringName in with.clips.keys():
		var kind := String(clip)
		# A clip with lags is a change laid on other poses (the breath), not a pose.
		if kind.begins_with("axe_") or not with.clip(clip).lags.is_empty():
			continue
		if kind.begins_with("run") and not kind.contains("back"):
			with.lay_over(clip, &"axe_run")
		elif with.clip(clip).native_speed > 0.0:
			with.lay_over(clip, &"axe_walk")
		else:
			with.lay_over(clip, &"axe_idle")


func _ready() -> void:
	_player = get_parent() as Player
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_body = BODY.instantiate()
	_body.position.y = SETTINGS.boot_sole
	add_child(_body)
	PainterlyLook.apply(_body)
	add_child(light)
	skeleton = _body.find_children("*", "Skeleton3D", true, false)[0]
	# Hits first, so skin folds and cloth swings with them.
	skeleton.add_child(reactions)
	# Both hands stay on the haft, so a hit moves the arms with the chest only.
	reactions.hold_arms = true
	skeleton.add_child(held)
	skeleton.add_child(JointHelpers.new())
	skeleton.add_child(ClothRig.new())
	skeleton.add_child(gear)
	gear.changed.connect(_on_gear_changed)
	animator.settings = SETTINGS
	add_child(animator)
	bridge.source = _clips
	bridge.skeleton = skeleton
	bridge.weapon = &"sparth"
	bridge.mover = _player
	add_child(bridge)
	voice.bridge = bridge
	add_child(voice)
	voice.cried.connect(_on_cried)
	company.bridge = bridge
	add_child(company)
	animator.foot_planted.connect(_on_foot_planted)
	reactions.marker_reached.connect(_on_marker)
	animator.setup(skeleton, library(), _player.global_position, _player.rotation.y)
	var axe := SPARTH.instantiate() as Node3D
	held.setup(animator, axe, ClipLibrary.read_json(AXE.get_basename() + ".clips.json")["axe"])
	PainterlyLook.apply(axe)
	light.setup(_body)
	add_child(trail)
	held.modification_processed.connect(_follow_blade)
	_follow_nose()
	snap()


## Puts the body on the player at once, standing, with nothing left of before.
func snap() -> void:
	reactions.revive()
	voice.hush()
	trail.clear()
	if _breath != null:
		_breath.cycle.rest()
	light.snap()
	_place = _player.global_position
	animator.reset(_place, _player.rotation.y)
	_set_place(Transform3D(_player.global_basis, _place))


func _process(delta: float) -> void:
	var at := _player.global_transform
	if _player.is_physics_interpolated_and_enabled():
		at = _player.get_global_transform_interpolated()
	show_at(at, delta, Engine.get_physics_interpolation_fraction())


## Draws one frame: the body where the player is drawn, [param fraction] of the way
## from the last tick to the next.
func show_at(at: Transform3D, delta: float, fraction: float) -> void:
	var step := delta
	var dodging := animator.state == HeroAnimator.State.DODGING
	if dodging and _player.dodge.is_running():
		# The drawn dodge follows the rule's ticks, so body and place agree.
		step = maxf(_player.dodge.drawn_seconds(fraction) - animator.dodge.seconds, 0.0)
		if step <= 0.0:
			# Drawn on the very tick of the press: the pose can't move on yet, so
			# the body keeps its place too. Turning one without the other throws
			# the whole figure aside for a frame (#319).
			return
	elif not dodging and at.origin.distance_to(_place) > TELEPORT:
		light.snap()
		animator.reset(at.origin, at.basis.get_euler().y)
	_place = at.origin
	_time_swing(delta)
	animator.advance(
		step,
		at.origin,
		at.basis.get_euler().y,
		_player.velocity,
		_player.wish_velocity,
		_player.control_scheme == Player.ControlScheme.WASD_MOUSE_AIM
	)
	_body.visible = not animator.is_hidden()
	light.held = reactions.is_full_body()
	_set_place(at)
	if _breath != null:
		_breath.cycle.held = animator.is_hidden() or _player.vitals.is_down()
		var head := skeleton.global_transform * skeleton.get_bone_global_pose(_head())
		var forward := head.basis.z.normalized()
		_breath.global_transform = Transform3D(Basis.looking_at(forward), head * _nose_in_head)


## Call before a dodge, with the way to the cursor. A dodge away from where he looks goes
## backward, and a stagger has kept him looking the old way while the cursor moved on (#493):
## without this he would leap at the cursor back first. The animator has no call for it yet.
func look_up_from_stagger(aim: Vector3) -> void:
	if reactions.holds_facing():
		animator._look = wrapf(LocomotionMath.yaw_of(aim), -PI, PI)


## Starts the drawn dodge. The path it returns is what the rules count along.
func play_dodge(data: DodgeData, direction: Vector3) -> HeroDodge:
	reactions.cancel_stagger()
	var path := animator.play_dodge(data.kind, direction, data.distance)
	if path != null:
		exert(data.exertion)
	return path


## Tires the hero by a share of being fully spent. Shown in the breath only.
func exert(amount: float) -> void:
	if _breath != null:
		_breath.add_exertion(amount)


## Starts the drawn swing. From here it follows the attack's own clock.
func play_swing(clip: StringName, aim: Vector3) -> void:
	reactions.cancel_stagger()
	animator.play_swing(clip, LocomotionMath.yaw_of(aim))


## The blow falls on the rule's contact tick, whatever the wind-up is tuned to; after
## the attack is over the clip plays out, unless he runs off.
func _time_swing(delta: float) -> void:
	if animator.state != HeroAnimator.State.SWINGING:
		return
	if _player.attack.swing.is_busy():
		var due := _player.attack.drawn_seconds(Engine.get_physics_interpolation_fraction())
		animator.swing.seconds = _player.attack.clip_seconds(due, animator.swing.clip)
	elif _player.wish_velocity != Vector3.ZERO:
		animator.end_swing()
	else:
		animator.swing.seconds += delta


## Draws the streak behind the blade in the fast part of a swing.
func _follow_blade() -> void:
	var cuts := 0.0
	if animator.state == HeroAnimator.State.SWINGING:
		var from_blow := animator.swing.since_contact()
		cuts = smoothstep(TRAIL_TIME.x, TRAIL_TIME.x * 0.4, from_blow)
		cuts *= smoothstep(TRAIL_TIME.y, TRAIL_TIME.y * 0.3, from_blow)
	var at := held.axe.global_transform
	trail.follow(get_process_delta_time(), cuts, at * BLADE_TIP, at * BLADE_HEEL)


## Tells the sounds which moment of a dodge or swing this tick is at.
func show_clip(clip: StringName, animation: Animation, seconds: float) -> void:
	_clips.show_clip(clip, animation, seconds)


## The dodge's sounds for one tick, seconds after the press.
func sound_dodge(seconds: float) -> void:
	var start := 0.0
	for clip in _player.dodge.clips:
		if seconds < start + clip.length:
			show_clip(clip.name, clip.animation, seconds - start)
			return
		start += clip.length


func _set_place(at: Transform3D) -> void:
	# Bodies face +Z and the player faces -Z. The bridge sits here too, and
	# reads its walking speed from how this node moves.
	global_transform = Transform3D(at.basis.orthonormalized().rotated(Vector3.UP, PI), at.origin)


func _head() -> int:
	return skeleton.find_bone("Head")


## Moves the breath from its fixed point at mouth height onto the real head.
func _follow_nose() -> void:
	_breath = _player.get_node_or_null(^"BreathEmitter") as BreathEmitter
	if _breath != null:
		_breath.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		animator.breath = _breath.cycle
	_nose_in_head = skeleton.get_bone_global_rest(_head()).affine_inverse() * NOSE


## He has one mouth, so a cry is his out-breath: the cloud leaves with it.
func _on_cried(_what: StringName) -> void:
	if _breath != null:
		_breath.cycle.breathe_out()


func _on_gear_changed() -> void:
	var in_mail := gear.is_wearing(WornGear.Slot.CHEST)
	light.lift_per_strength = HeroLight.LIFT_IN_MAIL if in_mail else HeroLight.LIFT_IN_RAGS
	light.dark_parts_above = HeroLight.OFF if in_mail else HeroLight.DARK_PARTS_IN_RAGS
	light.find_surfaces()


func _on_foot_planted(side: int, at: Vector3) -> void:
	if not reactions.is_full_body():
		bridge.on_foot_planted(side, at)


func _on_marker(marker: StringName) -> void:
	# A stagger's catch-steps and a body's fall bring their own sounds.
	if marker == &"foot:l" or marker == &"foot:r":
		bridge.on_foot_planted(1 if marker == &"foot:r" else 0, _place, true)
	elif marker == &"effort":
		voice.cry(reactions.current_kind())
	elif marker == &"body:fall":
		bridge.on_body_fell(_place)
