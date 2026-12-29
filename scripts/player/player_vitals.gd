class_name PlayerVitals
extends Node
## What happens to the hero when something hits them: dodges that save them, the
## flinch or stagger that shows it, death, and coming back at the zone's start.
## A hit never takes control away (spec 0003); only death does.

## A hit got through. amount is what it cost after the dodge's rules.
signal hurt(amount: float, from_position: Vector3)
signal respawned

## Light hits closer together than this show only one flinch (PROPOSED, Design).
@export var flinch_gap: float = 0.8
## Seconds the hero lies dead before standing up at the zone's start.
@export var respawn_delay: float = 2.5
## Falling this far below the start counts as leaving the world.
@export var fall_limit: float = 12.0

## Where death puts the hero: the zone's start. The first place they stand.
var respawn_point := Vector3.INF

var _player: Player
var _since_flinch := INF
var _down_left := 0.0
var _last_from := Vector3.ZERO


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
	if not is_down():
		_show_hit(from_position, heavy)
	return true


## One tick. Counts the time dead and moves the hero with a stagger's steps.
func advance(delta: float) -> void:
	if respawn_point == Vector3.INF:
		respawn_point = _player.global_position
	_since_flinch += delta
	if is_down():
		_down_left -= delta
		if _down_left <= 0.0:
			respawn()
	elif _player.global_position.y < respawn_point.y - fall_limit:
		respawn()
	else:
		var travel := _player.model.reactions.take_travel()
		if travel != Vector3.ZERO:
			_player.move_and_collide(travel)


## Alive again at the zone's start, standing, with every timer cleared.
func respawn() -> void:
	_player.global_position = respawn_point
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	_player.forget_orders()
	_player.dodge.reset()
	_player.health.restore_full()
	_player.model.snap()
	_since_flinch = INF
	respawned.emit()


func _show_hit(from: Vector3, heavy: bool) -> void:
	var reactions := _player.model.reactions
	# A blow only rocks the whole body when no key would be answered late.
	if heavy and _player.is_idle():
		reactions.react(_player.global_transform, from, HitReactions.Weight.HEAVY)
		return
	if heavy:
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
