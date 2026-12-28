class_name BreathLayer
extends RefCounted
## Lays the hero's breathing on top of any pose, in time with his [BreathCycle]:
## the chest and shoulders rise while the clock breathes in, and sink as the breath
## you see and hear leaves. The motion is one captured breath, the clip "breath"
## (tools/animation/split_breath.py); this only says when, and how deep. Without a
## clock he does not breathe.

const CLIP := &"breath"
## A clock that is moved by more of a breath than this in one tick was set, not run:
## a cry pushes the air out at once.
const JUMP := 0.04

## How deep he breathes now: 1 is as captured.
var size := 0.0

var _clip: ClipLibrary.Clip
var _settings: LocomotionSettings
var _bones := PackedInt32Array()
var _tracks := PackedInt32Array()
var _hips_track := -1
## How much later than the lungs each of them is full, as a share of the clip.
var _lags := PackedFloat32Array()
## Share of the breath that lifts the hips: all of it standing, none on the move.
var _hips_share := 0.0
var _last_phase := 0.0
## Turn of every bone and, last, move of the hips.
var _shown := PackedVector3Array()
## What is left of the change to a clock that was set, and its speed.
var _offsets := PackedVector3Array()
var _speeds := PackedVector3Array()


func _init(rig: HeroRig, library: ClipLibrary, settings: LocomotionSettings) -> void:
	_settings = settings
	_clip = library.clip(CLIP)
	if _clip == null:
		return
	# Only the bones the json names: Godot's import gives every other bone a track that
	# holds its rest pose, which is no change to lay on top.
	for i in rig.names.size():
		if _clip.lags.has(rig.names[i]):
			_bones.append(i)
			_tracks.append(_clip.tracks[rig.names[i]])
			_lags.append(_clip.lags[rig.names[i]])
	_hips_track = _clip.tracks.get("Hips:position", -1)
	_lags.append(_clip.lags.get("Hips:position", 0.0))
	_shown.resize(_bones.size() + 1)
	_offsets.resize(_bones.size() + 1)
	_speeds.resize(_bones.size() + 1)


## Breathing as the clock says, with no change left to fade.
func reset(clock: BreathCycle) -> void:
	size = _wanted_size(clock, 1.0) if clock != null else 0.0
	_hips_share = 1.0
	_offsets.fill(Vector3.ZERO)
	_speeds.fill(Vector3.ZERO)
	if clock != null:
		_last_phase = clock.phase


## Breathes on by one tick. share is how much of the breath this kind of movement
## leaves room for.
func advance(clock: BreathCycle, delta: float, share: float, standing: bool) -> void:
	if _clip == null or clock == null:
		return
	var halflife := _settings.breath_size_halflife
	size = LocomotionMath.damp(size, _wanted_size(clock, share), halflife, delta)
	_hips_share = LocomotionMath.damp(_hips_share, 1.0 if standing else 0.0, halflife, delta)
	var ran := delta * clock.rate_bpm() / 60.0
	var was_set := absf(wrapf(clock.phase - _last_phase, -0.5, 0.5)) > JUMP + ran
	_last_phase = clock.phase
	var at := fill_phase(clock.phase, clock.exhale_start())
	# The shoulders lead the chest by a time, not by a share of the breath: in a slow
	# one the clip's own lead would last a second.
	var early := 1.0 - minf(_clip.length / clock.period(), 1.0)
	for i in _shown.size():
		var change := _sample(i, fposmod(at + _lags[i] * early, 1.0) * _clip.length) * size
		if was_set:
			# From where he is, at rest: the new breath starts from there.
			_offsets[i] = _shown[i] - change
			_speeds[i] = Vector3.ZERO
		else:
			var left := LocomotionMath.spring_decay(
				_offsets[i], _speeds[i], _settings.breath_jump_halflife, delta
			)
			_offsets[i] = left[0]
			_speeds[i] = left[1]
		_shown[i] = change + _offsets[i]


## Lays the breath of this tick on a pose, before its legs are bent to the ground.
func apply(pose: HeroRig.Pose) -> void:
	for i in _bones.size():
		var bone := _bones[i]
		pose.rotations[bone] = (
			LocomotionMath.from_rotation_vector(_shown[i]) * pose.rotations[bone]
		)
	if not _shown.is_empty():
		pose.hips += _shown[-1] * _hips_share


## Where in the clip a moment of the clock is, 0 to 1. The clip is empty at 0 and
## full half way; the clock breathes out for longer than it breathes in.
static func fill_phase(phase: float, exhale_start: float) -> float:
	if phase < exhale_start:
		return 0.5 * phase / exhale_start
	return 0.5 + 0.5 * (phase - exhale_start) / (1.0 - exhale_start)


func _wanted_size(clock: BreathCycle, share: float) -> float:
	return share * lerpf(_settings.breath_rested, _settings.breath_spent, clock.exertion)


func _sample(i: int, time: float) -> Vector3:
	if i < _bones.size():
		return LocomotionMath.rotation_vector(
			_clip.animation.rotation_track_interpolate(_tracks[i], time)
		)
	if _hips_track < 0:
		return Vector3.ZERO
	return _clip.animation.position_track_interpolate(_hips_track, time)
