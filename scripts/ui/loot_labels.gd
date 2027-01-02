class_name LootLabels
extends CanvasLayer
## The names over what lies on the ground (spec 0010, rules 5 to 7), and the "+14" of gold
## that came to the hero. Lies under the rest of the interface and never catches the mouse:
## [GroundLoot] asks [method drop_at] who a click is for.
##
## Labels never overlap: each keeps its place over its item, and a newer one goes up until
## it is clear. The fight comes first: a label that touches a red ring or an enemy is see-
## through on that very frame, and the ring's line is drawn again on top of it.

const LAYER := 1
const PAD := Vector2(8, 2)
## Pixels between an item's middle and the foot of its label, and between two labels.
const ABOVE := 31.0
const GAP := 2.0
## A label sinks to its place again once the one below it is gone, this fast (1/s).
const SINK := 14.0
## Seconds in which a label comes back after a ring, and in which a new one comes up.
const COME_BACK := 0.15
const PLATE := Color(0.03, 0.026, 0.024, 0.86)
const PLATE_POINTED := Color(0.16, 0.135, 0.1, 0.94)
const PLATE_HOLLOW := Color(0.03, 0.026, 0.024, 0.1)
## Pixels round a ring or an enemy that count as touching it.
const CLEARANCE := 2.0
const BODY_HEIGHT := 1.8
const GOLD_SECONDS := 1.0
const GOLD_RISES := 42.0
const GOLD_OVER_HIM := 2.15
## Gold that comes within this many seconds of the last adds to the same number.
const GOLD_TOGETHER := 0.35

var loot: GroundLoot
## Where each shown label is now: {GroundDrop: Rect2}, oldest first.
var plates := {}

var _numbers: Dictionary = LootRules.numbers()["ground"]
var _sheet := Control.new()
var _rings := Control.new()
## How far up each label is pushed, how solid it is, and how wide its name is.
var _lifts := {}
var _alphas := {}
var _widths := {}
var _pointed: GroundDrop
var _font := UiLook.text_font(600)
var _letters: int = _numbers["label_px"]
var _gold := 0
var _gold_age := INF


func _init() -> void:
	layer = LAYER
	# After the camera and the bodies have moved, so nothing lags behind the picture.
	process_priority = 200
	for part: Control in [_sheet, _rings]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(part)
	_sheet.draw.connect(_draw_plates)


func show_gold(amount: int) -> void:
	_gold = amount + (_gold if _gold_age <= GOLD_TOGETHER else 0)
	_gold_age = 0.0


## The number that is rising over him now, 0 for none.
func gold_shown() -> int:
	return _gold if _gold_age < GOLD_SECONDS else 0


## The item whose label, as it was last drawn, is at this place on the screen.
func drop_at(place: Vector2) -> GroundDrop:
	for drop: GroundDrop in plates:
		if is_instance_valid(drop) and plates[drop].has_point(place) and drop in loot.drops:
			return drop
	return null


func alpha_of(drop: GroundDrop) -> float:
	return _alphas.get(drop, 0.0)


func _process(delta: float) -> void:
	_gold_age += delta
	lay_out(delta)


## Places every label for this frame and sees which of them stand in the fight's way.
func lay_out(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	plates.clear()
	if camera != null:
		_place(camera, delta)
	for known: Dictionary in [_lifts, _alphas, _widths]:
		for drop: Variant in known.keys():
			if not is_instance_valid(drop) or not plates.has(drop):
				known.erase(drop)
	if camera != null and not plates.is_empty():
		_see_through(camera, delta)
	else:
		_clear_rings(0)
	_pointed = drop_at(get_viewport().get_mouse_position())
	_sheet.queue_redraw()


func _place(camera: Camera3D, delta: float) -> void:
	var screen := get_viewport().get_visible_rect().grow(100.0)
	var high := _font.get_height(_letters) + PAD.y * 2.0
	for drop: GroundDrop in loot.drops:
		if drop.item == null or drop.state != GroundDrop.State.LYING or loot.is_hidden(drop):
			continue
		var at := camera.unproject_position(drop.spot)
		if not screen.has_point(at):
			continue
		if not _widths.has(drop):
			_widths[drop] = ceilf(
				_font.get_string_size(drop.item.title(), HORIZONTAL_ALIGNMENT_LEFT, -1, _letters).x
			)
		var wide: float = _widths[drop] + PAD.x * 2.0
		# Whole pixels, or the letters swim as the camera glides.
		var plate := Rect2((at - Vector2(wide / 2.0, ABOVE + high)).round(), Vector2(wide, high))
		var lift: float = _lifts.get(drop, 0.0) * exp(-SINK * delta)
		var foot := plate.position.y
		plate.position.y = roundf(foot - (lift if lift > 0.5 else 0.0))
		_push_clear(plate, drop)
		_lifts[drop] = foot - plates[drop].position.y


## Puts a plate in the first place that is clear, from where it is upwards.
func _push_clear(plate: Rect2, drop: GroundDrop) -> void:
	var moved := true
	while moved:
		moved = false
		for other: Rect2 in plates.values():
			if other.grow_individual(GAP, GAP, GAP, GAP).intersects(plate):
				plate.position.y = other.position.y - GAP - plate.size.y
				moved = true
	plates[drop] = plate


func _see_through(camera: Camera3D, delta: float) -> void:
	var rings: Array[PackedVector2Array] = []
	var bounds: Array[Rect2] = []
	var widths: Array[float] = []
	var metre := get_viewport().get_visible_rect().size.y / camera.size
	for ring: AttackRing in get_tree().get_nodes_in_group(AttackRing.GROUP):
		var line := PackedVector2Array()
		for point in ring.line():
			line.append(camera.unproject_position(point))
		if line.is_empty():
			continue
		rings.append(line)
		bounds.append(_bounds(line))
		widths.append(ring.line_width() * metre)
	var foes := _foes(camera, metre)
	var faded: float = _numbers["label_faded"]
	var clips := 0
	for drop: GroundDrop in plates:
		var plate: Rect2 = plates[drop]
		var wide := plate.grow(CLEARANCE)
		var in_the_way := foes.any(func(foe: Rect2) -> bool: return foe.intersects(wide))
		for i in rings.size():
			if not bounds[i].intersects(wide) or not _touches(rings[i], wide):
				continue
			in_the_way = true
			_clip(clips).over(plate, rings[i], widths[i], foes)
			clips += 1
		var was: float = _alphas.get(drop, 0.0)
		_alphas[drop] = faded if in_the_way else minf(was + delta / COME_BACK, 1.0)
	_clear_rings(clips)


## Living enemies as they stand on the screen.
func _foes(camera: Camera3D, metre: float) -> Array[Rect2]:
	var foes: Array[Rect2] = []
	for mob in MeleeAim.living(get_tree()):
		var foot := mob.get_global_transform_interpolated().origin
		var low := camera.unproject_position(foot)
		var head := camera.unproject_position(foot + Vector3.UP * BODY_HEIGHT)
		var half := MeleeAim.radius_of(mob) * metre
		foes.append(Rect2(low.x - half, head.y, half * 2.0, low.y - head.y + half * 0.5))
	return foes


static func _bounds(line: PackedVector2Array) -> Rect2:
	var box := Rect2(line[0], Vector2.ZERO)
	for point in line:
		box = box.expand(point)
	return box


## A plate touches a ring when its line crosses it, or when it lies inside the circle.
static func _touches(ring: PackedVector2Array, plate: Rect2) -> bool:
	for point in ring:
		if plate.has_point(point):
			return true
	return not (
		Geometry2D
		. intersect_polygons(
			ring,
			PackedVector2Array(
				[
					plate.position,
					Vector2(plate.end.x, plate.position.y),
					plate.end,
					Vector2(plate.position.x, plate.end.y)
				]
			)
		)
		. is_empty()
	)


func _clip(number: int) -> RingOver:
	while _rings.get_child_count() <= number:
		_rings.add_child(RingOver.new())
	return _rings.get_child(number)


func _clear_rings(from: int) -> void:
	for i in range(from, _rings.get_child_count()):
		_rings.get_child(i).hide()


func _draw_plates() -> void:
	for drop: GroundDrop in plates:
		if is_instance_valid(drop):
			_draw_plate(drop, plates[drop], _alphas.get(drop, 1.0))
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var camera := get_viewport().get_camera_3d()
	if gold_shown() > 0 and player != null and camera != null:
		var at := player.get_global_transform_interpolated().origin + Vector3.UP * GOLD_OVER_HIM
		var share := _gold_age / GOLD_SECONDS
		var place := camera.unproject_position(at) - Vector2(0, GOLD_RISES * ease(share, 0.4))
		var tint := Color(GroundDrop.COIN.lightened(0.15), 1.0 - smoothstep(0.55, 1.0, share))
		UiLook.write(_sheet, place, "+%d" % _gold, 24, tint, null, 5)


func _draw_plate(drop: GroundDrop, plate: Rect2, alpha: float) -> void:
	var color := UiLook.RARITY[drop.item.rarity]
	var others := loot.is_for_others(drop.item)
	var ground := PLATE_HOLLOW if others else PLATE
	if drop == _pointed:
		ground = PLATE_POINTED
	_sheet.draw_rect(plate, Color(ground, ground.a * alpha))
	var edge := 0.8 if drop == _pointed else 0.5 if others else 0.3
	_sheet.draw_rect(plate.grow(-0.5), Color(color, edge * alpha), false, 1.0)
	var at := plate.position + Vector2(PAD.x, PAD.y + _font.get_ascent(_letters))
	if others:
		_sheet.draw_string_outline(
			_font,
			at.round(),
			drop.item.title(),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			_letters,
			4,
			Color(0, 0, 0, 0.8 * alpha)
		)
	_sheet.draw_string(
		_font,
		at.round(),
		drop.item.title(),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		_letters,
		Color(color, alpha)
	)


## The piece of a ring's line that runs over one label, drawn on top of it. The ground
## itself is painted before the interface, so there it would lie under the plate.
class RingOver:
	extends Control
	var _pieces: Array[PackedVector2Array] = []
	var _wide := 2.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true

	## [param bodies] stand in front of the line and hide it, as they do on the ground.
	func over(plate: Rect2, line: PackedVector2Array, wide: float, bodies: Array[Rect2]) -> void:
		position = plate.position
		size = plate.size
		_pieces.clear()
		var piece := PackedVector2Array()
		for point in line:
			if bodies.any(func(body: Rect2) -> bool: return body.has_point(point)):
				_pieces.append(piece)
				piece = PackedVector2Array()
			else:
				piece.append(point - plate.position)
		_pieces.append(piece)
		_wide = maxf(wide, 1.5)
		show()
		queue_redraw()

	func _draw() -> void:
		for piece in _pieces:
			if piece.size() > 1:
				draw_polyline(piece, Color(AttackRing.EDGE_COLOUR, 0.8), _wide * 2.4, true)
				draw_polyline(piece, AttackRing.COLOUR, _wide, true)
