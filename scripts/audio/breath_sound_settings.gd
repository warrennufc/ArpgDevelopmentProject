class_name BreathSoundSettings
extends Resource
## How loud a character's breath is by how spent he is, 0 to 1. The hero's numbers are
## in data/audio/hero_breath.tres.

## Exertion below which he is not heard.
@export_range(0.0, 1.0) var heard_from: float = 0.12
## Exertion from which he is as loud as he gets: dodging, running and swinging in one
## fight. A plain run, or swinging on the spot, settles at about 0.5.
@export_range(0.0, 1.0) var loudest_from: float = 0.7
## dB under the takes' own level when only just heard, rising evenly to 0.
@export var quietest_db: float = -12.0


## dB to turn a take by at this exertion, or -INF when he is not heard at all.
func level_db(exertion: float) -> float:
	if exertion < heard_from:
		return -INF
	return lerpf(
		quietest_db, 0.0, inverse_lerp(heard_from, loudest_from, minf(exertion, loudest_from))
	)
