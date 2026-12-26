class_name BreathCycle
extends RefCounted
## The hero's breathing clock: how fast they breathe, and when they breathe out.
##
## One clock for everything that breathes: the breath puffs read it now, and a
## mocap breathing layer on the chest can read the same [member phase] later, so
## the cloud always leaves on the out-breath. Pure logic, no nodes, so it is
## unit tested.
##
## Exertion (0 rest .. 1 spent) climbs while the hero runs or fights and falls
## off slowly afterwards, like real breathing that keeps going after a sprint.
## References: resting adults breathe about 12-16 times a minute and out through
## the nose; hard effort pushes 40+ a minute and switches to the mouth; the
## out-breath is a little longer than the in-breath at rest.

## Emitted on the first frame of every out-breath. [param through_mouth] says
## which way it leaves; [param depth] (0..1) is how big the breath is.
signal exhale_started(through_mouth: bool, depth: float)

## Breaths a minute fully rested.
var rest_rate_bpm := 14.0
## Breaths a minute fully spent.
var spent_rate_bpm := 42.0
## Seconds for exertion to climb most of the way to a harder effort.
var rise_time := 2.5
## Seconds for exertion to settle most of the way back down. Longer than
## [member rise_time], so breathing stays fast for a while after a run.
var recover_time := 7.0
## Exertion above which the hero breathes out through the mouth.
var mouth_above := 0.45
## Exertion below which a mouth-breathing hero goes back to the nose.
var nose_below := 0.32

## 0 rested .. 1 spent.
var exertion := 0.0
## Where in the current breath we are: 0..[method exhale_start] is the in-breath,
## the rest up to 1 is the out-breath.
var phase := 0.0
## True while breathing through the mouth (exertion high), else the nose.
var through_mouth := false

var _was_exhaling := false


## Advances the clock. [param effort] (0..1) is how hard the hero is working
## right now: the exertion eases toward it.
func step(delta: float, effort: float) -> void:
	if delta <= 0.0:
		return
	var target := clampf(effort, 0.0, 1.0)
	var time_constant := rise_time if target > exertion else recover_time
	exertion = lerpf(exertion, target, 1.0 - exp(-delta / time_constant))
	if through_mouth and exertion < nose_below:
		through_mouth = false
	elif not through_mouth and exertion > mouth_above:
		through_mouth = true
	phase += delta * rate_bpm() / 60.0
	if phase >= 1.0:
		phase = fmod(phase, 1.0)
		_was_exhaling = false
	var exhaling := is_exhaling()
	if exhaling and not _was_exhaling:
		exhale_started.emit(through_mouth, depth())
	_was_exhaling = exhaling


## Adds a burst of effort on top of the current exertion, e.g. a heavy swing
## (0.05-0.1) or a dodge (0.08). Capped at 1.
func add_burst(amount: float) -> void:
	exertion = clampf(exertion + maxf(amount, 0.0), 0.0, 1.0)


## Breaths a minute at the current exertion.
func rate_bpm() -> float:
	return lerpf(rest_rate_bpm, spent_rate_bpm, exertion)


## Seconds per breath at the current exertion.
func period() -> float:
	return 60.0 / rate_bpm()


## Phase where the out-breath begins. At rest the out-breath is 58% of the
## breath; hard breathing evens out to 50/50.
func exhale_start() -> float:
	return lerpf(0.42, 0.5, exertion)


func is_exhaling() -> bool:
	return phase >= exhale_start()


## How big a breath is (0..1): shallow at rest, deep when spent.
func depth() -> float:
	return lerpf(0.55, 1.0, exertion)


## Strength of the out-flow this frame, 0..1: rises fast at the start of the
## out-breath and tails off, like air pushed out and then let go.
func exhale_flow() -> float:
	if not is_exhaling():
		return 0.0
	var t := (phase - exhale_start()) / (1.0 - exhale_start())
	return sin(PI * pow(t, 0.6)) * depth()


## Chest fill, 0 (empty) .. 1 (full). For a breathing animation layer to follow.
func chest_fill() -> float:
	var start := exhale_start()
	if phase < start:
		return smoothstep(0.0, 1.0, phase / start) * depth()
	return (1.0 - smoothstep(0.0, 1.0, (phase - start) / (1.0 - start))) * depth()
