extends RefCounted
## Headless combat harness for tests and balance checks.
##
## Steps a fight in fixed time slices without a scene: an attacker lands a hit
## of `damage_per_hit` every `attack_interval` seconds on a Health node, and
## the target regenerates between hits. Reports whether the target died, how
## long it took and how much damage it took, so combat PRs can be checked
## against Design's time-to-kill targets.


## Result of one simulated fight.
class Result:
	extends RefCounted
	## True if the target died before the time limit.
	var killed := false
	## Seconds until death, or the time limit if the target survived.
	var seconds := 0.0
	## Hits landed, including the killing blow.
	var hits := 0
	## Total damage applied (overkill on the last hit included).
	var damage_dealt := 0.0
	## Life lost overall: damage minus what regeneration gave back.
	var life_lost := 0.0


## Length of one simulation step in seconds.
var tick := 1.0 / Engine.physics_ticks_per_second
## Fights longer than this count as "never dies".
var max_seconds := 600.0


## Runs a fight against `target` and returns a Result. The first hit lands at
## time zero, then one every `attack_interval` seconds. A target that is
## already dead is left alone and reported as not killed.
func run(target: Health, damage_per_hit: float, attack_interval: float) -> Result:
	var result := Result.new()
	var start_life := target.life
	if not target.is_alive():
		return result
	var next_hit := 0.0
	var time := 0.0
	while time <= max_seconds:
		if time >= next_hit - tick * 0.5:
			target.take_damage(damage_per_hit)
			result.hits += 1
			result.damage_dealt += damage_per_hit
			next_hit += attack_interval
			if not target.is_alive():
				result.killed = true
				break
		target.regenerate(tick)
		time += tick
	result.seconds = minf(time, max_seconds)
	result.life_lost = start_life - target.life
	return result


## Closed-form time to kill with no regeneration: seconds until the hit that
## brings `life` to zero, with the first hit at time zero.
static func expected_time_to_kill(
	life: float, damage_per_hit: float, attack_interval: float
) -> float:
	var hits_needed := ceili(life / damage_per_hit)
	return (hits_needed - 1) * attack_interval
