class_name SkillSlot
extends Control
## One place on the skill bar: the skill's picture, the key that uses it, a dark hand that
## sweeps away as it gets ready, and a red edge when it was pressed too early.

## Of the frame's own picture (192 px): the opening, and the round one's half width.
const OPENING := 142.0 / 192.0
const REFUSED_SECONDS := 0.35
const READY_SECONDS := 0.3
const SHEET_ACROSS := 6
const SHEET_CELL := 128.0
## Places after the 31 skills on every sheet of pictures.
const BASIC := 31
const DODGE := 32

@export var key := ""
## 0 ready to 1 just used, and the seconds that are left.
var cooling := 0.0
var seconds_left := 0.0

var _sheet: Texture2D
var _cell := -1
var _mouse_key := false
var _refused := 0.0
var _ready_flash := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows a picture of a class's sheet, or an empty place for -1.
func show_skill(hero_class: String, cell: int) -> void:
	_sheet = UiLook.picture("res://assets/ui/skills/%s.png" % hero_class)
	_cell = cell
	queue_redraw()


## The button named on the slot; "left" and "right" draw a mouse instead of a word.
func show_key(name: String) -> void:
	key = name
	_mouse_key = name in ["left", "right"]
	queue_redraw()


func show_cooldown(share: float, seconds: float) -> void:
	if cooling > 0.0 and share <= 0.0:
		_ready_flash = READY_SECONDS
	cooling = share
	seconds_left = seconds


func refuse() -> void:
	_refused = REFUSED_SECONDS


func _process(delta: float) -> void:
	if cooling > 0.0 or _refused > 0.0 or _ready_flash > 0.0:
		_refused -= delta
		_ready_flash -= delta
		queue_redraw()


static func region(cell: int) -> Rect2:
	var at := Vector2(cell % SHEET_ACROSS, floori(cell / float(SHEET_ACROSS)))
	return Rect2(at * SHEET_CELL, Vector2.ONE * SHEET_CELL)


func _draw() -> void:
	var inside := size * OPENING * 1.03
	var rect := Rect2((size - inside) / 2.0, inside)
	draw_rect(rect, UiLook.HOLLOW)
	if _cell >= 0 and _sheet:
		var tint := Color(0.92, 0.9, 0.88) if cooling > 0.0 else Color.WHITE
		draw_texture_rect_region(_sheet, rect, region(_cell), tint)
	if cooling > 0.0:
		_draw_sweep(rect)
	if _ready_flash > 0.0:
		draw_rect(rect, Color(1.0, 0.93, 0.75, 0.55 * _ready_flash / READY_SECONDS))
	if _refused > 0.0:
		draw_rect(rect.grow(-2), Color(0.85, 0.3, 0.22, _refused / REFUSED_SECONDS), false, 5.0)
	draw_texture_rect(UiLook.frame("slot"), Rect2(Vector2.ZERO, size), false)
	if cooling > 0.0:
		var left := "%.1f" % seconds_left if seconds_left < 10.0 else str(ceili(seconds_left))
		UiLook.write(self, size / 2.0 + Vector2(0, 11), left, 30, UiLook.BRIGHT, null, 8)
	_draw_key()


## A dark wedge from twelve o'clock, as much of the square as there is time left.
func _draw_sweep(rect: Rect2) -> void:
	draw_colored_polygon(sweep(rect, cooling), Color(0.0, 0.0, 0.0, 0.5))


static func sweep(rect: Rect2, share: float) -> PackedVector2Array:
	var middle := rect.get_center()
	var points := PackedVector2Array([middle])
	var from := 1.0 - clampf(share, 0.001, 1.0)
	var stops := [from]
	for corner in [0.125, 0.375, 0.625, 0.875]:
		if corner > from:
			stops.append(corner)
	stops.append(1.0)
	for turn: float in stops:
		var way := Vector2.UP.rotated(turn * TAU)
		var reach := maxf(absf(way.x), absf(way.y))
		points.append(middle + way / reach * rect.size / 2.0)
	return points


func _draw_key() -> void:
	if key == "":
		return
	var at := Vector2(size.x / 2.0, size.y - 1.0)
	var text_width := UiLook.text_font(700).get_string_size(key, 0, -1, 17).x
	var wide := 26.0 if _mouse_key else maxf(text_width + 14.0, 24.0)
	var plate := Rect2(at - Vector2(wide / 2.0, 14), Vector2(wide, 23))
	draw_rect(plate, Color(0.05, 0.045, 0.04))
	draw_rect(plate, UiLook.BRONZE.darkened(0.25), false, 1.0)
	if not _mouse_key:
		UiLook.write(self, at + Vector2(0, 3.5), key, 17, UiLook.TEXT)
		return
	var mouse := StyleBoxFlat.new()
	mouse.bg_color = Color(0, 0, 0, 0)
	mouse.border_color = UiLook.TEXT
	mouse.set_border_width_all(1)
	mouse.set_corner_radius_all(6)
	var body := Rect2(at + Vector2(-6, -11), Vector2(12, 17))
	draw_style_box(mouse, body)
	var button := Rect2(body.position + Vector2(1.5, 1.5), Vector2(4.5, 6))
	if key == "right":
		button.position.x += 4.5
	draw_rect(button, UiLook.BRIGHT)
