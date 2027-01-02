class_name SkillNode
extends Control
## One skill on the board: square for what is pressed, round for what always works, and
## the knotted ring for the end of a tree. Its points stand under it.

signal pointed(node: SkillNode)
signal left(node: SkillNode)
signal bought(node: SkillNode)
## Right click: he wants it on the slot of that button.
signal right_clicked(node: SkillNode)

## Frame, its whole side on screen, and the share of it that is open.
const SHAPES := {
	"core": ["slot", 92.0, 142.0 / 192.0],
	"active": ["slot", 84.0, 142.0 / 192.0],
	"passive": ["slot_round", 74.0, 140.0 / 192.0],
	"capstone": ["slot_capstone", 120.0, 164.0 / 256.0]
}
const ROUND_SIDES := 40

var id: StringName
var skill: Dictionary
var book: SkillBook

var _sheet: Texture2D
var _is_pointed := false
## The left button went down here and has not begun a drag.
var _is_pressed := false


func _init(of: SkillBook, skill_id: StringName) -> void:
	book = of
	id = skill_id
	skill = of.skills[skill_id]
	_sheet = UiLook.picture("res://assets/ui/skills/%s.png" % of.hero_class)
	var side: float = SHAPES[skill["kind"]][1]
	size = Vector2(side, side)
	mouse_entered.connect(_point.bind(true))
	mouse_exited.connect(_point.bind(false))


func middle() -> Vector2:
	return position + size / 2.0


func _point(on: bool) -> void:
	_is_pointed = on
	queue_redraw()
	(pointed if on else left).emit(self)


## A point is spent when the button comes up, because a drag to the bar begins with the
## same press, and nothing gives a point back.
func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null:
		return
	if click.button_index == MOUSE_BUTTON_RIGHT and click.pressed:
		accept_event()
		right_clicked.emit(self)
	elif click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		var was_pressed := _is_pressed
		_is_pressed = click.pressed
		if (
			was_pressed
			and not click.pressed
			and Rect2(Vector2.ZERO, size).has_point(click.position)
		):
			bought.emit(self)


func _get_drag_data(_at: Vector2) -> Variant:
	if not book.can_go_on_bar(id):
		return null
	_is_pressed = false
	var hand := Control.new()
	var held := TextureRect.new()
	var cut := AtlasTexture.new()
	cut.atlas = _sheet
	cut.region = SkillSlot.region(int(skill["picture"]))
	held.texture = cut
	held.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	held.size = Vector2(56, 56)
	held.position = -held.size / 2.0
	hand.add_child(held)
	set_drag_preview(hand)
	return id


func _draw() -> void:
	var shape: Array = SHAPES[skill["kind"]]
	var inside: float = size.x * shape[2] * 1.03
	var rect := Rect2((size - Vector2(inside, inside)) / 2.0, Vector2(inside, inside))
	var ranked := book.rank(id) > 0
	var open := book.is_open(id)
	var tint := Color.WHITE
	if not ranked:
		tint = Color(0.5, 0.48, 0.46) if open else Color(0.3, 0.29, 0.28)
	if _is_pointed:
		tint = tint.lightened(0.15)
	var is_round: bool = skill["kind"] in ["passive", "capstone"]
	if is_round:
		_draw_round(rect, tint)
	else:
		draw_texture_rect_region(_sheet, rect, SkillSlot.region(int(skill["picture"])), tint)
	var can_buy := book.refusal(id) == ""
	if can_buy or _is_pointed:
		var glow := Color(UiLook.BRIGHT, 0.9 if _is_pointed else 0.55)
		if is_round:
			draw_arc(size / 2.0, size.x / 2.0 + 2.0, 0, TAU, 48, glow, 2.5, true)
		else:
			draw_rect(Rect2(Vector2.ZERO, size).grow(2), glow, false, 2.5)
	var metal := (
		Color.WHITE if ranked else Color(0.72, 0.7, 0.68) if open else Color(0.4, 0.39, 0.38)
	)
	draw_texture_rect(UiLook.frame(shape[0]), Rect2(Vector2.ZERO, size), false, metal)
	_draw_points(ranked, can_buy)


func _draw_round(rect: Rect2, tint: Color) -> void:
	var cell := SkillSlot.region(int(skill["picture"]))
	var whole := _sheet.get_size()
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in ROUND_SIDES:
		var way := Vector2.from_angle(TAU * i / ROUND_SIDES)
		points.append(rect.get_center() + way * rect.size / 2.0)
		uvs.append((cell.get_center() + way * cell.size * 0.5) / whole)
	draw_colored_polygon(points, tint, uvs, _sheet)


func _draw_points(ranked: bool, can_buy: bool) -> void:
	var at := Vector2(size.x / 2.0, size.y + 4.0)
	var words := "%d/%d" % [book.rank(id), int(skill["ranks"])]
	var plate := Rect2(at - Vector2(19, 11), Vector2(38, 21))
	draw_rect(plate, Color(0.045, 0.04, 0.036))
	draw_rect(plate, UiLook.BRONZE if ranked else UiLook.LINE, false, 1.0)
	var color := UiLook.BRIGHT if ranked or can_buy else UiLook.QUIET.darkened(0.3)
	UiLook.write(self, at + Vector2(0, 5), words, 16, color)
