class_name CreatureSounds
extends MobSounds
## Gives a [ProceduralCreature] its sounds. Put it under the creature and name its
## voice; it plays each event on the creature's own signals, so every sound sits on
## the step, blow or fall it belongs to at any speed.
##
## Events: step_hard, step_soft, gear (what the body carries, with each front
## foot), tell_<move> or else tell (the wind-up of an attack), blow, hurt, flinch, stagger, death,
## fall, and any other marker the creature reports.

const REACTIONS := {
	HitRules.Reaction.NONE: &"hurt",
	HitRules.Reaction.CLICK: &"hurt",
	HitRules.Reaction.FLINCH: &"flinch",
	HitRules.Reaction.STAGGER: &"stagger",
}
const HARD_GROUND: Array[StringName] = [&"stone", &"wet_stone", &"shingle", &"wood"]
## Least seconds between two steps, and between two shakes of the gear, over all
## creatures with the same voice.
const STEP_GAP := 0.03
const GEAR_GAP := 0.2
## Feet that land with a blow are part of its sound.
const BLOW_HAS_FEET := 0.06

var _creature: ProceduralCreature
var _since_blow := INF


func _ready() -> void:
	super()
	_creature = get_parent() as ProceduralCreature
	_creature.foot.connect(_on_foot)
	_creature.attack_started.connect(_on_attack_started)
	_creature.attack_cancelled.connect(func(_move: KeyedMove) -> void: _cut_tell())
	_creature.contact.connect(_on_contact)
	_creature.reacted.connect(_on_reacted)
	_creature.marker_reached.connect(func(marker: StringName) -> void: _play(marker, _body()))


func _process(delta: float) -> void:
	_since_blow += delta


func _on_foot(leg: int, at: Vector3) -> void:
	if _creature.dead or _since_blow < BLOW_HAS_FEET:
		return
	var surface := SurfaceProbe.sound_surface(_voices.probe.surface_at(at))
	_play(&"step_hard" if surface in HARD_GROUND else &"step_soft", at, STEP_GAP)
	if leg < 2:
		_play(&"gear", at, GEAR_GAP)


func _on_attack_started(move: KeyedMove) -> void:
	_start_tell(_tell_event(move.name), _body())


## A move's own warning when it has one, so a heavy attack can be told by ear.
func _tell_event(move_name: StringName) -> StringName:
	var own := StringName("tell_%s" % move_name)
	return own if _voices.sfx.stream(key_for(own)) != null else &"tell"


func _on_contact(move_name: StringName, at: Vector3) -> void:
	_since_blow = 0.0
	_play(&"fall" if move_name == &"death" else &"blow", at)


func _on_reacted(reaction: HitRules.Reaction, _from: Vector3) -> void:
	_play_struck(REACTIONS[reaction], _body())


func _body() -> Vector3:
	return _creature.rig.origin
