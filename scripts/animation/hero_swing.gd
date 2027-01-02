class_name HeroSwing
extends HeroSkill
## One attack clip being played: how far it is, where the fist is on the haft, and
## where each foot goes. The attack's rule owns the clock and sets seconds.

const PLANTED := HeroFoot.Mode.PLANTED

## Seconds into the clip, in its own time.
var seconds := 0.0
## Where his body faces: the aim of the blow, and after it slowly to the cursor.
var yaw := 0.0

var _rig: HeroRig
var _pose: HeroRig.Pose
var _foot := HeroRig.FootPose.new()
var _part: Array[ClipLibrary.Clip] = []
var _alone := PackedFloat32Array([1.0])


func _init(rig: HeroRig, played: ClipLibrary.Clip, aim: float) -> void:
	_rig = rig
	_pose = rig.new_pose()
	clip = played
	yaw = aim
	_part = [played]


func phase() -> float:
	return clampf(seconds / clip.length, 0.0, 0.9999)


func is_over() -> bool:
	return seconds >= clip.length


## Seconds past the blow, negative before it.
func since_contact() -> float:
	return seconds - clip.contact


## The clip turns pelvis and chest by itself, from the aim.
func aim_hips(hips: HeroHips, delta: float) -> void:
	turn_to(hips.look, hips.settings, delta)
	hips.goal = yaw
	hips.halflife = hips.settings.swing_turn_halflife
	hips.fastest = hips.settings.swing_turn_speed


## Keeps him on the aim until the axe has lost its speed, whatever the cursor does, so it
## never sweeps through enemies the blow did not strike. Then he turns at a calm pace.
func turn_to(look: float, settings: LocomotionSettings, delta: float) -> void:
	var free := since_contact() - settings.swing_aim_hold
	var speed := settings.swing_recover_turn_speed * smoothstep(0.0, 0.15, free)
	yaw = rotate_toward(yaw, look, speed * delta)


## Metres from the butt to the right fist, or fallback for a clip without a haft.
func grip_along(fallback: float) -> float:
	if clip.grip.is_empty():
		return fallback
	var at := clampf(seconds * 60.0, 0.0, clip.grip.size() - 1.0)
	var i := mini(int(at), clip.grip.size() - 2)
	return lerpf(clip.grip[i], clip.grip[i + 1], at - i)


## Each foot stands or steps where the clip has it, seen from the aim. A foot that
## starts out somewhere else (from a run, or facing away) steps there first, one after
## the other where time allows. root is his place on the ground.
func plan_foot(
	side: int, feet: Array[HeroFoot], root: Vector3, settings: LocomotionSettings, delta: float
) -> void:
	var foot := feet[side]
	var spot := root + Quaternion(Vector3.UP, yaw) * _spot(side)
	if foot.mode == HeroFoot.Mode.STEP:
		var share := 1.0 - exp(-LocomotionMath.LN2 * delta / 0.02)
		foot.step_yaw += wrapf(yaw - foot.step_yaw, -PI, PI) * share
		foot.step_target = foot.step_target.lerp(spot, share)
		return
	var gap := LocomotionMath.flat(foot.position - spot).length()
	var turn := absf(wrapf(foot.yaw - yaw, -PI, PI))
	var off := maxf(gap / settings.swing_step_distance, turn / settings.step_angle)
	var time := settings.swing_step_time
	if clip.is_planted(side, phase()):
		if foot.mode == PLANTED and off < 1.0:
			return
		if feet[1 - side].is_stepping() and feet[1 - side].step_progress < 0.4:
			return
	else:
		time = maxf(clip.until_landing(side, phase()) * clip.length, 0.08)
	foot.step_yaw = yaw
	foot.step_target = spot
	foot.step_to(time, settings.step_height * clampf(0.5 + gap * 1.5, 0.6, 1.3), yaw)


## Where the clip has a foot stand now, or land next, against the aim.
func _spot(side: int) -> Vector3:
	var at := phase()
	if not clip.is_planted(side, at):
		at = minf(at + clip.until_landing(side, at), 0.9999)
	_rig.sample(_pose, _part, _alone, at)
	return LocomotionMath.flat(_rig.foot_pose(_pose, side, _foot).ball)
