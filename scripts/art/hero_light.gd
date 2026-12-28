class_name HeroLight
extends Node
## Keeps the hero easy to find on any ground: a soft light that falls on him and
## never on the ground (issue #214).
##
## Twice a second it compares him with the picture just around him. Where he
## stands out as a dark figure already, it stays out. Where he and the ground are
## close, it lights him clear of it, by as much as that takes.
## All lightness here is CIE L*: 0 black, 100 white, even steps for the eye.
##
## The light itself is in hero_light.gdshaderinc, so it costs no scene light and
## cannot leak through walls. This node only sets how strong it is.

const PARAMETER := &"hero_light"
## Seconds between looks at the picture.
const LOOK_EVERY := 0.5
## Wait after a jump, in seconds and in drawn frames, so the picture read is of the
## new place, with him unlit.
const AFTER_JUMP := 0.1
const FRAMES_AFTER_JUMP := 2
## Middle of the standing body, and the ring round it that is read, in metres.
const MIDDLE := Vector3.UP * 0.95
const RING := Vector2(0.75, 1.3)
const RING_POINTS := 32
## Points read down the body: half its width, and how far from the middle.
const BODY_SIDE := 0.12
const BODY_REACH := 0.7
const BODY_ROWS := 10
## Which of the body's readings counts, from its darkest (0) to its lightest (1).
const BODY_SHARE := 0.5

## The light comes on when the ground is not at least this much lighter than he is unlit
## (measured over 134 views: from 5 up he is easier to find as a dark figure) ...
@export var stands_out := 5.0
## ... and goes out when it is this much lighter. The gap stops it flickering.
@export var stands_out_again := 9.0
## Lightness he should gain when he and the ground are equal ...
@export var gain_when_equal := 13.5
## ... and how much of it one unit of strength gives.
@export var gain_per_strength := 5.0
## How much more the unlit body changes than the lit one when the zone's light does.
@export var drift_gain := 1.4
## One unit of strength lifts the body by at least this much and at most that much. Poses and
## passing shadows would pull the followed unlit body out of these bounds, and keep him lit on
## pale ground.
@export var least_lift := 1.5
@export var most_lift := 7.0
@export var weakest := 0.4
@export var strongest := 3.4
## Strength while there is no picture to read (headless, Compatibility renderer).
@export var blind_strength := 1.0
## Strength lost a second, so it never pops ...
@export var ease_rate := 2.0
## ... and gained: running off pale boards onto dark paving he must not stay hidden.
@export var brighten_rate := 4.0

var strength := 0.0

var _materials: Array[ShaderMaterial] = []
var _wanted := 0.0
var _until_look := 0.0
## Lightness of the body without this light: read while it is out, followed from
## the change in the lit body while it is on.
var _unlit := 0.0
## The last reading of the body, and the strength it was lit with.
var _body := 0.0
var _body_strength := -1.0
## The next answer is taken at once instead of eased in.
var _jumped := true
## The last look asked for the light to go out. The next one has to agree, or a leap or a
## passing mob would do it. Coming on needs no second look: being hidden is worse.
var _switch_asked := false
## Counts jumps, so an answer about the old place is not taken for the new one.
var _jumps := 0
var _jump_frame := 0
var _patch := PicturePatch.new()


## Lights every painted surface under [param body].
func setup(body: Node) -> void:
	_materials.clear()
	for node in body.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for surface in mesh.get_surface_override_material_count():
			var material := mesh.get_surface_override_material(surface) as ShaderMaterial
			if material != null:
				_materials.append(material)
	snap()


## The hero was moved somewhere else: look at him there unlit, then light him unfaded.
func snap() -> void:
	_until_look = AFTER_JUMP
	_jumped = true
	_switch_asked = false
	_jumps += 1
	_jump_frame = Engine.get_frames_drawn()
	_body_strength = -1.0
	_wanted = 0.0 if PicturePatch.can_read() else blind_strength
	_shine(_wanted)


func _process(delta: float) -> void:
	_until_look -= delta
	if _until_look <= 0.0 and Engine.get_frames_drawn() >= _jump_frame + FRAMES_AFTER_JUMP:
		_until_look = LOOK_EVERY
		_patch.read(get_viewport(), points_on_screen(), _on_seen.bind(strength, _jumps))
	if strength != _wanted:
		var rate := brighten_rate if _wanted > strength else ease_rate
		_shine(move_toward(strength, _wanted, rate * delta))


## [param seen]: lightness at [method points_on_screen], the ring first; empty when
## this picture cannot be read. [param lit_with] and [param jumps]: the strength and
## the count of jumps when it was asked for.
func _on_seen(seen: PackedFloat32Array, lit_with: float, jumps: int) -> void:
	if jumps != _jumps:
		return
	if seen.is_empty():
		_wanted = blind_strength
		return
	var ground := at_share(seen.slice(0, RING_POINTS), 0.5)
	_follow_body(at_share(seen.slice(RING_POINTS), BODY_SHARE), lit_with)
	var next := strength_for(ground, _unlit, _wanted > 0.0)
	var goes_out := next == 0.0 and _wanted > 0.0
	if goes_out and not _jumped and not _switch_asked:
		_switch_asked = true
		return
	_switch_asked = false
	_wanted = next
	if _jumped:
		_jumped = false
		_shine(_wanted)


func _follow_body(body: float, lit_with: float) -> void:
	if lit_with == 0.0:
		_unlit = body
	elif lit_with == _body_strength:
		_unlit += (body - _body) * drift_gain
	var darkest := maxf(0.0, body - most_lift * lit_with)
	_unlit = clampf(_unlit, darkest, maxf(darkest, body - least_lift * lit_with))
	_body = body
	_body_strength = lit_with


func _shine(to: float) -> void:
	strength = to
	for material in _materials:
		material.set_shader_parameter(PARAMETER, to)


## How strong the light should be for a body of lightness [param unlit] on this
## [param ground]. [param lit] is whether it is on now.
func strength_for(ground: float, unlit: float, lit: bool) -> float:
	var lighter := ground - unlit
	if lighter >= (stands_out_again if lit else stands_out):
		return 0.0
	return clampf((lighter + gain_when_equal) / gain_per_strength, weakest, strongest)


## The places compared, in viewport pixels: a ring just outside the hero's
## outline, then two lines down his body.
func points_on_screen() -> PackedVector2Array:
	var points := PackedVector2Array()
	var hero := get_parent() as Node3D
	var camera := get_viewport().get_camera_3d()
	if hero == null or camera == null:
		return points
	var middle := hero.global_position + MIDDLE
	# as drawn: with physics interpolation the node itself can be a step ahead
	var view := camera.get_camera_transform().basis
	for i in RING_POINTS:
		var angle := TAU * i / RING_POINTS
		var out := view.x * RING.x * cos(angle) + view.y * RING.y * sin(angle)
		points.append(camera.unproject_position(middle + out))
	for i in BODY_ROWS:
		var up := Vector3.UP * lerpf(-BODY_REACH, BODY_REACH, float(i) / (BODY_ROWS - 1))
		for side: float in [-BODY_SIDE, BODY_SIDE]:
			points.append(camera.unproject_position(middle + up + view.x * side))
	return points


## The reading that [param share] of the others are darker than; 0.5 is the median.
static func at_share(readings: PackedFloat32Array, share: float) -> float:
	var sorted := readings.duplicate()
	sorted.sort()
	return sorted[int((sorted.size() - 1) * share)]
