class_name ChaserData
extends Resource
## How a melee chaser moves and strikes (spec 0007). Design owns the values in
## data/enemies/. Life and damage are not here: see [MobNumbers].

## Row of the mobs table that gives its life and damage.
@export var role: StringName = &"chaser"
## Metres a second.
@export var move_speed: float = 3.5
## Metres between the two middles at which it notices the hero.
@export var notice_range: float = 12.0
## Metres between the two middles at which it stops and winds up.
@export var attack_range: float = 1.6
## Seconds of warning before the blow lands.
@export var windup_time: float = 0.6
## Least seconds from a blow to the next wind-up, whatever hits it meanwhile.
@export var rest_time: float = 1.0
## Seconds a hit outside a wind-up stops it.
@export var flinch_time: float = 0.25
## Radius of the circle its blow lands in.
@export var strike_radius: float = 1.0
## Metres from its own middle to the circle's.
@export var strike_ahead: float = 1.4
## Seconds its body takes to turn to the circle.
@export var strike_turn_time: float = 0.15
