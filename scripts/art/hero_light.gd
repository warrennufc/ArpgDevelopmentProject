class_name HeroLight
extends Node
## Keeps the hero easy to find on any ground: a soft light that falls on him and
## never on the ground (issue #214).
##
## Four times a second it compares him with the picture just around him. It works
## out how light he would be with and without this light, and takes the side that
## leaves him further from the ground: a dark figure or a lit one.
## All lightness here is CIE L*: 0 black, 100 white, even steps for the eye.
##
## The light itself is in hero_light.gdshaderinc, so it costs no scene light and
## cannot leak through walls. This node only sets how strong it is.

const PARAMETER := &"hero_light"
## Seconds between looks at the picture.
const LOOK_EVERY := 0.25
## Wait after a jump, in seconds and in drawn frames, so the picture read is of the
## new place, with him unlit.
const AFTER_JUMP := 0.1
const FRAMES_AFTER_JUMP := 2
## Middle of the standing body, and the ring round it that is read, in metres.
const MIDDLE := Vector3.UP * 0.95
const RING := Vector2(0.75, 1.3)
const RING_POINTS := 32
## Where the body is read: along these bones, from one to the other, on both sides
## of the bone. Fixed places on the screen miss a running hero and read the ground.
const LIMBS := [
	["Hips", "UpperChest"],
	["LeftUpperLeg", "LeftUpperArm"],
	["RightUpperLeg", "RightUpperArm"],
	["LeftUpperLeg", "LeftLowerLeg"],
	["RightUpperLeg", "RightLowerLeg"],
	["LeftLowerLeg", "LeftFoot"],
	["RightLowerLeg", "RightFoot"],
	["LeftUpperArm", "LeftLowerArm"],
	["RightUpperArm", "RightLowerArm"],
]
const LIMB_POINTS := 5
const LIMB_SIDE := 0.033
## Looks averaged, so that one odd pose or one bright stone changes nothing.
const LOOKS := 4

## What one unit of strength adds to him, for [member lift_per_strength]: about the least
## measured from zone to zone, 0.021 to 0.045 in the castaway rags and 0.016 to 0.024 in
## dark mail.
const LIFT_IN_RAGS := 0.022
const LIFT_IN_MAIL := 0.0155
## For [member dark_parts_above].
const DARK_PARTS_IN_RAGS := 10.0
const OFF := -INF

## Lightness he should have over the ground when lit, all of him averaged ...
@export var above_ground := 20.0
## ... and the darkest [member dark_share] of him by this much. Seen from behind, his pale
## shirt alone brings the average up while his shorts, legs and hair are still as dark as the
## ground (issue #440). Body armour has no such pale part: [constant OFF] there.
@export var dark_parts_above := DARK_PARTS_IN_RAGS
@export var dark_share := 0.25
## What one unit of strength is taken to add to those parts. It only sets how quickly the
## light gets there: set low it overshoots and swings, set high it takes longer.
@export var lift_in_dark_parts := 0.03
## The luminance (linear, 0 to 1) one unit of strength adds to him, on average
## over the points read; it depends on what he wears. Set too high, he is lit, judged
## darker than he is, put out and lit again, for ever. Set too low, he keeps the side he
## is on longer, and stays unlit on ground he hardly shows on.
@export var lift_per_strength := LIFT_IN_RAGS
## What the painted picture makes of light on him (PaintedPicture.gain); 1 without one.
@export var seen_through := 1.0
## Never the dark figure, always the lit one: in the painted picture the ground is dark
## and he is the brightest thing that stands on it.
@export var always_lit := false
## The other side has to be better by this much before the light goes on or out.
@export var switch_margin := 4.0
## Lit and this much lighter than the ground as drawn, he stays lit. How he would
## look unlit is only an estimate, and a poor one where he is very dark.
@export var clearly_lit := 8.0
@export var weakest := 0.4
@export var strongest := 3.4
## Strength while there is no picture to read (headless, Compatibility renderer).
@export var blind_strength := 1.0
## Strength gained or lost a second: no pop, but quick through the strengths that
## make him as light as the ground.
@export var ease_rate := 4.0

var strength := 0.0
## Keeps the strength he has. For poses the skeleton does not tell: falls and staggers
## are laid over it, so the points would miss him and read the ground.
var held := false

var _materials: Array[ShaderMaterial] = []
var _body: Node3D
var _skeleton: Skeleton3D
var _wanted := 0.0
var _until_look := 0.0
## The last looks, newest last: the lightness of the ground, and the luminance of
## the body with this light's share taken off.
var _grounds: Array[float] = []
var _unlits: Array[float] = []
## The luminance of his darker parts as drawn, and what he was lit with then.
var _darks: Array[float] = []
var _lit_withs: Array[float] = []
## The next answer is taken at once instead of eased in.
var _jumped := true
## Where to look in the frame that is being drawn, and what he is lit with in it. Read
## one frame later, when it is the last one drawn.
var _points := PackedVector2Array()
var _points_lit_with := 0.0
var _points_frame := 0
## Counts jumps, so an answer about the old place is not taken for the new one.
var _jumps := 0
var _jump_frame := 0
var _patch := PicturePatch.new()


func _init() -> void:
	process_priority = 100  # after the body and the camera have moved


## Lights every painted surface under [param body].
func setup(body: Node) -> void:
	move_to(body)
	snap()


## The hero has another body: lights it as the old one was lit, with no jump.
func move_to(body: Node) -> void:
	_body = body as Node3D
	var skeletons := body.find_children("*", "Skeleton3D", true, false)
	_skeleton = skeletons[0] if not skeletons.is_empty() else null
	_points.clear()
	find_surfaces()


## Looks for the body's surfaces again and lights them as it lights him now. Call
## when he puts armour on or takes it off.
func find_surfaces() -> void:
	_materials.clear()
	for node in _body.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for surface in mesh.get_surface_override_material_count():
			var material := mesh.get_surface_override_material(surface) as ShaderMaterial
			if material != null:
				_materials.append(material)
	_shine(strength)


## The hero was moved somewhere else: look at him there unlit, then light him unfaded.
func snap() -> void:
	_until_look = AFTER_JUMP
	_jumped = true
	_points.clear()
	_grounds.clear()
	_unlits.clear()
	_darks.clear()
	_lit_withs.clear()
	_jumps += 1
	_jump_frame = Engine.get_frames_drawn()
	_wanted = 0.0 if PicturePatch.can_read() else blind_strength
	_shine(_wanted)


func _process(delta: float) -> void:
	var drawn := Engine.get_frames_drawn()
	if not _points.is_empty() and drawn > _points_frame:
		_patch.read(get_viewport(), _points, _on_seen.bind(_points_lit_with, _jumps))
		_points.clear()
	if strength != _wanted:
		_shine(move_toward(strength, _wanted, ease_rate * delta))
	_until_look -= delta
	if _until_look > 0.0 or drawn < _jump_frame + FRAMES_AFTER_JUMP or not _can_be_read():
		return
	_until_look = LOOK_EVERY
	_points = points_on_screen()
	_points_lit_with = strength
	_points_frame = drawn


## Not in the middle of a Blink, nor in a pose the skeleton does not tell.
func _can_be_read() -> bool:
	return not held and (_body == null or _body.is_visible_in_tree())


## [param seen]: lightness at [method points_on_screen], the ring first; empty when
## this picture cannot be read. [param lit_with] and [param jumps]: the strength and
## the count of jumps when it was asked for.
func _on_seen(seen: PackedFloat32Array, lit_with: float, jumps: int) -> void:
	if jumps != _jumps:
		return
	if seen.is_empty():
		_wanted = blind_strength
		return
	_grounds.append(at_share(seen.slice(0, RING_POINTS), 0.5))
	var on_him := seen.slice(RING_POINTS)
	var body := 0.0
	for lightness in on_him:
		body += PicturePatch.luminance(lightness)
	body /= on_him.size()
	_unlits.append(body - lift() * lit_with)
	_darks.append(PicturePatch.luminance(at_share(on_him, dark_share)))
	_lit_withs.append(lit_with)
	if _grounds.size() > LOOKS:
		for looks: Array[float] in [_grounds, _unlits, _darks, _lit_withs]:
			looks.pop_front()
	var ground := _average(_grounds)
	_wanted = strength_for(ground, _average(_unlits), lit_with, _wanted > 0.0)
	if _wanted > 0.0 and dark_parts_above != OFF:
		var for_dark := strength_for_dark_parts(ground, _average(_darks), _average(_lit_withs))
		_wanted = maxf(_wanted, for_dark)
	if _jumped:
		_jumped = false
		_shine(_wanted)


static func _average(of: Array[float]) -> float:
	return of.reduce(func(sum: float, one: float) -> float: return sum + one) / of.size()


func _shine(to: float) -> void:
	strength = to
	for material in _materials:
		material.set_shader_parameter(PARAMETER, to)


## How strong the light should be on this [param ground] (lightness) for a body of
## luminance [param unlit] without it. [param lit_with] is the strength he is drawn
## with now, [param lit] whether the light is on or coming on.
func strength_for(ground: float, unlit: float, lit_with: float, lit: bool) -> float:
	var dark := maxf(unlit, 0.0)
	var enough := (PicturePatch.luminance(ground + above_ground) - dark) / lift()
	var wanted := clampf(enough, weakest, strongest)
	if always_lit:
		return wanted
	var as_dark := ground - PicturePatch.lightness_of(dark)
	var as_lit := PicturePatch.lightness_of(dark + lift() * wanted) - ground
	if as_dark - as_lit <= (switch_margin if lit else -switch_margin):
		return wanted
	var drawn := PicturePatch.lightness_of(maxf(unlit + lift() * lit_with, 0.0))
	if lit and lit_with > 0.0 and drawn - ground >= clearly_lit:
		return wanted
	return 0.0


## Luminance one unit of strength adds to him in the picture as the player sees it.
func lift() -> float:
	return lift_per_strength * seen_through


## How strong the light has to be for his darker parts to clear this [param ground]
## (lightness), when they are drawn with luminance [param dark] at strength [param lit_with].
## A step from the strength he has, not a guess at him unlit: the light adds three times as
## much to one side of him as to the other, so such a guess is wrong on one of them.
func strength_for_dark_parts(ground: float, dark: float, lit_with: float) -> float:
	var missing := PicturePatch.luminance(ground + dark_parts_above) - dark
	return clampf(lit_with + missing / (lift_in_dark_parts * seen_through), weakest, strongest)


## The places compared, in viewport pixels: a ring just outside the hero's
## outline, then his body and limbs. Nothing while there is no body to read.
func points_on_screen() -> PackedVector2Array:
	var points := PackedVector2Array()
	var hero := get_parent() as Node3D
	var camera := get_viewport().get_camera_3d()
	if hero == null or camera == null or _skeleton == null:
		return points
	var middle := hero.global_position + MIDDLE
	# as drawn: with physics interpolation the node itself can be a step ahead
	var view := camera.get_camera_transform().basis
	for i in RING_POINTS:
		var angle := TAU * i / RING_POINTS
		var out := view.x * RING.x * cos(angle) + view.y * RING.y * sin(angle)
		points.append(camera.unproject_position(middle + out))
	for limb: Array in LIMBS:
		var from := _bone(limb[0])
		var to := _bone(limb[1])
		var aside := (to - from).cross(view.z).normalized() * LIMB_SIDE
		for i in LIMB_POINTS:
			var at := from.lerp(to, (i + 0.5) / LIMB_POINTS)
			points.append(camera.unproject_position(at - aside))
			points.append(camera.unproject_position(at + aside))
	return points


func _bone(bone: String) -> Vector3:
	var pose := _skeleton.get_bone_global_pose(_skeleton.find_bone(bone))
	return _skeleton.global_transform * pose.origin


## The reading that [param share] of the others are darker than; 0.5 is the median.
static func at_share(readings: PackedFloat32Array, share: float) -> float:
	var sorted := readings.duplicate()
	sorted.sort()
	return sorted[int((sorted.size() - 1) * share)]
