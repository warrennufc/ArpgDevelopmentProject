class_name StepCompany
extends Node
## Keeps the hero's steps out of the way (M, 2027-01-01): soft while he runs by himself,
## barely there with a living enemy near. It only turns [member AnimationSoundBridge.steps_db];
## the numbers are in data/audio/hero_steps.tres.

const SETTINGS := AnimationSoundBridge.STEPS
## Seconds between two looks round for enemies: nobody hears a fifth of a second here,
## and a crowd is not measured every tick.
const LOOK_EVERY := 0.2

## Whose steps. Set before this enters the tree.
var bridge: AnimationSoundBridge

var _alone := true
var _until_look := 0.0


func _ready() -> void:
	bridge.steps_db = SETTINGS.alone_db


func _physics_process(delta: float) -> void:
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = LOOK_EVERY
		_alone = not _has_company()
	var span := absf(SETTINGS.alone_db - SETTINGS.company_db)
	var wanted := SETTINGS.alone_db if _alone else SETTINGS.company_db
	var seconds := SETTINGS.return_seconds if _alone else SETTINGS.quieten_seconds
	bridge.steps_db = move_toward(bridge.steps_db, wanted, span * delta / maxf(seconds, 0.001))


func _has_company() -> bool:
	for mob in MeleeAim.living(get_tree()):
		# The practice post never dies, and nobody fears it.
		if mob is TrainingDummy:
			continue
		if MeleeAim.edge_distance(bridge.global_position, mob) <= SETTINGS.company_range:
			return true
	return false
