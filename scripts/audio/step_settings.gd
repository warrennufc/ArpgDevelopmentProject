class_name StepSettings
extends Resource
## How heavy each reported step of a character sounds (docs/audio/combat-sound-events.md,
## "How heavy a step is"). The hero's numbers are in data/audio/hero_steps.tres.

@export_group("Gait")
## Metres a second from which a step sounds like a run, and below which a runner's steps
## sound like a walk again. The drawn body is half walk, half run at about 1.8 forward
## and 2.1 backward. Never put either exactly on a speed the rules give him: a hero
## slowed to 3.0 moves at 2.9999998.
@export var run_from: float = 2.2
@export var walk_below: float = 1.7

@export_group("Stop or turn")
## The foot that stops or turns the body carries what the body lost: metres a second,
## against the way it went, within this many seconds or since the last step.
@export var brake_memory: float = 0.25
## Speed lost from which it is heard, and from which it digs in fully.
@export var brake_loss: Vector2 = Vector2(2.0, 6.0)
## How much louder and lower the step of a full stop is than one of the run.
@export var brake_db: float = 2.0
@export var brake_pitch: float = 0.92
## Level of the grit under the lightest such step; at a full stop it is 0 dB.
@export var grit_db: float = -10.0
## Load, 0 to 1, of a step that catches a stumble.
@export_range(0.0, 1.0) var catch_load: float = 0.5

@export_group("Into a blow")
## The foot he steps into a blow with carries the blow: seconds before and after its
## contact in which a foot that comes down is that one.
@export var blow_window: Vector2 = Vector2(0.045, 0.045)
## Level and pitch of that step, and the level of the landing under it, which has the
## weight. It belongs to the blow, so company does not turn it down.
@export var blow_step_db: float = -3.0
@export var blow_pitch: float = 0.88
@export var blow_land_db: float = -2.0

@export_group("Shuffle")
## Body speed from which no step is a shuffle.
@export var shuffle_below: float = 1.0
## Metres a foot was moved: up to the first it is shuffle_db softer, from the second on
## it is a step like any other.
@export var shuffle_reach: Vector2 = Vector2(0.1, 0.7)
@export var shuffle_db: float = -9.0

@export_group("Company")
## dB on every step while he is by himself.
@export var alone_db: float = -6.0
## dB on every step with a living enemy near: barely there under the fight.
@export var company_db: float = -16.0
## Metres to an enemy's edge within which he is not by himself. Past the 12 m at which
## a chaser notices him, so the steps are down before the fight starts.
@export var company_range: float = 14.0
## Seconds for the steps to go down when an enemy comes near, and to come back once the
## last one is gone: slowly, so they do not jump up between two kills.
@export var quieten_seconds: float = 0.5
@export var return_seconds: float = 3.0
