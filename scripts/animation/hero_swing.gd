class_name HeroSwing
extends RefCounted
## One attack clip being played: how far it is, where the fist is on the haft, and
## where each foot goes. The attack's rule owns the clock and sets seconds.

const PLANTED := HeroFoot.Mode.PLANTED

var clip: ClipLibrary.Clip
## Seconds into the clip, in its own time.
var seconds := 0.0

var _rig: HeroRig
var _pose: HeroRig.Pose
var _foot := HeroRig.FootPose.new()
var _part: Array[ClipLibrary.Clip] = []
var _alone := PackedFloat32Array([1.0])


func _init(rig: HeroRig, played: ClipLibrary.Clip) -> void:
	_rig = rig
	_pose = rig.new_pose()
	clip = played
	_part = [played]


func phase() -> float:
	return clampf(seconds / clip.length, 0.0, 0.9999)


func is_over() -> bool:
	return seconds >= clip.length


## Seconds past the blow, negative before it.
func since_contact() -> float:
	return seconds - clip.contact


## Metres from the butt to the right fist, or fallback for a clip without a haft.
func grip_along(fallback: float) -> float:
	if clip.grip.is_empty():
		return fallback
	var at := clampf(seconds * 60.0, 0.0, clip.grip.size() - 1.0)
	var i := mini(int(at), clip.grip.size() - 2)
	return lerpf(clip.grip[i], clip.grip[i + 1], at - i)


func sample(pose: HeroRig.Pose) -> void:
	_rig.sample(pose, _part, _alone, phase())


## Each foot stands or steps where the clip has it, seen from the aim. A foot that
## starts out somewhere else (from a run, or facing away) steps there first, one after
## the other where time allows. root is his place on the ground, look the aim's yaw.
func plan_foot(
	side: int,
	feet: Array[HeroFoot],
	root: Vector3,
	look: float,
	settings: LocomotionSettings,
	delta: float
) -> void:
	var foot := feet[side]
	var spot := root + Quaternion(Vector3.UP, look) * _spot(side)
	if foot.mode == HeroFoot.Mode.STEP:
		var share := 1.0 - exp(-LocomotionMath.LN2 * delta / 0.02)
		foot.step_yaw += wrapf(look - foot.step_yaw, -PI, PI) * share
		foot.step_target = foot.step_target.lerp(spot, share)
		return
	var gap := LocomotionMath.flat(foot.position - spot).length()
	var turn := absf(wrapf(foot.yaw - look, -PI, PI))
	var off := maxf(gap / settings.swing_step_distance, turn / settings.step_angle)
	var time := settings.swing_step_time
	if clip.is_planted(side, phase()):
		if foot.mode == PLANTED and off < 1.0:
			return
		if feet[1 - side].is_stepping() and feet[1 - side].step_progress < 0.4:
			return
	else:
		time = maxf(clip.until_landing(side, phase()) * clip.length, 0.08)
	foot.step_yaw = look
	foot.step_target = spot
	foot.step_to(time, settings.step_height * clampf(0.5 + gap * 1.5, 0.6, 1.3), look)


## Where the clip has a foot stand now, or land next, against the aim.
func _spot(side: int) -> Vector3:
	var at := phase()
	if not clip.is_planted(side, at):
		at = minf(at + clip.until_landing(side, at), 0.9999)
	_rig.sample(_pose, _part, _alone, at)
	return LocomotionMath.flat(_rig.foot_pose(_pose, side, _foot).ball)
