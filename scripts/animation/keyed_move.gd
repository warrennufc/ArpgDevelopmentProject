class_name KeyedMove
extends Resource
## One hand-keyed move (attack, hit, death) laid over procedural walking.

@export var name: StringName = &""
@export var duration: float = 1.0
## Moment the blow lands. Negative for moves that don't strike.
@export var contact_time: float = -1.0
## Where the blow lands and how wide it is, for the red ground telegraph.
@export var strike_point := Vector3.ZERO
@export var strike_radius: float = 0.0
## Body rotation turns round this point (rest pose, metres).
@export var pivot := Vector3.ZERO
## Turns the whole move toward the attacker's side. Key it as a hit from the
## front.
@export var directional: bool = false
## Keeps its last pose instead of returning to walking (deaths).
@export var hold: bool = false
@export var tracks: Array[MoveTrack] = []
