class_name SolidRoundData
extends Resource
## How every walking enemy gets past something solid (spec 0007, "Ways round"). One
## set of numbers for all of them, in data/enemies/ways_round.tres.

## Metres it feels ahead along its way, and metres above the ground at which it does,
## so that slopes and steps don't count.
@export var feel_ahead: float = 1.0
@export var feel_lift: float = 0.3
## Seconds its way must be free before it forgets which way round it went.
@export var keep_side_time: float = 0.5
## Slower than this many metres a second for this many seconds: it is held, and tries
## the other side.
@export var held_speed: float = 0.5
@export var held_time: float = 1.0
## Held for this many seconds by something too low to meet at that height, it feels
## along the ground.
@export var low_after: float = 0.2
## Seconds between two questions to the zone's navigation map.
@export var ask_every: float = 0.25
## It aims for the next corner of the map's way that is farther off than this, in metres.
@export var corner_near: float = 0.4
