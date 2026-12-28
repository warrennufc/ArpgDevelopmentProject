extends "res://tools/world/levels/kilfarrow_folk.gd"
## PLACEHOLDER people of the Thorn Abbey (World & Levels tool, not shipped): the
## fire-keeper and the chandler, whom the hero is to rescue, and the last living sisters
## by the one fire, each a still figure at their own work, until Art and Animation have
## real survivors (issue #187). abbey_people.gd models them. Original work.

const LIVING := preload("res://tools/world/levels/abbey_people.gd")

## The convent's undyed habit, gone grey with a year of smoke.
const HABIT := Color(0.29, 0.26, 0.21)

## Who is who (see ballywrack_folk.gd): abbey_people._hands explains the work.
const ABBEY_LOOKS := {
	"fire_keeper":
	{
		"pose": "kneel",
		"does": "feed_fire",
		"kirtle": RUSSET,
		"head": "nun",
		"veil": Color(0.4, 0.37, 0.3),
		"bare_arms": true,
		"nod": -0.12
	},
	"chandler":
	{
		"pose": "stand",
		"does": "dip",
		"kirtle": Color(0.085, 0.115, 0.165),
		"apron": HIDE,
		"hem": 0.42,
		"head": "coif",
		"hair": "grey",
		"beard": 0.6,
		"bare_arms": true,
		"nod": 0.06
	},
	"infirmarian":
	{
		"pose": "kneel",
		"does": "broth",
		"kirtle": Color(0.4, 0.36, 0.28),
		"head": "nun",
		"nod": 0.05,
		"stoop": 0.3
	},
	"sick_sister":
	{
		"pose": "lie",
		"does": "clasp",
		"kirtle": HABIT,
		"hem": 0.1,
		"head": "coif",
		"hair": "grey",
		"blanket": Color(0.2, 0.065, 0.05)
	},
	"old_sister":
	{
		"pose": "sit",
		"does": "beads",
		"kirtle": HABIT,
		"hem": 0.08,
		"head": "nun",
		"mantle": Color(0.075, 0.07, 0.08),
		"stoop": 0.3
	},
}


func looks() -> Dictionary:
	return ABBEY_LOOKS


func figures() -> GDScript:
	return LIVING


## Everyone the layout's "survivors" names; the abbey is no town and has no "folk".
func build(holder: Node) -> void:
	var cloth := cloth_mat()
	b.save_res(cloth, "folk_cloth")
	for p in b.z["abbey"]["survivors"]:
		_person(holder, p, cloth)


## One who lies on a pallet is as low as the pallet: no standing cylinder at her feet.
func _person(holder: Node, entry: Dictionary, cloth: Material) -> void:
	super(holder, entry, cloth)
	if entry["pose"] != "lie":
		return
	for part in holder.get_node(String(entry["id"])).get_children():
		if part is CollisionShape3D:
			var low := BoxShape3D.new()
			low.size = Vector3(0.7, 0.55, 1.7)
			part.shape = low
			part.position = Vector3(0, 0.275, 0.85)
