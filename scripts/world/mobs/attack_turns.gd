class_name AttackTurns
extends RefCounted
## Makes the mobs around one target strike one after another (spec 0007, rule 6):
## two of them never begin a wind-up closer together than their gap, and whoever
## has been ready the longest goes first.
##
## The target carries it, so it lasts as long as he does. Every mob after him
## calls [method advance] each tick and [method take] on each tick it is ready.
## Heavy attackers use neither: they don't wait and make nobody wait.

const META := &"attack_turns"
## Keeps rounding from adding a tick to a gap that is a whole number of them.
const EPSILON := 0.0001

var _clock := 0.0
var _tick := -1
var _tick_length := 0.0
var _last_start := -INF
## By instance id: when each mob became ready, and when it last asked.
var _ready_since: Dictionary[int, float] = {}
var _asked_at: Dictionary[int, float] = {}


static func around(target: Node3D) -> AttackTurns:
	if not target.has_meta(META):
		target.set_meta(META, AttackTurns.new())
	return target.get_meta(META)


## Moves the clock on, once for each physics tick however many mobs call it. It
## stands still while the game is paused.
func advance(tick: int, delta: float) -> void:
	if tick == _tick:
		return
	_tick = tick
	_tick_length = delta
	_clock += delta
	for id: int in _asked_at.keys():
		if not _still_waits(id):
			_ready_since.erase(id)
			_asked_at.erase(id)


## Asks to begin a wind-up now. True takes the turn; otherwise ask again next
## tick, or lose the place in the line.
func take(id: int, gap: float) -> bool:
	if not _ready_since.has(id):
		_ready_since[id] = _clock
	_asked_at[id] = _clock
	if _clock - _last_start < gap - EPSILON:
		return false
	for other: int in _ready_since:
		if _ready_since[other] < _ready_since[id] - EPSILON:
			return false
	_ready_since.erase(id)
	_asked_at.erase(id)
	_last_start = _clock
	return true


## It asked on this tick or the last one, so it isn't dead, hurt or left behind.
func _still_waits(id: int) -> bool:
	return _clock - _asked_at[id] <= _tick_length + EPSILON
