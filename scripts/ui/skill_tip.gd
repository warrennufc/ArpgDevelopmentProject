class_name SkillTip
extends PanelContainer
## What a skill does at the rank a player has, and at the next one.

const WIDE := 380.0
const KINDS := {
	"core": "Core skill", "active": "Skill", "passive": "Passive", "capstone": "Capstone"
}

var _lines := VBoxContainer.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.add_theme_constant_override("separation", 4)
	add_child(_lines)


func show_skill(book: SkillBook, id: StringName) -> void:
	for old in _lines.get_children():
		_lines.remove_child(old)
		old.free()
	var skill: Dictionary = book.skills[id]
	var element: Color = UiLook.ELEMENT[skill.get("element", "")]
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.035, 0.03, 0.028, 0.98)
	box.border_color = element.darkened(0.45)
	box.set_border_width_all(1)
	box.border_width_top = 3
	box.set_content_margin_all(18)
	box.shadow_color = Color(0, 0, 0, 0.6)
	box.shadow_size = 14
	add_theme_stylebox_override("panel", box)
	custom_minimum_size.x = WIDE
	_add(skill["name"], 24, UiLook.BRIGHT, 500, true)
	_add(_what_it_is(skill), 17, element.lerp(UiLook.TEXT, 0.35), 500)
	var rank := book.rank(id)
	var ranks := int(skill["ranks"])
	_gap()
	_add(book.line(id), 19, UiLook.TEXT, 500)
	if rank > 0 and rank < ranks:
		_gap()
		_add("Next rank", 16, UiLook.QUIET, 600)
		_add(book.line(id, rank + 1), 18, UiLook.QUIET.lightened(0.1), 500)
	_gap()
	_add("Rank %d of %d" % [rank, ranks], 17, UiLook.BRONZE, 600)
	var refusal := book.refusal(id)
	if refusal == "":
		_add("Click to spend a point", 17, UiLook.BETTER, 600)
	elif refusal != "Full":
		_add(refusal, 17, UiLook.QUIET if skill["kind"] == "core" else UiLook.WORSE, 600)
	if book.can_go_on_bar(id):
		_add("Press a skill key to put it there", 17, UiLook.QUIET, 500)
	reset_size()


static func _what_it_is(skill: Dictionary) -> String:
	var parts := PackedStringArray([KINDS[skill["kind"]]])
	if skill.get("element", "") not in ["", null]:
		parts.append(String(skill["element"]).capitalize())
	if int(skill.get("cooldown", 0)) > 0:
		parts.append("ready again after %d s" % int(skill["cooldown"]))
	return ", ".join(parts)


func _add(words: String, font_size: int, color: Color, weight: int, title := false) -> void:
	var line := UiLook.label(words, font_size, color, weight, title)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = WIDE - 36.0
	_lines.add_child(line)


func _gap() -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.add_child(gap)
