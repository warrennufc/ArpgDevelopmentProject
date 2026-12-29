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

@export_group("Shuffle")
## Body speed from which no step is a shuffle.
@export var shuffle_below: float = 1.0
## Metres a foot was moved: up to the first it is shuffle_db softer, from the second on
## it is a step like any other.
@export var shuffle_reach: Vector2 = Vector2(0.1, 0.7)
@export var shuffle_db: float = -9.0
