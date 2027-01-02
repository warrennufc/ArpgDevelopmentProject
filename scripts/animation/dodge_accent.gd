class_name DodgeAccent
extends RefCounted
## What is laid over a dodge's clip so that it reads at the game camera, where he is
## 90 pixels tall: how low he sinks, how far his trunk bows, where the axe goes, and how
## long he stays down on a landing. Only the picture: the path, every named moment and
## the tick control returns on are the clip's (spec 0006).
##
## Curves are [second of the dodge, value] and ease from one to the next. It works on
## any body, so the soldier and the shieldmaiden share it.

## [second of the dodge, second of the clip shown, clip seconds per second]. Once both
## feet stand after a Leap, his lowest pose is held and the rise is quicker. A move, a
## blow or the next dodge still cuts it short from the clip's cancel_from on.
const LANDING := {
	&"leap": [Vector3(0.66, 0.66, 1.0), Vector3(0.83, 0.715, 0.5), Vector3(1.15, 1.15, 1.0)],
}
## Metres the hips sink below the clip.
const DIP := {
	&"leap": [[0.5, 0.0], [0.6, 0.08], [0.83, 0.08], [1.05, 0.0]],
	&"dash": [[0.0, 0.0], [0.04, 0.06], [0.24, 0.06], [0.45, 0.0]],
}
## Radians the trunk bows forward more than in the clip; less than 0 arches it back.
const BOW := {
	&"leap": [[0.0, 0.0], [0.05, 0.1], [0.22, -0.3], [0.42, -0.3], [0.56, 0.1], [1.0, 0.0]],
	&"dash": [[0.0, 0.0], [0.05, 0.25], [0.22, 0.25], [0.42, 0.0]],
}
## Radians the axe is swung up (less than 0) or down (more) about the right shoulder.
## Further down than 0.3 the haft goes into his knee when he Leaps backward.
const HEAVE := {
	&"leap": [[0.04, 0.0], [0.24, -0.7], [0.42, -0.7], [0.58, 0.3], [0.83, 0.3], [1.1, 0.0]],
}


## The second of the clip to show this many seconds into its dodge.
static func clip_seconds(kind: StringName, seconds: float) -> float:
	var keys: Array = LANDING.get(kind, [])
	for i in range(1, keys.size()):
		var from: Vector3 = keys[i - 1]
		var to: Vector3 = keys[i]
		if seconds > from.x and seconds < to.x:
			var span := (to.x - from.x) / 3.0
			return bezier_interpolate(
				from.y,
				from.y + from.z * span,
				to.y - to.z * span,
				to.y,
				(seconds - from.x) / (to.x - from.x)
			)
	return seconds


static func dip(dodge: HeroDodge) -> float:
	return _at(DIP, dodge)


static func bow(dodge: HeroDodge) -> float:
	return _at(BOW, dodge)


static func heave(dodge: HeroDodge) -> float:
	return _at(HEAVE, dodge)


static func _at(curves: Dictionary, dodge: HeroDodge) -> float:
	var value := 0.0
	var since := 0.0
	for key: Array in curves.get(dodge.kind, []):
		if dodge.seconds < key[0]:
			return lerpf(value, key[1], smoothstep(since, key[0], dodge.seconds))
		since = key[0]
		value = key[1]
	return value
