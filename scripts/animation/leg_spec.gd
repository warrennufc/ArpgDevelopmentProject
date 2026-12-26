class_name LegSpec
extends Resource
## One leg of a creature at rest: where it joins the body, where its foot
## stands and how long the bones are. Distances in metres, in the creature's
## frame (forward is -Z, up is +Y, ground at y = 0).

## Joint where the leg leaves the body.
@export var hip := Vector3.ZERO
## Where the foot stands at rest.
@export var foot := Vector3.ZERO
## Humerus or femur; the merus on a crab.
@export var upper: float = 0.4
## Radius or tibia; the propodus on a crab.
@export var middle: float = 0.4
## Cannon bone. 0 for legs without one.
@export var lower: float = 0.0
## Last segment, down to the ground: pastern and hoof, or a crab's dactyl.
@export var tip: float = 0.15
## Side the first joint points to: back for an elbow, forward for a stifle, up
## for a crab. The leg can only ever bend this way.
@export var bend := Vector3.UP
## Angle between the upper bone and the cannon. They swing together, as in a
## real horse, where tendons fold the hock and the stifle at the same time.
@export var lower_offset_deg: float = 0.0
## Flat direction the last segment leans from foot to ankle.
@export var tip_axis := Vector3.BACK
## Lean of the last segment when standing, pushing off, in mid swing and
## curled up dead.
@export var tip_rest_deg: float = 0.0
@export var tip_push_deg: float = 0.0
@export var tip_swing_deg: float = 0.0
@export var tip_curl_deg: float = 0.0
## Where the foot ends when the leg curls up in death, in the body's frame.
@export var curl := Vector3.ZERO
## Turns the bend out sideways while curling, 0..1. For legs set round a body.
@export var curl_splay: float = 0.0


func length() -> float:
	return upper + middle + lower + tip


## Longest hip to ankle distance the bones can span.
func reach() -> float:
	return (upper + middle + lower) * 0.995


func bone_count() -> int:
	return 4 if lower > 0.0 else 3
