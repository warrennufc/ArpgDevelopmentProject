class_name UiLook
extends RefCounted
## The one look of the interface (docs/design/specs/0013-the-interface.md): colours, letters
## and the frames of bog oak, black iron and bronze. Every piece of it draws from here.

const TITLE_FONT := preload("res://assets/fonts/Metamorphous-Regular.ttf")
const TEXT_FONT := preload("res://assets/fonts/Alegreya-Variable.ttf")

const TEXT := Color("dccfb4")
const QUIET := Color("a3977f")
const BRONZE := Color("b98f4c")
const BRIGHT := Color("f1dfb0")
const GROUND := Color(0.043, 0.037, 0.033, 0.95)
const HOLLOW := Color(0.022, 0.019, 0.018, 1.0)
const LINE := Color(0.72, 0.56, 0.3, 0.28)
## Life is the dark of blood, well away from the red of enemy warnings (#E0352B).
const BLOOD := Color("7d1410")
const BARRIER := Color("7fb4d9")
const BETTER := Color("8fc46a")
const WORSE := Color("d9786a")

## By [enum GearItem.Rarity] (M: white, blue, yellow, deep amber-gold).
const RARITY: Array[Color] = [Color("e6e0d2"), Color("86a9f5"), Color("f0d35a"), Color("dc9226")]
const ELEMENT := {
	"physical": Color("aebccb"),
	"fire": Color("e0702c"),
	"frost": Color("7cc0ec"),
	"lightning": Color("b6a4f4"),
	"chaos": Color("b265d1"),
	"": Color("c3a066"),
	null: Color("c3a066")
}

static var _fonts := {}
static var _pictures := {}


## The reading letters in a weight, with figures that all stand on the line and take the
## same room, so numbers in a column line up and do not jitter as they change.
static func text_font(weight := 500) -> Font:
	if not _fonts.has(weight):
		var font := FontVariation.new()
		font.base_font = TEXT_FONT
		var server := TextServerManager.get_primary_interface()
		font.variation_opentype = {server.name_to_tag("wght"): weight}
		font.opentype_features = {server.name_to_tag("lnum"): 1, server.name_to_tag("tnum"): 1}
		_fonts[weight] = font
	return _fonts[weight]


static func frame(name: String) -> Texture2D:
	return picture("res://assets/ui/frames/%s.png" % name)


static func picture(path: String) -> Texture2D:
	if not _pictures.has(path):
		_pictures[path] = load(path)
	return _pictures[path]


## Draws a frame whose corners keep their size, [param corner] px wide on screen.
static func draw_frame(
	on: CanvasItem, name: String, rect: Rect2, cut: float, corner: float, tint := Color.WHITE
) -> void:
	var texture := frame(name)
	var size := texture.get_size()
	var from_x := [0.0, cut, size.x - cut, size.x]
	var from_y := [0.0, cut, size.y - cut, size.y]
	var to_x := [rect.position.x, rect.position.x + corner, rect.end.x - corner, rect.end.x]
	var to_y := [rect.position.y, rect.position.y + corner, rect.end.y - corner, rect.end.y]
	for column in 3:
		for row in 3:
			if column == 1 and row == 1 and name != "button":
				continue
			var to := Rect2(to_x[column], to_y[row], 0, 0)
			to.end = Vector2(to_x[column + 1], to_y[row + 1])
			var from := Rect2(from_x[column], from_y[row], 0, 0)
			from.end = Vector2(from_x[column + 1], from_y[row + 1])
			on.draw_texture_rect_region(texture, to, from, tint)


static func label(text: String, size := 18, color := TEXT, weight := 500, title := false) -> Label:
	var made := Label.new()
	made.text = text
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_theme_font_override("font", TITLE_FONT if title else text_font(weight))
	made.add_theme_font_size_override("font_size", size)
	made.add_theme_color_override("font_color", color)
	return made


## A label that stays readable over the world: a soft dark edge, no plate.
static func world_label(text: String, size := 18, color := TEXT, title := false) -> Label:
	var made := label(text, size, color, 600, title)
	made.add_theme_constant_override("outline_size", 6)
	made.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	return made


static func write(
	on: CanvasItem,
	at: Vector2,
	text: String,
	size: int,
	color: Color,
	font: Font = null,
	outline := 0
) -> void:
	var with := font if font else text_font(700)
	var width := with.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var from := at - Vector2(width / 2.0, 0)
	if outline > 0:
		on.draw_string_outline(
			with, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, 0.85)
		)
	on.draw_string(with, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## 1286 as "1,286".
static func thousands(value: int) -> String:
	var text := str(value)
	var at := text.length() - 3
	while at > 0:
		text = text.insert(at, ",")
		at -= 3
	return text


static func rarity_hex(rarity: int) -> String:
	return RARITY[rarity].to_html(false)
