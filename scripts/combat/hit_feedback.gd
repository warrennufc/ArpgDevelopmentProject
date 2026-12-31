class_name HitFeedback
extends Node
## Shows every blow the hero lands or takes, from Design's table (spec 0008): the
## white flash, the spray, the damage number and one kick of the camera, and for his
## own hurt a red screen edge ([HurtFlash]) and a little blood.
##
## Hits only report themselves here. The flash and the number start at once, and
## the rest at the end of the same tick, when it is known how many were struck:
## the nearest few spray in full and the camera moves once for the whole blow.
## Only the picture: nothing here changes a fight, and nothing waits (hit-stop is
## 0 ms). The sound still starts in [PlayerAttack].

## After the hero and the mobs, so a tick's hits are all in.
const LATE := 900

var kick := CameraKick.new()
var spray := HitSpray.new()
var numbers := DamageNumbers.new()
var edge := HurtFlash.new()

var _hits: Array[Dictionary] = []
## Blows the hero took on this tick.
var _taken: Array[Dictionary] = []

@onready var _player := get_parent() as Player


func _init() -> void:
	process_physics_priority = LATE
	for part: Node in [kick, spray, numbers, edge]:
		add_child(part)


func _ready() -> void:
	(get_node(^"../Attack") as PlayerAttack).hit_landed.connect(show_hit)
	(get_node(^"../Vitals") as PlayerVitals).struck.connect(show_hurt)


func show_hit(event: Dictionary) -> void:
	var target := event["target"] as Node3D
	var row := HitTable.weight(event["weight"])
	if not event["kill"]:
		# A death is its own answer (rule 5).
		BodyFlash.on(target, flash_on(target, row["flash"]), row["flash_seconds"])
	var crit: bool = event.get("crit", false)
	numbers.put(event["position"], event["damage"], crit)
	(
		_hits
		. append(
			{
				"at": event["position"],
				"ground": target.global_position,
				"radius": target.get(&"hit_radius"),
				"from": event["from"],
				"way": event["way"],
				"made_of": target.get(&"made_of"),
				"pieces": row["particles"] + (HitTable.crit()["extra_particles"] if crit else 0.0),
				"dust": row["dust"],
				"kick":
				HitTable.crit()["kick_px_if_heavy"] if crit and row["kick_px"] else row["kick_px"],
				"kick_seconds": row["kick_seconds"],
			}
		)
	)


## A blow got through to the hero: small, big or killed. He gets no number.
func show_hurt(kind: StringName, from: Vector3) -> void:
	var row := HitTable.hero_hit(kind)
	edge.hit(row)
	(
		_taken
		. append(
			{
				"at": _player.global_position + Vector3.UP,
				"ground": _player.global_position,
				"radius": MeleeAim.radius_of(_player),
				"from": from,
				"way": MeleeChaser.knockback_offset(from, _player.global_position, 1.0),
				"made_of": &"person",
				"pieces": row["blood"],
				"dust": 0.0,
				"kick": row["kick_px"],
				"kick_seconds": row["kick_seconds"],
			}
		)
	)


## How white a struck body turns. The player has to see the attack that is coming, so
## a body in its wind-up never turns so white that its pose is lost.
static func flash_on(target: Node3D, strength: float) -> float:
	var brain := target.get(&"brain") as ChaserBrain
	if brain == null or brain.state != ChaserBrain.State.WINDUP:
		return strength
	return minf(strength, HitTable.limit(&"flash_in_windup_max"))


func _physics_process(_delta: float) -> void:
	if _hits.is_empty() and _taken.is_empty():
		return
	var hits := _hits
	var taken := _taken
	_hits = []
	_taken = []
	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _gap(a) < _gap(b))
	var pieces := func(hit: Dictionary) -> float: return hit["pieces"] + hit["dust"]
	# His own blood is no enemy's spray: it comes in full and takes nobody's place.
	var blood := 0.0
	for hit in taken:
		blood += hit["pieces"]
	var shares := spray_shares(hits.map(pieces), blood)
	for i in taken.size():
		hits.append(taken[i])
		shares.append(1.0)
	var hardest := hits[0]
	for i in hits.size():
		var hit := hits[i]
		if hit["pieces"] + hit["dust"] > 0.0:
			# An empty burst would keep the spray's clock from starting again.
			spray.burst(hit, shares[i])
		if hit["kick"] > hardest["kick"]:
			hardest = hit
	kick.push(hardest["way"], hardest["kick"], hardest["kick_seconds"])


## The share of its pieces each hit of one tick may start, nearest first (rule 6).
## taken is how many others the tick starts.
static func spray_shares(pieces: Array, taken := 0.0) -> Array[float]:
	var shares: Array[float] = []
	var total := 0.0
	for i in pieces.size():
		var full := i < int(HitTable.limit(&"full_bursts_per_tick"))
		shares.append(1.0 if full else HitTable.limit(&"rest_particle_share"))
		total += pieces[i] * shares[i]
	var thin := minf((HitTable.limit(&"particles_max") - taken) / maxf(total, 1.0), 1.0)
	for i in shares.size():
		shares[i] *= thin
	return shares


static func _gap(hit: Dictionary) -> float:
	return (hit["from"] as Vector3).distance_squared_to(hit["ground"])
