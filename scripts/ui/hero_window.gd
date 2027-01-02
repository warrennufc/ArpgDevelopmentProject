class_name HeroWindow
extends UiPanel
## The hero and his bag (I): himself in the middle of what he wears, the two totals under
## him, and forty places below. The fight goes on behind it.

signal said(words: String)
## An item of the bag is to go on the ground ([GroundLoot] has the ground, so the hud decides).
signal thrown_out(bag_place: int)

const SIZE := Vector2(748, 1034)
const PAD := 40.0
const CELL := Vector2(64, 84)
const WORN_CELL := Vector2(78, 100)
const COLUMNS := 10
## Places on his left and on his right, from the top; the hands hold the lowest row.
const LEFT: Array[String] = ["head", "chest", "gloves", "main_hand"]
const RIGHT: Array[String] = ["amulet", "belt", "boots", "off_hand"]
const RINGS: Array[String] = ["ring_1", "ring_2"]
const NAMES := {"strength": "Strength", "agility": "Agility", "intellect": "Intellect"}

var sheet: HeroSheet
var figure := HeroFigure.new()
var worn_cells := {}
var bag_cells: Array[ItemCell] = []

var _tips: Array[ItemTip] = []
var _pointed: ItemCell
var _dragged: ItemCell
var _stale := false
var _title := UiLook.label("", 32, UiLook.BRIGHT, 500, true)
var _under := UiLook.label("", 18, UiLook.QUIET)
var _damage := UiLook.label("", 30, UiLook.BRIGHT, 700)
var _toughness := UiLook.label("", 30, UiLook.BRIGHT, 700)
var _life := UiLook.label("", 30, UiLook.BRIGHT, 700)
var _purse := UiLook.label("", 20, UiLook.BRIGHT, 700)
var _places := UiLook.label("", 17, UiLook.QUIET)
var _details := StatsPanel.new()
var _alt := false


func _init() -> void:
	super()
	size = SIZE
	_add_at(_title, Vector2(PAD, 26), Vector2(SIZE.x - PAD * 2, 44), HORIZONTAL_ALIGNMENT_CENTER)
	_add_at(_under, Vector2(PAD, 68), Vector2(SIZE.x - PAD * 2, 24), HORIZONTAL_ALIGNMENT_CENTER)
	figure.position = Vector2(150, 96)
	figure.size = Vector2(SIZE.x - 300, 436)
	add_child(figure)
	_add_worn_cells()
	_add_totals(548.0)
	_add_bag(632.0)
	_add_at(_purse, Vector2(PAD + 44, 984), Vector2(320, 30), HORIZONTAL_ALIGNMENT_LEFT)
	_add_at(_places, Vector2(SIZE.x / 2 - 90, 986), Vector2(180, 28), HORIZONTAL_ALIGNMENT_CENTER)
	_add_button("Sort", Vector2(SIZE.x - PAD - 96, 980), 96, func() -> void: sheet.sort_bag())
	_add_button("Stats", Vector2(SIZE.x / 2 - 48, 496), 96, _toggle_details)
	_details.position = Vector2(-StatsPanel.WIDE + 8, 0)
	_details.visible = false
	add_child(_details)
	for i in 3:
		var tip := ItemTip.new()
		tip.top_level = true
		tip.visible = false
		tip.z_index = 10
		_tips.append(tip)
		add_child(tip)
	visibility_changed.connect(_refresh_if_stale)
	visibility_changed.connect(_forget_pointed)


func show_sheet(of: HeroSheet) -> void:
	if sheet != null and sheet.changed.is_connected(_on_changed):
		sheet.changed.disconnect(_on_changed)
	sheet = of
	sheet.changed.connect(_on_changed)
	refresh()


## Everything is written anew once a frame at most, and only while somebody reads it: a pack
## that dies at one blow changes the sheet a dozen times on one tick.
func _on_changed() -> void:
	_stale = true


func _refresh_if_stale() -> void:
	if _stale and is_visible_in_tree():
		refresh()


func refresh() -> void:
	_stale = false
	_title.text = "The Stranger"
	# PLACEHOLDER (#474): said here because the vessel shows the fight's own 100 life.
	_under.text = (
		"Level %d %s. A sample: these numbers do not count in the fight yet"
		% [sheet.level, sheet.hero_class.capitalize()]
	)
	var totals := sheet.totals()
	_damage.text = UiLook.thousands(roundi(totals.damage_total()))
	_toughness.text = UiLook.thousands(roundi(totals.toughness_total()))
	_life.text = UiLook.thousands(roundi(totals.life()))
	_purse.text = "%s gold            %d silver" % [UiLook.thousands(sheet.gold), sheet.silver]
	var main := sheet.worn.get("main_hand") as GearItem
	for place: String in worn_cells:
		var item := sheet.worn.get(place) as GearItem
		if place == "off_hand" and item == null and main != null and main.is_two_handed():
			worn_cells[place].show_item(main, false, true)
		else:
			worn_cells[place].show_item(item)
	var full := 0
	for i in bag_cells.size():
		var item := sheet.bag[i] as GearItem
		bag_cells[i].show_item(item, item != null and sheet.refusal(item) != "")
		full += int(item != null)
	_places.text = "%d of %d places" % [full, bag_cells.size()]
	_details.show_totals(totals)
	if figure.is_inside_tree():
		figure.show_body(sheet.body)
		Wardrobe.dress(figure.gear, sheet)
	queue_redraw()
	_show_tips()


func _ready() -> void:
	if sheet:
		figure.show_body(sheet.body)
		Wardrobe.dress(figure.gear, sheet)


func _process(_delta: float) -> void:
	_refresh_if_stale()
	var alt := Input.is_key_pressed(KEY_ALT)
	if alt != _alt:
		_alt = alt
		_show_tips()
	elif _pointed != null:
		_place_tips()


func _draw() -> void:
	super()
	# A pool of light behind him, so that dark clothes still have an outline.
	var middle := Vector2(SIZE.x / 2, 300)
	for i in 14:
		draw_circle(middle + Vector2(0, 30), 190.0 - i * 12.0, Color(0.5, 0.38, 0.24, 0.011))
	for y: float in [540.0, 618.0]:
		draw_rect(Rect2(PAD, y, SIZE.x - PAD * 2, 1), UiLook.LINE)
	for coin: Array in [
		[PAD + 32, Color("d8ab45")], [PAD + 44 + _silver_at() + 31, Color("b9c2cb")]
	]:
		var at := Vector2(coin[0], 1000)
		draw_circle(at, 8.0, Color(coin[1]).darkened(0.45), true, -1, true)
		draw_circle(at - Vector2(0.6, 0.8), 6.4, coin[1], true, -1, true)


## Where the silver coin goes: in the gap after the gold.
func _silver_at() -> float:
	var words := "%s gold" % UiLook.thousands(sheet.gold if sheet else 0)
	return UiLook.text_font(700).get_string_size(words, 0, -1, 20).x


func _add_at(label: Label, at: Vector2, room: Vector2, side: HorizontalAlignment) -> void:
	label.position = at
	label.size = room
	label.horizontal_alignment = side
	add_child(label)


func _add_button(words: String, at: Vector2, wide: float, action: Callable) -> void:
	var button := UiButton.make(words, action, wide)
	button.position = at
	add_child(button)


func _toggle_details() -> void:
	_details.visible = not _details.visible


func _add_worn_cells() -> void:
	for side: Array in [[LEFT, PAD], [RIGHT, SIZE.x - PAD - WORN_CELL.x]]:
		for i in 4:
			_add_worn(side[0][i], Vector2(side[1], 100 + i * 108), WORN_CELL)
	for i in 2:
		var at := Vector2([PAD + 88, SIZE.x - PAD - 88 - 52][i], 464)
		_add_worn(RINGS[i], at, Vector2(52, 68))


func _add_worn(place: String, at: Vector2, room: Vector2) -> void:
	var cell := _add_cell(at, room)
	cell.place = place
	worn_cells[place] = cell


func _add_bag(top: float) -> void:
	var gap := (SIZE.x - PAD * 2 - CELL.x * COLUMNS) / (COLUMNS - 1.0)
	for i in HeroSheet.BAG_PLACES:
		var at := Vector2(i % COLUMNS, floori(i / float(COLUMNS)))
		var cell := _add_cell(Vector2(PAD, top) + at * (CELL + Vector2(gap, 2)), CELL)
		cell.index = i
		bag_cells.append(cell)


func _add_cell(at: Vector2, room: Vector2) -> ItemCell:
	var cell := ItemCell.new(room.x, room.y)
	cell.position = at
	cell.pointed.connect(_on_pointed)
	cell.left.connect(_on_left)
	cell.used.connect(_on_used)
	cell.swapped.connect(_on_swapped)
	cell.thrown_out.connect(_on_thrown_out)
	add_child(cell)
	return cell


func _add_totals(y: float) -> void:
	var wide := (SIZE.x - PAD * 2) / 3.0
	for column: Array in [[0, "Damage", _damage], [1, "Life", _life], [2, "Toughness", _toughness]]:
		var at := Vector2(PAD + wide * column[0], y)
		_add_at(column[2], at, Vector2(wide, 36), HORIZONTAL_ALIGNMENT_CENTER)
		var name := UiLook.label(column[1], 17, UiLook.QUIET)
		_add_at(name, at + Vector2(0, 36), Vector2(wide, 24), HORIZONTAL_ALIGNMENT_CENTER)


func _on_pointed(cell: ItemCell) -> void:
	_pointed = cell
	_show_tips()


func _on_left(cell: ItemCell) -> void:
	if _pointed == cell:
		_forget_pointed()


func _forget_pointed() -> void:
	_pointed = null
	_show_tips()


func _on_used(cell: ItemCell) -> void:
	_tell(sheet.take_off(cell.place) if cell.place != "" else sheet.wear_from_bag(cell.index))


## Dragging does the same as a right click, to the place it is let go on.
func _on_swapped(from: ItemCell, to: ItemCell) -> void:
	if from == to:
		return
	if from.index >= 0 and to.index >= 0:
		sheet.move_in_bag(from.index, to.index)
	elif from.index >= 0:
		if to.place in sheet.places_for(from.item):
			_tell(sheet.wear_from_bag(from.index, to.place))
		else:
			_tell("That does not go there")
	elif to.index >= 0:
		if to.item != null and from.place in sheet.places_for(to.item):
			_tell(sheet.wear_from_bag(to.index, from.place))
		else:
			_tell(sheet.take_off(from.place, to.index))


func _on_thrown_out(cell: ItemCell) -> void:
	if cell.index >= 0 and cell.item != null:
		thrown_out.emit(cell.index)


## Let go outside the window, a dragged item falls to the ground.
func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		_dragged = get_viewport().gui_get_drag_data() as ItemCell
	elif what == NOTIFICATION_DRAG_END and _dragged != null:
		var dropped := not is_drag_successful() and is_visible_in_tree()
		if dropped and not Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position()):
			_on_thrown_out(_dragged)
		_dragged = null


func _tell(words: String) -> void:
	if words != "":
		said.emit(words)


## The pointed item, and beside it each worn one it would replace.
func _show_tips() -> void:
	for tip in _tips:
		tip.visible = false
	if _pointed == null or _pointed.item == null or sheet == null or not is_inside_tree():
		return
	if not is_visible_in_tree():
		return
	var item := _pointed.item
	if _pointed.place != "":
		_tips[0].show_item(item, null, "", _alt)
		_tips[0].visible = true
	else:
		var best := sheet.places_for(item)[0]
		_tips[0].show_item(item, sheet, best, _alt)
		_tips[0].visible = true
		var beside := 1
		for old in worn_against(sheet, item):
			_tips[beside].show_item(old, null, "", _alt)
			_tips[beside].visible = true
			beside += 1
	_place_tips()


## What he wears now where the item could go, at most two: both hands or both rings.
static func worn_against(with: HeroSheet, item: GearItem) -> Array[GearItem]:
	var found: Array[GearItem] = []
	for place in with.places_for(item):
		for changing: String in with.with_item(item, place):
			var old := with.worn.get(changing) as GearItem
			if old != null and old not in found:
				found.append(old)
	return found.slice(0, 2)


## Side by side to the left of the pointed cell, never over the edge of the screen. Every
## frame, because wrapped lines only know their height a frame later.
func _place_tips() -> void:
	if _pointed == null:
		return
	var at := _pointed.get_global_rect()
	var x := at.position.x - 12.0
	var floor_y := get_viewport_rect().size.y - 12.0
	for tip in _tips:
		if not tip.visible:
			continue
		tip.reset_size()
		x -= tip.size.x
		tip.global_position = Vector2(maxf(x, 8.0), 0)
		tip.global_position.y = clampf(at.position.y - 30.0, 12.0, maxf(floor_y - tip.size.y, 12.0))
		x -= 10.0


## Everything he is made of, for who wants to know: opened with the Stats button.
class StatsPanel:
	extends UiPanel
	const WIDE := 330.0
	var _rows := VBoxContainer.new()

	func _init() -> void:
		super()
		size = Vector2(WIDE, 748)
		_rows.position = Vector2(36, 40)
		_rows.size = Vector2(WIDE - 72, 600)
		_rows.add_theme_constant_override("separation", 2)
		add_child(_rows)

	func show_totals(totals: HeroTotals) -> void:
		for old in _rows.get_children():
			_rows.remove_child(old)
			old.free()
		_head("Attributes")
		for id in HeroTotals.ATTRIBUTES:
			_row(id.capitalize(), str(roundi(totals.attribute(id))))
		_head("Attack")
		_row("Attacks a second", "%.2f" % totals.attacks_a_second())
		_row("Critical Strike Chance", _percent(totals.crit_chance()))
		_row("Critical Strike Damage", "%d%%" % roundi(totals.crit_damage_pct()))
		_head("Defence")
		_row("Armor", str(roundi(totals.defence("armor"))))
		_row("    of a blow removed", _percent(totals.armor_share()))
		_row("Chance to Dodge", _percent(totals.dodge_share()))
		_row("Chance to Block", _percent(totals.block_share()))
		_row("Mana Barrier", str(roundi(totals.barrier())))
		_head("Resistance")
		for id in HeroTotals.RESISTANCES:
			_row(id.trim_suffix("_res").capitalize(), "%d%%" % roundi(totals.resistance(id)))

	static func _percent(share: float) -> String:
		return "%.1f%%" % (share * 100.0)

	func _head(words: String) -> void:
		var head := UiLook.label(words, 20, UiLook.BRONZE, 500, true)
		head.custom_minimum_size.y = 42
		head.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_rows.add_child(head)

	func _row(words: String, value: String) -> void:
		var row := HBoxContainer.new()
		var name := UiLook.label(words, 18, UiLook.TEXT)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name)
		row.add_child(UiLook.label(value, 18, UiLook.BRIGHT, 700))
		_rows.add_child(row)
