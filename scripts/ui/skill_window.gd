class_name SkillWindow
extends UiPanel
## The skill trees (K): one dark board with the three trees of the class side by side. What
## is learned stands on a lit path, the next step is marked, the rest waits in the dark.
## Click to spend a point. Point at a learned skill and press a skill key, or drag it, to
## put it on the bar.

signal said(words: String)

const SIZE := Vector2(1560, 1036)
const COLUMN := 490.0
const CORE_Y := 82.0
## Where the way from the core skill parts for the three trees.
const FORK_Y := 152.0
const FIRST_Y := 332.0
const ROW := 146.0
## Side steps of two and of three skills on one row, from the middle of their tree.
const SPREAD := {1: [0.0], 2: [-88.0, 88.0], 3: [-140.0, 140.0, 0.0]}
const GROUND_MIDDLE := Color(0.058, 0.05, 0.044, 1.0)
const DARK := Color(0.2, 0.17, 0.14)

var book: SkillBook
var nodes := {}

var _board := Control.new()
var _tip := SkillTip.new()
var _pointed: SkillNode
var _points := UiLook.label("", 24, UiLook.BRIGHT, 700)
var _bar: Array[BarPlace] = []


func _init() -> void:
	super()
	solid = 1.0
	size = SIZE
	_board.size = SIZE
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_board)
	var title := UiLook.label("Skills", 32, UiLook.BRIGHT, 500, true)
	title.position = Vector2(64, 32)
	add_child(title)
	_points.position = Vector2(66, 76)
	add_child(_points)
	for i in SkillBook.SLOTS:
		var place := BarPlace.new()
		place.number = i
		place.position = Vector2(SIZE.x - 48 - (SkillBook.SLOTS - i) * 78, 30)
		place.dropped.connect(_put_on_bar)
		_bar.append(place)
		add_child(place)
	_tip.top_level = true
	_tip.visible = false
	_tip.z_index = 10
	add_child(_tip)
	visibility_changed.connect(_forget_pointed)


func show_book(of: SkillBook) -> void:
	if book == of:
		return
	if book != null:
		book.changed.disconnect(refresh)
	book = of
	book.changed.connect(refresh)
	for old in _board.get_children():
		_board.remove_child(old)
		old.free()
	nodes.clear()
	_add_node(book.core(), Vector2(SIZE.x / 2, CORE_Y))
	for column in book.trees.size():
		_add_tree(book.trees[column]["id"], tree_x(column))
	refresh()


func show_scheme(scheme: Player.ControlScheme) -> void:
	for i in _bar.size():
		_bar[i].slot.show_key(ActionBar.KEYS[scheme][i])


func _process(_delta: float) -> void:
	if _tip.visible:
		_place_tip()


func refresh() -> void:
	var left := book.points_left()
	_points.text = (
		"%d point%s to spend" % [left, "" if left == 1 else "s"]
		if left > 0
		else "No points to spend"
	)
	_points.add_theme_color_override("font_color", UiLook.BRIGHT if left > 0 else UiLook.QUIET)
	for node: SkillNode in nodes.values():
		node.queue_redraw()
	for i in _bar.size():
		var id := book.bar[i]
		_bar[i].slot.show_skill(
			book.hero_class, int(book.skills[id]["picture"]) if id != &"" else -1
		)
	queue_redraw()
	_show_tip()


static func tree_x(column: int) -> float:
	return SIZE.x / 2.0 + (column - 1) * COLUMN


## Puts the pointed skill on the bar; false when there is none to put.
func put_pointed_on_bar(place: int) -> bool:
	if _pointed == null or not is_visible_in_tree():
		return false
	_put_on_bar(_pointed.id, place)
	return true


func _put_on_bar(id: StringName, place: int) -> void:
	if not book.put_on_bar(id, place):
		var passive: bool = book.skills[id]["kind"] == "passive"
		said.emit("Always at work, needs no key" if passive else "Learn it first")


func _add_tree(tree: String, x: float) -> void:
	var rows := {}
	for skill: Dictionary in book.of_tree(tree):
		rows.get_or_add(int(skill["tier"]), []).append(skill)
	for tier: int in rows:
		var row: Array = rows[tier]
		for i in row.size():
			var aside: float = SPREAD[row.size()][i]
			_add_node(row[i], Vector2(x + aside, row_y(tier) + (18.0 if tier == 5 else 0.0)))


static func row_y(tier: int) -> float:
	return FIRST_Y + (tier - 1) * ROW


func _add_node(skill: Dictionary, at: Vector2) -> void:
	var node := SkillNode.new(book, StringName(skill["id"]))
	node.position = at - node.size / 2.0
	node.pointed.connect(_on_pointed)
	node.left.connect(_on_left)
	node.bought.connect(_on_bought)
	node.right_clicked.connect(_on_right_clicked)
	_board.add_child(node)
	nodes[node.id] = node


func _on_bought(node: SkillNode) -> void:
	if not book.spend(node.id):
		said.emit(book.refusal(node.id))


func _on_right_clicked(node: SkillNode) -> void:
	_put_on_bar(node.id, ActionBar.KEYS[Player.ControlScheme.WASD_MOUSE_AIM].find("right"))


func _on_pointed(node: SkillNode) -> void:
	_pointed = node
	_show_tip()


func _on_left(node: SkillNode) -> void:
	if _pointed == node:
		_forget_pointed()


func _forget_pointed() -> void:
	_pointed = null
	_show_tip()


func _show_tip() -> void:
	_tip.visible = _pointed != null and is_visible_in_tree()
	if not _tip.visible:
		return
	_tip.show_skill(book, _pointed.id)
	_place_tip()


## Every frame, because wrapped lines only know their height a frame later.
func _place_tip() -> void:
	_tip.reset_size()
	var at := _pointed.get_global_rect()
	var room := get_viewport_rect().size
	var x := at.end.x + 16.0
	if x + _tip.size.x > room.x - 10.0:
		x = at.position.x - 16.0 - _tip.size.x
	_tip.global_position = Vector2(
		x, clampf(at.position.y - 20.0, 10.0, room.y - _tip.size.y - 10.0)
	)


func _draw() -> void:
	super()
	if book == null:
		return
	for column in book.trees.size():
		var tree: Dictionary = book.trees[column]
		_draw_tree(tree, tree_x(column))


## The spine of a tree with its gates, and a branch from each gate to the skills it opens.
func _draw_tree(tree: Dictionary, x: float) -> void:
	var spent := book.points_in(tree["id"])
	var from := Vector2(SIZE.x / 2, CORE_Y)
	var name_at := Vector2(x, 206)
	var root := Vector2(x, row_y(1) - 76)
	_draw_path([from, Vector2(from.x, FORK_Y), Vector2(x, FORK_Y), root], spent > 0)
	for side: float in [-1.0, 1.0]:
		var end := name_at + Vector2(side * 190, 0)
		draw_polygon(
			[
				end - Vector2(0, 30),
				name_at - Vector2(0, 30),
				name_at + Vector2(0, 28),
				end + Vector2(0, 28)
			],
			[
				Color(0.045, 0.039, 0.035, 0),
				GROUND_MIDDLE,
				GROUND_MIDDLE,
				Color(0.045, 0.039, 0.035, 0)
			]
		)
	UiLook.write(self, name_at, tree["name"], 27, UiLook.BRIGHT, UiLook.TITLE_FONT)
	var under := "%s" % tree["line"]
	UiLook.write(self, name_at + Vector2(0, 23), under, 16, UiLook.QUIET, UiLook.text_font(500))
	for tier in range(1, 6):
		var gate := Vector2(x, row_y(tier) - 76)
		var open := spent >= book.points_to_open(tier)
		if tier > 1:
			_draw_path([Vector2(x, row_y(tier - 1) - 76), gate], open)
		for skill: Dictionary in book.of_tree(tree["id"]):
			if int(skill["tier"]) == tier:
				var node: SkillNode = nodes[StringName(skill["id"])]
				var to := node.middle()
				_draw_path([gate, Vector2(to.x, gate.y + 14), to], book.rank(node.id) > 0)
	for tier in range(1, 6):
		var needed := book.points_to_open(tier)
		_draw_gate(Vector2(x, row_y(tier) - 76), spent >= needed, needed, spent)


func _draw_path(points: Array, lit: bool) -> void:
	var path := PackedVector2Array(points)
	draw_polyline(path, Color(0, 0, 0, 0.6), 8.0, true)
	draw_polyline(path, UiLook.BRONZE if lit else DARK, 3.0, true)
	if lit:
		draw_polyline(path, Color(UiLook.BRIGHT, 0.16), 10.0, true)


func _draw_gate(at: Vector2, open: bool, needed: int, spent: int) -> void:
	var half := 17.0 if needed > 0 else 9.0
	var diamond := PackedVector2Array(
		[at - Vector2(0, half), at + Vector2(half, 0), at + Vector2(0, half), at - Vector2(half, 0)]
	)
	draw_colored_polygon(diamond, Color("2a2018") if open else Color("100d0b"))
	diamond.append(diamond[0])
	draw_polyline(diamond, UiLook.BRONZE if open else DARK.lightened(0.15), 2.0, true)
	if needed > 0:
		if open:
			draw_polyline(
				[at + Vector2(-5, 0), at + Vector2(-1, 4), at + Vector2(6, -5)],
				UiLook.BRIGHT,
				2.0,
				true
			)
		else:
			UiLook.write(self, at + Vector2(0, 5), str(needed), 15, UiLook.TEXT)
			var bar := Rect2(at + Vector2(-22, 21), Vector2(44, 3))
			draw_rect(bar, Color(0, 0, 0, 0.8))
			draw_rect(
				Rect2(bar.position, bar.size * Vector2(float(spent) / needed, 1)), UiLook.BRONZE
			)


## One of the five places of the skill bar, to drop a skill on.
class BarPlace:
	extends Control
	signal dropped(id: StringName, place: int)
	var number := 0
	var slot := SkillSlot.new()

	func _init() -> void:
		size = Vector2(70, 70)
		slot.size = size
		add_child(slot)

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is StringName

	func _drop_data(_at: Vector2, data: Variant) -> void:
		dropped.emit(data, number)
