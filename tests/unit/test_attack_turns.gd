extends "res://tests/test_case.gd"
## The line in which mobs around one hero strike (spec 0007, rule 6). The main order is in
## test_chaser_pack.gd; these are its edges.

const TICK_RATES: Array[int] = [60, 120]
const GAP := 0.15

var turns: AttackTurns
var tick := 0


func before_each() -> void:
	turns = AttackTurns.new()


## Moves on one tick, in which these mobs ask in this order. Returns who may begin.
func _ask(ids: Array, hz := 120) -> Array:
	tick += 1
	turns.advance(tick, 1.0 / hz)
	return ids.filter(func(id: int) -> bool: return turns.take(id, GAP))


## Exactly the gap, never a tick more or less, also after a long time.
func test_a_pack_begins_one_gap_apart_and_in_the_order_it_was_ready() -> void:
	for hz in TICK_RATES:
		before_each()
		for i in 5000:
			_ask([], hz)
		var begun := []
		for i in 130:
			# Each is ready one tick after the last, and the newest asks first.
			var ready := range(mini(i, 6), -1, -1)
			for done: Array in begun:
				ready.erase(done[1])
			for id: int in _ask(ready, hz):
				begun.append([i, id])
		var wanted := range(7).map(func(id: int) -> Array: return [id * roundi(GAP * hz), id])
		assert_eq(begun, wanted, "%d Hz" % hz)


func test_a_mob_that_has_struck_waits_behind_the_others() -> void:
	_ask([1])
	var begun := []
	# 1 wants to strike again at once, but 2 asks first on the tick both are ready.
	for i in 60:
		begun.append_array(_ask([2, 1]))
	assert_eq(begun, [2, 1, 2])
