class_name HitFeedback
extends Node
## Shows every blow the hero lands, from Design's table (spec 0008): the white
## flash, the spray, the damage number and one kick of the camera.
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

var _hits: Array[Dictionary] = []


func _ready() -> void:
	process_physics_priority = LATE
	for part: Node in [kick, spray, numbers]:
		add_child(part)
	(get_node(^"../Attack") as PlayerAttack).hit_landed.connect(show_hit)


func show_hit(event: Dictionary) -> void:
	var target := event["target"] as Node3D
	var row := HitTable.weight(event["weight"])
	if not event["kill"]:
		# A death is its own answer (rule 5).
		BodyFlash.on(target, row["flash"], row["flash_seconds"])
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


func _physics_process(_delta: float) -> void:
	if _hits.is_empty():
		return
	var hits := _hits
	_hits = []
	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _gap(a) < _gap(b))
	var shares := spray_shares(
		hits.map(func(hit: Dictionary) -> float: return hit["pieces"] + hit["dust"])
	)
	var hardest := hits[0]
	for i in hits.size():
		var hit := hits[i]
		spray.burst(hit, shares[i])
		if hit["kick"] > hardest["kick"]:
			hardest = hit
	kick.push(hardest["way"], hardest["kick"], hardest["kick_seconds"])


## The share of its pieces each hit of one tick may start, nearest first (rule 6).
static func spray_shares(pieces: Array) -> Array[float]:
	var shares: Array[float] = []
	var total := 0.0
	for i in pieces.size():
		var full := i < int(HitTable.limit(&"full_bursts_per_tick"))
		shares.append(1.0 if full else HitTable.limit(&"rest_particle_share"))
		total += pieces[i] * shares[i]
	var thin := minf(HitTable.limit(&"particles_max") / maxf(total, 1.0), 1.0)
	for i in shares.size():
		shares[i] *= thin
	return shares


static func _gap(hit: Dictionary) -> float:
	return (hit["from"] as Vector3).distance_squared_to(hit["ground"])
