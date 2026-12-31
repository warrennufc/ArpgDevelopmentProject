class_name PlayerAttack
extends Node
## The hero's basic attack in the game: turns presses into swings with
## [BasicAttack]'s timing, and lands each one on every enemy in its arc.
##
## DRAFT for M (#57): one swing for the two-handed axe. PLACEHOLDER: every class swings the
## Warrior's axe until bows and staffs shoot (#11).

## One per enemy struck, in HitAudio's shape plus "target", "damage", "from" and
## "way". [HitFeedback] shows it.
signal hit_landed(event: Dictionary)

const CLIP := &"axe_cut"
const WHOOSH_LEAD := 0.07

@export var data: AttackData = preload("res://data/skills/warrior_axe_basic.tres")

var swing: BasicAttack
## Enemy a swing or a click is locked on, while there is one.
var target: Node3D
## Direction of the last swing, which the hero keeps facing until it lands.
var swing_aim := Vector3.FORWARD

var _player: Player
var _sound := Animation.new()


func _ready() -> void:
	_player = get_parent() as Player
	swing = BasicAttack.new(data)
	swing.started.connect(_on_started)
	swing.contact.connect(_on_contact)
	_sound.length = data.total_time()
	_sound.add_marker(&"effort", 0.0)
	_sound.add_marker(&"whoosh", maxf(data.windup - WHOOSH_LEAD, 0.0))
	_sound.add_marker(&"contact", data.windup)


func is_winding_up() -> bool:
	return swing.phase == BasicAttack.Phase.WINDUP


## Direction from the hero to the locked enemy, or to the cursor.
func aim_toward(cursor: Vector3) -> Vector3:
	var at: Vector3 = target.global_position if MeleeAim.is_alive(target) else cursor
	var to := at - _player.global_position
	return Vector3(to.x, 0.0, to.z).normalized()


## True when the locked enemy is close enough to strike from here.
func in_reach(mob: Node3D) -> bool:
	return MeleeAim.edge_distance(_player.global_position, mob) <= data.attack_range * 0.9


## One tick, after all input has been read.
func step(delta: float, held: bool, aim: Vector3) -> void:
	swing.step(delta, held, aim)
	if swing.is_busy():
		_player.model.show_clip(&"stand_in_swing", _sound, swing.elapsed)


## Seconds into the attack that match the hero's interpolated place, for drawing.
## fraction is how far the frame is between the last two ticks.
func drawn_seconds(fraction: float) -> float:
	return maxf(swing.elapsed - (1.0 - fraction) * get_physics_process_delta_time(), 0.0)


## Where a clip has to be this far into the attack, so that its blow falls on the
## contact tick and its arms are free again when the recovery is over (spec 0004, 5a).
func clip_seconds(seconds: float, clip: ClipLibrary.Clip) -> float:
	var windup := swing.windup_time()
	if seconds < windup:
		return seconds * clip.contact / windup
	var recovery := swing.total_time() - windup
	return clip.contact + (seconds - windup) * (clip.cancel_from - clip.contact) / recovery


func _on_started(aim: Vector3) -> void:
	swing_aim = aim
	_player.model.play_swing(CLIP, aim)
	_player.model.exert(data.exertion)


func _on_contact(aim: Vector3) -> void:
	var origin := _player.global_position
	for mob in MeleeAim.living(get_tree()):
		if not MeleeAim.reaches(origin, aim, data.attack_range, data.arc_degrees, mob):
			continue
		var heavy := data.weight == AttackData.Weight.HEAVY
		mob.call(&"take_hit", data.damage, origin, heavy)
		if mob.has_method(&"push_away"):
			mob.call(&"push_away", origin, float(HitTable.weight(data.weight)["push_m"]))
		var event := {
			"target": mob,
			"damage": data.damage,
			"from": origin,
			"way": aim,
			"weight": data.weight,
			"weapon": &"sparth",
			"position": mob.global_position + Vector3.UP,
			"kill": not MeleeAim.is_alive(mob),
		}
		_player.model.bridge.combat_audio.on_hit_landed(event)
		hit_landed.emit(event)
