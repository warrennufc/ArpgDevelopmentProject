class_name ChaserData
extends Resource
## How a melee chaser moves and strikes (spec 0007). Design owns the values in
## data/enemies/. Life and damage are not here: see [MobNumbers].

## Row of the mobs table that gives its life and damage.
@export var role: StringName = &"chaser"
## Metres a second.
@export var move_speed: float = 3.5
## Metres a second it gathers in a second, and loses in one as it stops.
@export var speed_up: float = 14.0
@export var stop_brake: float = 35.0
## Metres between the two middles at which it notices the hero.
@export var notice_range: float = 12.0
## Seconds it stands and looks at him before it goes.
@export var notice_time: float = 0.3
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

@export_group("Pack")
## Least seconds between the wind-ups of two of them at the same hero.
@export var turn_gap: float = 0.15
## Metres around it in which the idle ones hear its call, and seconds until they
## join in.
@export var call_range: float = 6.0
@export var call_delay: float = 0.2
## It gives up once the hero has been farther away than this for this long.
@export var forget_range: float = 20.0
@export var forget_time: float = 3.0
## Another mob is in its way when their edges are closer than this many metres,
## and it stands within this many degrees of the path to the hero.
@export var block_gap: float = 0.3
@export var block_degrees: float = 70.0
## Walking round, it tries the other way when it has moved less than this many
## metres in this many seconds.
@export var stuck_distance: float = 0.6
@export var stuck_time: float = 1.0
## Seconds its path must be free before it forgets which way round it went.
@export var keep_side_time: float = 0.5
## Fastest it bends its way as it walks, in degrees a second.
@export var bend_speed: float = 600.0
