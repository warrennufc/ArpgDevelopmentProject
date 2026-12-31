class_name PlayerVitals
extends Node
## What happens to the hero when something hits them: dodges that save them, the
## flinch or stagger that shows it, death, and coming back at the zone's start.
## A hit never takes control away (spec 0003); only death does.

## A hit got through. amount is what it cost after the dodge's rules.
signal hurt(amount: float, from_position: Vector3)
## Which row of the feedback table's "hero_hits" that blow was: small, big or killed.
signal struck(kind: StringName, from_position: Vector3)
signal respawned

## Metres above and below his feet in which he looks for ground after a long drop.
const GROUND_REACH := 0.5

## Seconds the hero lies dead before standing up at the zone's start.
@export var respawn_delay: float = 2.5
## Falling this far below the last ground he stood on counts as leaving the world.
@export var fall_limit: float = 12.0

## Where death puts the hero: the zone's start. The first place they stand.
var respawn_point := Vector3.INF

## Hits closer together than this show only one flinch.
var flinch_gap: float = HitTable.block(&"hero_hits")["flinch_gap_seconds"]

var _player: Player
var _since_flinch := INF
var _down_left := 0.0
var _last_from := Vector3.ZERO
## Height of the last ground the hero stood on. INF until the first tick.
var _ground_height := INF


func _ready() -> void:
	_player = get_parent() as Player
	# The player's own @onready variables are not set yet.
	var health := _player.get_node(^"Health") as Health
	health.died.connect(_on_died)
	add_child(LowLifeMuffle.new(health))


func is_down() -> bool:
	return not _player.health.is_alive()


## Lands a hit from a place. Returns true when it got through.
func take_hit(amount: float, from_position: Vector3, heavy: bool) -> bool:
	if is_down() or amount <= 0.0 or _player.dodge.is_invulnerable():
		return false
	var cost := amount * _player.dodge.damage_share()
	_last_from = from_position
	_player.health.take_damage(cost)
	hurt.emit(cost, from_position)
	var kind := &"big" if is_big(cost, _player.health.max_life, heavy) else &"small"
	struck.emit(&"killed" if is_down() else kind, from_position)
	if not is_down():
		_show_hit(from_position, kind == &"big")
	return true


## Whether a blow that cost this much counts as a big hit (spec 0008, rule 7).
static func is_big(cost: float, max_life: float, heavy: bool) -> bool:
	var rules := HitTable.block(&"hero_hits")
	if heavy and rules["heavy_is_always_big"]:
		return true
	return cost > max_life * float(rules["big_from_max_life_share"])


## One tick. Counts the time dead and moves the hero with a stagger's steps.
func advance(delta: float) -> void:
	if respawn_point == Vector3.INF:
		respawn_point = _player.global_position
	_since_flinch += delta
	if is_down():
		_down_left -= delta
		if _down_left <= 0.0:
			respawn()
		return
	var height := _player.global_position.y
	if _ground_height == INF:
		_ground_height = height
	if height < _ground_height - fall_limit and not _has_ground_below():
		respawn()
		return
	if _player.is_on_floor():
		# Zones go down further than any fall, so only the drop itself counts.
		_ground_height = height
	var travel := _player.model.reactions.take_travel(delta)
	if travel != Vector3.ZERO:
		_player.move_and_collide(travel)


## Alive again at the zone's start, standing, with every timer cleared.
func respawn() -> void:
	_player.global_position = respawn_point
	_ground_height = respawn_point.y
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	_player.forget_orders()
	_player.dodge.reset()
	_player.health.restore_full()
	_player.model.snap()
	_since_flinch = INF
	respawned.emit()


## Whether he is on or just above ground: put down there on purpose, not falling.
func _has_ground_below() -> bool:
	var at := _player.global_position
	var down := PhysicsRayQueryParameters3D.create(
		at + Vector3.UP * GROUND_REACH, at + Vector3.DOWN * GROUND_REACH, MeleeChaser.WALLS
	)
	return not _player.get_world_3d().direct_space_state.intersect_ray(down).is_empty()


func _show_hit(from: Vector3, big: bool) -> void:
	var reactions := _player.model.reactions
	# A blow only rocks the whole body when no key would be answered late.
	if big and _player.is_idle():
		reactions.react(_player.global_transform, from, HitReactions.Weight.HEAVY)
		return
	if big:
		# The body shows less now, so the ear must tell it was a big one (Design).
		_player.model.voice.cry(&"stagger")
	if _since_flinch >= flinch_gap:
		_since_flinch = 0.0
		reactions.react(_player.global_transform, from, HitReactions.Weight.LIGHT)


func _on_died() -> void:
	_down_left = respawn_delay
	_player.dodge.stop()
	_player.forget_orders()
	_player.model.animator.end_dodge()
	_player.model.reactions.react(_player.global_transform, _last_from, HitReactions.Weight.KILL)
