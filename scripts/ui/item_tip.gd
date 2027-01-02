class_name ItemTip
extends PanelContainer
## What a player reads when he points at an item (spec 0010, rule 13): on top whether it
## makes him stronger or safer, then its lines, each with what it gains or loses against
## the one he wears. With Alt held, every rolled line also shows its tier and range.

const WIDE := 372.0
## Stats neither of the two totals counts: they get a hollow mark (rule 13).
const NOT_COUNTED: Array[String] = [
	"life_regen_pct",
	"life_on_hit_pct",
	"move_speed_pct",
	"cooldown_recovery_pct",
	"skill_level",
	"stagger_pct",
	"projectile_speed_pct",
	"dot_damage_pct",
	"item_rarity_pct",
	"momentum",
	"steady_aim",
	"reaction_damage_pct",
	"mana_barrier_recharge_pct"
]
const HAIR := 0.004
const NO_CHANGE := "no change"

var _lines := VBoxContainer.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.035, 0.03, 0.028, 0.97)
	box.border_color = UiLook.BRONZE.darkened(0.35)
	box.set_border_width_all(1)
	box.set_content_margin_all(18)
	box.shadow_color = Color(0, 0, 0, 0.6)
	box.shadow_size = 14
	add_theme_stylebox_override("panel", box)
	_lines.add_theme_constant_override("separation", 3)
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lines)


## Shows [param item]. With [param sheet] it is weighed against what is worn at
## [param place]; without, it is the worn one itself, as it stands.
func show_item(item: GearItem, sheet: HeroSheet, place := "", details := false) -> void:
	for old in _lines.get_children():
		_lines.remove_child(old)
		old.free()
	custom_minimum_size.x = WIDE
	var color := UiLook.RARITY[item.rarity]
	if place == "":
		_add(UiLook.label("Worn now", 16, UiLook.QUIET))
	_add(_wrapped(item.title(), 25, color, true))
	_add(UiLook.label(item.kind_line(), 17, color.lerp(UiLook.QUIET, 0.45)))
	var changes := {}
	if sheet != null and place != "":
		changes = changes_from(sheet, item, place)
		_rule()
		var places := sheet.places_for(item)
		var both_full := places.all(func(at: String) -> bool: return sheet.worn.get(at) != null)
		# Two full fingers: he reads what each would come to, the better one first.
		for at: String in places if places.size() > 1 and both_full else [place]:
			if places.size() > 1 and both_full:
				_add(UiLook.label("Instead of %s" % sheet.worn[at].title(), 16, UiLook.TEXT))
			_add_totals(sheet, item, at)
	_rule()
	_add_main_lines(item, changes)
	_add_rolled_lines(item, changes, details)
	for stat: String in lost(item, changes):
		_row(GearItem.NAMES[stat], stat, changes[stat], UiLook.QUIET)
	var refusal := sheet.refusal(item) if sheet != null else ""
	if refusal != "":
		_add(_gap(4))
		_add(UiLook.label(refusal, 18, UiLook.WORSE, 700))
	reset_size()


## New minus worn for every stat either of them gives, both hands counted together.
static func changes_from(sheet: HeroSheet, item: GearItem, place: String) -> Dictionary:
	var found := item.stats()
	for changing: String in sheet.with_item(item, place):
		var old := sheet.worn.get(changing) as GearItem
		if old == null:
			continue
		var stats := old.stats()
		for stat: String in stats:
			found[stat] = found.get(stat, 0.0) - stats[stat]
	return found


## The worn one's stats that the new one does not have at all.
static func lost(item: GearItem, changes: Dictionary) -> Array:
	var mine := item.stats()
	return changes.keys().filter(
		func(stat: String) -> bool: return not mine.has(stat) and absf(changes[stat]) > HAIR
	)


## Change of a total in whole percent, as shown.
static func percent_change(new: float, old: float) -> int:
	return roundi((new / maxf(old, 0.001) - 1.0) * 100.0)


static func in_percent(change: int) -> String:
	return NO_CHANGE if change == 0 else signed(change) + "%"


## Against an empty hand a share says nothing, so there the damage itself is shown.
static func damage_change(then: HeroTotals, now: HeroTotals) -> String:
	if now.weapon == null and then.weapon != null:
		return signed(roundi(then.damage_total() - now.damage_total()))
	return in_percent(percent_change(then.damage_total(), now.damage_total()))


static func signed(value: float) -> String:
	return ("+" if value > 0.0 else "\u2212") + GearItem.number(absf(value))


func _add(line: Control) -> void:
	_lines.add_child(line)


func _gap(high: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = high
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


func _rule() -> void:
	var rule := TextureRect.new()
	rule.texture = UiLook.frame("rule")
	rule.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rule.custom_minimum_size = Vector2(WIDE - 36.0, 22)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add(rule)


func _wrapped(text: String, font_size: int, color: Color, title := false) -> Label:
	var made := UiLook.label(text, font_size, color, 500, title)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.custom_minimum_size.x = 60
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return made


func _add_totals(sheet: HeroSheet, item: GearItem, place: String) -> void:
	var now := sheet.totals()
	var then := sheet.totals(sheet.with_item(item, place))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for total: Array in [
		["Damage", damage_change(then, now)],
		["Toughness", in_percent(percent_change(then.toughness_total(), now.toughness_total()))]
	]:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", -4)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var words: String = total[1]
		var change := 0 if words == NO_CHANGE else 1 if words.begins_with("+") else -1
		box.add_child(UiLook.label(total[0], 16, UiLook.QUIET))
		box.add_child(UiLook.label(words, 27 if change != 0 else 22, _color(change), 700))
		row.add_child(box)
	_add(row)


func _add_main_lines(item: GearItem, changes: Dictionary) -> void:
	var stats := item.stats()
	if item.is_weapon():
		var hit := item.damage()
		var words := "%d\u2013%d Damage" % [roundi(hit.x), roundi(hit.y)]
		_row(words, "damage", changes.get("damage", 0.0), UiLook.BRIGHT, 22)
		var crit := "%s%% Critical Strike Chance" % GearItem.number(stats["crit_base"])
		_row(crit, "crit_base", changes.get("crit_base", 0.0), UiLook.TEXT)
	for stat: String in GearItem.DEFENCES:
		if item.implicit.has(stat):
			var words := "%d %s" % [roundi(stats[stat]), GearItem.WORDS[stat].trim_prefix("+# ")]
			_row(words, stat, changes.get(stat, 0.0), UiLook.BRIGHT, 22)
	for stat: String in item.implicit:
		if stat not in GearItem.DEFENCES:
			var words := GearItem.line_for(stat, item.implicit[stat])
			_row(words, stat, changes.get(stat, 0.0), UiLook.TEXT)


func _add_rolled_lines(item: GearItem, changes: Dictionary, details: bool) -> void:
	if not item.mods.is_empty():
		_add(_gap(6))
	var said := []
	for mod in item.mods:
		var id: String = mod["id"]
		var stat := id.trim_suffix("_flat")
		if id.begins_with("added_"):
			stat = "" if item.is_weapon() else "added"
		elif item.implicit.has(stat):
			stat = ""  # already said on the line above
		var words := GearItem.line_for(id, mod["value"], SkillBook.tree_name(mod.get("tree", "")))
		if details:
			var reach := GearItem.range_of(mod, item.slot())
			words += (
				"  (tier %d: %s to %s)"
				% [mod["tier"], GearItem.number(reach.x), GearItem.number(reach.y)]
			)
		# Two added damages are one sum, whose change stands once.
		var change: float = changes.get(stat, 0.0) if stat not in said else 0.0
		said.append(stat)
		_row(words, stat, change, UiLook.RARITY[GearItem.Rarity.MAGIC].lerp(UiLook.TEXT, 0.5))


func _row(words: String, stat: String, change: float, color: Color, font_size := 18) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mark := Mark.new()
	mark.hollow = stat in NOT_COUNTED
	mark.color = color
	row.add_child(mark)
	row.add_child(_wrapped(words, font_size, color))
	if absf(change) > HAIR:
		var number := UiLook.label(signed(change), 18, _color(change), 700)
		number.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(number)
	_add(row)


static func _color(change: float) -> Color:
	if absf(change) <= HAIR:
		return UiLook.QUIET
	return UiLook.BETTER if change > 0.0 else UiLook.WORSE


## The small diamond before a line; hollow when no total counts it.
class Mark:
	extends Control
	var hollow := false
	var color := Color.WHITE

	func _init() -> void:
		custom_minimum_size = Vector2(9, 24)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var at := Vector2(4.5, 13)
		var points := PackedVector2Array(
			[at + Vector2(0, -4), at + Vector2(4, 0), at + Vector2(0, 4), at + Vector2(-4, 0)]
		)
		if hollow:
			points.append(points[0])
			draw_polyline(points, Color(color, 0.8), 1.2, true)
		else:
			draw_colored_polygon(points, Color(color, 0.8))
