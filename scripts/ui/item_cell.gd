class_name ItemCell
extends Control
## One place for an item, in the bag or on the hero. Rarity shows twice, as the colour of
## the edge and of the ground, and both stay quiet so that the item itself is seen first.

signal pointed(cell: ItemCell)
signal left(cell: ItemCell)
## Right click, or a double click.
signal used(cell: ItemCell)
## Ctrl and click: out of the bag with it.
signal thrown_out(cell: ItemCell)
signal swapped(from: ItemCell, to: ItemCell)

const CUT := 20.0
const EDGE := 9.0
const ARMOUR: Array[String] = ["head", "chest", "gloves", "boots"]
## Faint picture of what belongs on an empty place of the hero.
const GHOSTS := {
	"head": "head_plate",
	"chest": "chest_plate",
	"gloves": "gloves_plate",
	"boots": "boots_plate",
	"belt": "belt",
	"amulet": "amulet",
	"ring_1": "ring",
	"ring_2": "ring",
	"main_hand": "one_hand_axe",
	"off_hand": "shield"
}

var item: GearItem
## Where on the hero this is, or the number of the bag place.
var place := ""
var index := -1
var refused := false
## The other hand of a two-handed weapon: shown, but nothing of its own.
var shadow := false
var is_pointed := false


func _init(wide := 62.0, high := 82.0) -> void:
	size = Vector2(wide, high)
	custom_minimum_size = size
	mouse_entered.connect(_point.bind(true))
	mouse_exited.connect(_point.bind(false))


func show_item(what: GearItem, cannot_wear := false, other_hand := false) -> void:
	item = what
	refused = cannot_wear
	shadow = other_hand
	queue_redraw()


## Every item picture at once, so that the bag does not stall the fight when it first opens.
static func load_pictures() -> void:
	var item := GearItem.new()
	for base: Dictionary in GearTables.bases().values():
		item.base = base
		picture_of(item)


static func picture_of(what: GearItem) -> Texture2D:
	var name := what.slot()
	if name in ARMOUR:
		name += "_" + String(what.base.get("main_material", what.base["material"]))
	elif name == "ring" and what.base["gem_colour"] != "red":
		name += "_" + String(what.base["gem_colour"])
	return UiLook.picture("res://assets/ui/items/%s.png" % name)


func _point(on: bool) -> void:
	is_pointed = on
	queue_redraw()
	(pointed if on else left).emit(self)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or item == null or shadow:
		return
	if click.button_index == MOUSE_BUTTON_RIGHT or click.double_click:
		accept_event()
		used.emit(self)
	elif click.button_index == MOUSE_BUTTON_LEFT and click.ctrl_pressed:
		accept_event()
		thrown_out.emit(self)


func _get_drag_data(_at: Vector2) -> Variant:
	if item == null or shadow:
		return null
	var held := TextureRect.new()
	held.texture = picture_of(item)
	held.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	held.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	held.size = size
	held.position = -size / 2.0
	var hand := Control.new()
	hand.add_child(held)
	set_drag_preview(hand)
	left.emit(self)
	return self


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is ItemCell


func _drop_data(_at: Vector2, data: Variant) -> void:
	swapped.emit(data as ItemCell, self)


func _draw() -> void:
	var inside := Rect2(Vector2.ZERO, size).grow(-EDGE * 0.6)
	draw_rect(inside, UiLook.HOLLOW)
	var tint := Color(0.5, 0.45, 0.4)
	if item:
		var color := UiLook.RARITY[item.rarity]
		if item.rarity != GearItem.Rarity.COMMON:
			var low := Color(color, 0.34)
			var high := Color(color.darkened(0.55), 0.18)
			draw_polygon(
				[
					inside.position,
					Vector2(inside.end.x, inside.position.y),
					inside.end,
					Vector2(inside.position.x, inside.end.y)
				],
				[high, high, low, low]
			)
			tint = color.lerp(Color(0.6, 0.55, 0.5), 0.15)
		else:
			tint = Color(0.78, 0.76, 0.72)
		_draw_picture(picture_of(item), inside, Color(1, 1, 1, 0.28 if shadow else 1.0))
		if refused:
			draw_rect(inside, Color(0.45, 0.04, 0.02, 0.32))
	elif place != "":
		var ghost := UiLook.picture("res://assets/ui/items/%s.png" % GHOSTS[place])
		_draw_picture(ghost, inside, Color(0.35, 0.32, 0.28, 0.28))
	if is_pointed:
		draw_rect(inside, Color(1.0, 0.92, 0.75, 0.1))
		tint = tint.lightened(0.45)
	UiLook.draw_frame(self, "cell", Rect2(Vector2.ZERO, size), CUT, EDGE, tint)


func _draw_picture(texture: Texture2D, inside: Rect2, tint: Color) -> void:
	var room := inside.grow(-2.0)
	var drawn := texture.get_size()
	drawn *= minf(room.size.x / drawn.x, room.size.y / drawn.y)
	draw_texture_rect(texture, Rect2(room.get_center() - drawn / 2.0, drawn), false, tint)
