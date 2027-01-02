class_name HeroDodge
extends HeroSkill
## One dodge being played: which clip is on, where along its path the capsule
## should be, and when each named moment comes.
##
## Rules (travel, invulnerability, hits, cancelling) belong on physics ticks: read
## travel(), events() and cancel_from() with a tick count of your own. seconds,
## can_cancel() and reached follow the animator, which may run on drawn frames.

## A named moment of the clip was reached.
signal reached(event: StringName)

## The clips each dodge plays, one after the other.
const CLIPS := {
	&"leap": [&"leap"],
	&"dash": [&"dash"],
	&"blink": [&"blink_out", &"blink_in"],
}
## The same for a dodge the way his back is: he keeps his face to the enemy. The
## path and every moment are those of the clips above, so no rule knows of these.
const BACKWARD := {&"leap": [&"leap_back"], &"dash": [&"dash_back"]}

## A moment this close, in seconds, counts as reached. Ticks do not add up to the
## exact times of the clips, and a plain comparison would be one tick late.
const TOLERANCE := 0.0001

var kind: StringName
## Ground direction of the dodge.
var direction := Vector3.BACK
## True when he goes the way his back is.
var backward := false
var distance := 0.0
var seconds := 0.0

var _parts: Array[ClipLibrary.Clip] = []
var _clip_start := 0.0
## Every named moment as {name: seconds from the start}.
var _events := {}
var _teleports := false


static func create(
	library: ClipLibrary, dodge_kind: StringName, toward: Vector3, metres: float, backs_off := false
) -> HeroDodge:
	var made := HeroDodge.new()
	made.kind = dodge_kind
	made.direction = LocomotionMath.flat(toward).normalized()
	made.distance = metres
	made.backward = backs_off and BACKWARD.has(dodge_kind)
	for part: StringName in (BACKWARD if made.backward else CLIPS).get(dodge_kind, []):
		if not library.has(part):
			return null
		made._parts.append(library.clip(part))
	if made._parts.is_empty():
		return null
	made.clip = made._parts[0]
	made._gather_events()
	return made


## Way the hips face on it.
func facing() -> Vector3:
	return -direction if backward else direction


## The clips it plays, one after the other.
func parts() -> Array[ClipLibrary.Clip]:
	return _parts


func duration() -> float:
	var total := 0.0
	for part in _parts:
		total += part.length
	return total


## Seconds from the start after which moving again ends the dodge.
func cancel_from() -> float:
	return duration() - _parts[-1].length + _parts[-1].cancel_from


func can_cancel() -> bool:
	return _is_past(cancel_from(), seconds)


func is_over() -> bool:
	return _is_past(duration(), seconds)


## Metres covered along the direction this many seconds into the dodge. Move the
## capsule by travel(now) - travel(before) each tick.
func travel(at: float) -> float:
	if _teleports:
		return distance if _is_past(float(_events.get(&"vanish", 0.0)), at) else 0.0
	var covered := 0.0
	var whole := 0.0
	var start := 0.0
	for part in _parts:
		if not part.travel.is_empty():
			covered += LocomotionMath.curve_at(part.travel, at - start)
			whole += float(part.travel[-1][1])
		start += part.length
	return distance * covered / whole if whole > 0.0 else 0.0


## Every named moment as {name: seconds from the start}.
func events() -> Dictionary:
	return _events.duplicate()


## True for a dodge that vanishes and appears somewhere else.
func teleports() -> bool:
	return _teleports


func _gather_events() -> void:
	var start := 0.0
	for part in _parts:
		_teleports = _teleports or part.teleport > 0.0
		for event: String in part.events:
			_events[StringName(event)] = start + float(part.events[event])
		start += part.length


## True from the moment a blink vanishes to its end. A slow frame can step right
## over the hidden moment, but not over this.
func has_vanished() -> bool:
	return _teleports and _is_past(_events[&"vanish"], seconds)


## True from the moment a leap or a dash comes down at its end.
func has_landed() -> bool:
	return _is_past(float(_events.get(&"land", 0.0)), seconds)


## True between vanishing and appearing, when the body should not be drawn.
func is_hidden() -> bool:
	return has_vanished() and not _is_past(_events[&"appear"], seconds)


func phase() -> float:
	return clampf((seconds - _clip_start) / clip.length, 0.0, 0.9999)


func aim_hips(hips: HeroHips, _delta: float) -> void:
	var settings := hips.settings
	hips.goal = LocomotionMath.yaw_of(facing())
	hips.halflife = settings.dodge_turn_halflife
	# The limit on the speed keeps the feet up with him, and he has to be off at once.
	hips.eases_far_turns = false
	# A foot he pushes off or lands on holds the hips back; the chest and head
	# go ahead of them.
	hips.most = settings.stance_turn_limit
	hips.fastest = settings.dash_turn_speed if kind == &"dash" else settings.dodge_turn_speed
	hips.dodge_turn_left = settings.dodge_exit_seconds
	hips.lead_with_chest()
	if backward:
		# His eyes never leave the aim.
		hips.twist_goal = wrapf(hips.look - hips.yaw, -PI, PI)
	if has_vanished():
		# Out of sight he turns the rest of the way at once, even if a slow
		# frame went past the moment he was hidden.
		hips.snap_to_goal()


func plan_foot(side: int, feet: HeroFeet, path_yaw: float, _delta: float) -> void:
	var at := phase()
	var until := clip.until_landing(side, at) * clip.length
	feet.follow_window(side, clip.is_planted(side, at), 0.0, until, path_yaw, self)
	if is_hidden():
		# Out of sight on the way to where a blink ends: nothing to land on.
		feet.feet[side].until_landing = INF


## True on the way of a dash or a leap while the hips are still far from facing it:
## a stride taken now would push off across the way and jerk the knee.
func is_turning_in_flight(hips: HeroHips) -> bool:
	var off := wrapf(hips.yaw - LocomotionMath.yaw_of(facing()), -PI, PI)
	return not has_landed() and absf(off) > hips.settings.stance_turn_limit


func advance(delta: float) -> void:
	var before := seconds
	seconds += delta
	var start := 0.0
	for part in _parts:
		if _is_past(start, seconds):
			clip = part
			_clip_start = start
		start += part.length
	# Moments at 0 come with the first tick.
	var first := before == 0.0 and delta > 0.0
	for event: StringName in _events:
		var at: float = _events[event]
		if _is_past(at, seconds) and (first or not _is_past(at, before)):
			reached.emit(event)


static func _is_past(moment: float, now: float) -> bool:
	return now >= moment - TOLERANCE
