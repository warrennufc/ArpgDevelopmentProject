class_name ActionBar
extends Control
## The bottom of the fight screen: life at the left end, then the basic attack, the five
## skills and the dodge, with experience under them.

const SLOT := 84.0
const VESSEL := 196.0
const BAR := Vector2(812, 128)
## Middle of the free end of the bar, where the level stands, from the bar's right edge.
const LEVEL_AT := 72.0
const GAP := 6.0
const KEYS := {
	Player.ControlScheme.WASD_MOUSE_AIM: ["right", "Q", "E", "R", "C"],
	Player.ControlScheme.CLICK_TO_MOVE: ["right", "Q", "W", "E", "R"]
}

var vessel := LifeVessel.new()
var basic := SkillSlot.new()
var skills: Array[SkillSlot] = []
var dodge := SkillSlot.new()

var _level := 1
var _xp := 0.0
var _points := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(VESSEL * 0.72 + BAR.x, VESSEL)
	size = custom_minimum_size
	var x := VESSEL + 14.0
	var y := size.y - BAR.y + (BAR.y - SLOT) / 2.0 - 11.0
	basic.show_key("left")
	dodge.show_key("Space")
	for i in HeroSheet.CLASSES.size() + 2:
		skills.append(SkillSlot.new())
	for slot: SkillSlot in [basic] + skills + [dodge]:
		if slot in [skills[0], dodge]:
			x += 14.0
		slot.size = Vector2(SLOT, SLOT)
		slot.position = Vector2(x, y)
		x += SLOT + GAP
		add_child(slot)
	vessel.size = Vector2(VESSEL, VESSEL)
	vessel.position = Vector2(0, size.y - VESSEL)
	add_child(vessel)


func show_scheme(scheme: Player.ControlScheme) -> void:
	for i in skills.size():
		skills[i].show_key(KEYS[scheme][i])


func show_sheet(sheet: HeroSheet) -> void:
	basic.show_skill(sheet.hero_class, SkillSlot.BASIC)
	dodge.show_skill(sheet.hero_class, SkillSlot.DODGE)
	for i in skills.size():
		var id := sheet.skills.bar[i]
		skills[i].show_skill(
			sheet.hero_class, int(sheet.skills.skills[id]["picture"]) if id != &"" else -1
		)
	_level = sheet.level
	_xp = sheet.xp_share
	_points = sheet.skills.points_left()
	queue_redraw()


func _draw() -> void:
	var at := Vector2(VESSEL * 0.72, size.y - BAR.y)
	draw_texture_rect(UiLook.frame("bar"), Rect2(at, BAR), false)
	# Experience runs in the bar's own lower lip.
	var from := at + Vector2(74, BAR.y - 17)
	var width := BAR.x - 124.0
	draw_rect(Rect2(from, Vector2(width, 6)), UiLook.HOLLOW)
	draw_rect(Rect2(from, Vector2(width * _xp, 6)), Color("c9a65a"))
	draw_rect(Rect2(from, Vector2(width * _xp, 2)), Color("f3dea2"))
	for i in range(1, 10):
		draw_rect(Rect2(from + Vector2(width * i / 10.0, 0), Vector2(1, 6)), Color(0, 0, 0, 0.7))
	var level_at := at + Vector2(BAR.x - LEVEL_AT, BAR.y / 2.0)
	UiLook.write(self, level_at - Vector2(0, 16), "Level", 15, UiLook.QUIET, UiLook.text_font(600))
	UiLook.write(self, level_at + Vector2(0, 11), str(_level), 27, UiLook.BRIGHT)
	if _points > 0:
		var tip := at + Vector2(BAR.x - 90, -12)
		UiLook.write(
			self,
			tip,
			"K: %d skill point%s" % [_points, "" if _points == 1 else "s"],
			17,
			UiLook.BRIGHT,
			UiLook.text_font(600),
			6
		)
