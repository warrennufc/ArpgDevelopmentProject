class_name StrideHandover
extends RefCounted
## Lets a new [HeroAnimator] go on where another one is, for a hero whose body is changed in
## play: in the same step of his run, or at the same moment of his dodge or blow, with his
## feet on the ground they stood on. It runs the new one up to that moment unseen and unheard.

## Half a second: long enough for hips, feet and choice of loops to come to rest.
const TICKS := 30
const TICK := 1.0 / 60.0


## The hero as the old animator last saw him.
class Moment:
	var place := Vector3.ZERO
	## The player's rotation.y.
	var facing := 0.0
	var velocity := Vector3.ZERO
	var wish := Vector3.ZERO
	var aims := true


## Call after the new animator's setup().
static func pass_on(from: HeroAnimator, to: HeroAnimator, at: Moment) -> void:
	to.set_block_signals(true)
	match from.state:
		HeroAnimator.State.MOVING:
			_run_up(from, to, at)
		HeroAnimator.State.DODGING:
			_dodge_up(from, to, at)
		HeroAnimator.State.SWINGING:
			_swing_up(from, to, at)
		HeroAnimator.State.STANDING:
			_stand(from, to, at)
	to.set_block_signals(false)


## On the same legs: his hips may still be turned away from where he looks.
static func _stand(from: HeroAnimator, to: HeroAnimator, at: Moment) -> void:
	to.reset(at.place, from.hips_yaw - PI)
	for i in TICKS:
		to.advance(TICK, at.place, at.facing, Vector3.ZERO, Vector3.ZERO, at.aims)
	to.phase = from.phase


static func _run_up(from: HeroAnimator, to: HeroAnimator, at: Moment) -> void:
	to.reset(at.place - at.velocity * TICK * TICKS, at.facing)
	var step := 0.0
	for left in range(TICKS - 1, -1, -1):
		var before := to.phase
		if left < TICKS - 2:  # the first tick sets off and finds a step of its own
			before = fposmod(from.phase - step * (left + 1), 1.0)
			to.phase = before
		var place := at.place - at.velocity * TICK * left
		to.advance(TICK, place, at.facing, at.velocity, at.wish, at.aims)
		step = fposmod(to.phase - before, 1.0)


static func _dodge_up(from: HeroAnimator, to: HeroAnimator, at: Moment) -> void:
	var old := from.dodge
	var start := at.place - old.direction * old.travel(old.seconds)
	to.reset(start, at.facing)
	to.advance(TICK, start, at.facing, Vector3.ZERO, Vector3.ZERO, at.aims)
	# He is turned the way he goes by now, so the press would read as a dodge forward.
	var dodge := to.play_dodge(old.kind, old.direction, old.distance)
	var ticks := ceili(old.seconds / TICK)
	for i in ticks:
		var seconds := old.seconds * (i + 1) / ticks
		var place := start + old.direction * dodge.travel(seconds)
		to.advance(old.seconds / ticks, place, at.facing, Vector3.ZERO, Vector3.ZERO, at.aims)


static func _swing_up(from: HeroAnimator, to: HeroAnimator, at: Moment) -> void:
	var old := from.swing
	to.reset(at.place, at.facing)
	to.play_swing(old.clip.name, old.yaw)
	var ticks := ceili(old.seconds / TICK)
	for i in ticks:
		to.swing.seconds = old.seconds * (i + 1) / ticks
		to.advance(old.seconds / ticks, at.place, at.facing, Vector3.ZERO, Vector3.ZERO, at.aims)
