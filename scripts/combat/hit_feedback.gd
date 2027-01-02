class_name HitFeedback
extends Node
## Shows every blow the hero lands or takes, from Design's table (spec 0008): the
## white flash, the flash of the blow itself ([HitImpact]), the spray, the damage number
## and one kick of the camera, and for his own hurt a red screen edge ([HurtFlash]) and
## a little blood.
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
var impact := HitImpact.new()
var numbers := DamageNumbers.new()
var edge := HurtFlash.new()

var _hits: Array[Dictionary] = []
## Blows the hero took on this tick.
var _taken: Array[Dictionary] = []

@onready var _player := get_parent() as Player


func _init() -> void:
	process_physics_priority = LATE
	for part: Node in [kick, spray, impact, numbers, edge]:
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
	var bursts: bool = event["kill"] and is_overkill(target, event["damage"])
	if bursts and target.has_method(&"burst"):
		target.call(&"burst")
	elif event["kill"] and target.has_signal(&"body_landed"):
		target.connect(&"body_landed", _show_landing.bind(target), CONNECT_ONE_SHOT)
	var pieces: float = row["particles"]
	pieces += HitTable.crit()["extra_particles"] if crit else 0.0
	if event["kill"]:
		pieces += HitTable.event(&"overkill" if bursts else &"kill")["particles"]
	var long: float = row["impact_m"] * (HitTable.crit()["impact_multiplier"] if crit else 1.0)
	if long > 0.0 and _hides_a_warning(target, long):
		long *= HitTable.block(&"impact")["windup_share"]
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
				"pieces": pieces,
				"larger": HitTable.block(&"spray")["burst_size"] if bursts else 1.0,
				"faster": HitTable.block(&"spray")["burst_speed"] if bursts else 1.0,
				"impact": long,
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
				# He stays in sight behind his own blood.
				"larger": HitTable.block(&"spray")["hero_share"],
				"faster": HitTable.block(&"spray")["hero_share"],
				"dust": 0.0,
				"kick": row["kick_px"],
				"kick_seconds": row["kick_seconds"],
			}
		)
	)


## The killing blow alone is over half of all its life, and it is made of what
## comes apart (rule 9).
static func is_overkill(target: Node3D, damage: float) -> bool:
	var health := target.get_node_or_null(^"Health") as Health
	if health == null or not HitTable.material(target.get(&"made_of"))["bursts"]:
		return false
	return damage > health.max_life * HitTable.block(&"overkill")["life_share"]


## A thrown body hits the ground: dust along where it lies.
func _show_landing(body: MeleeChaser) -> void:
	var death := HitTable.death(MeleeChaser.DEATH)
	var way := body.lies_along()
	(
		_hits
		. append(
			{
				"at": body.global_position,
				"ground": body.global_position,
				"lies": way * BodyFall.LENGTH,
				"radius": 0.0,
				"from": _player.global_position,
				"way": way,
				"made_of": body.get(&"made_of"),
				"pieces": 0.0,
				"dust": death["land_dust"],
				"kick": 0.0,
				"kick_seconds": 0.0,
			}
		)
	)


## How white a struck body turns. The player has to see the attack that is coming, so
## a body in its wind-up never turns so white that its pose is lost.
static func flash_on(target: Node3D, strength: float) -> float:
	if not _is_winding_up(target):
		return strength
	return minf(strength, HitTable.limit(&"flash_in_windup_max"))


## A flash this long would reach an enemy whose blow is coming: the one it is on, or one
## beside it.
static func _hides_a_warning(target: Node3D, metres: float) -> bool:
	if _is_winding_up(target):
		return true
	for mob: Node3D in target.get_tree().get_nodes_in_group(MobCrowd.GROUP):
		var far := MeleeChaser.planar_distance(mob.global_position, target.global_position)
		if far < metres and _is_winding_up(mob):
			return true
	return false


static func _is_winding_up(target: Node3D) -> bool:
	var brain := target.get(&"brain") as ChaserBrain
	return brain != null and brain.state == ChaserBrain.State.WINDUP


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
	var flashes := 0
	var hardest := hits[0]
	for i in hits.size():
		var hit := hits[i]
		if hit["pieces"] + hit["dust"] > 0.0:
			# An empty burst would keep the spray's clock from starting again.
			spray.burst(hit, shares[i])
		if hit.get("impact", 0.0) > 0.0:
			# On the side that was struck. One blow through a crowd is one big flash and some
			# smaller ones: as many big ones would hide the fight.
			var away := MeleeChaser.knockback_offset(hit["from"], hit["at"], 1.0)
			var radius: float = hit["radius"]
			var metres: float = hit["impact"] * sqrt(shares[i])
			if flashes > 0:
				metres *= HitTable.block(&"impact")["rest_share"]
			flashes += 1
			impact.flash(hit["at"] - away * radius * 0.25, away, metres, 0.5 + 0.5 * radius)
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
