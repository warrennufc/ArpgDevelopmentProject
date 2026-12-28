extends "res://tools/world/levels/ballywrack_folk.gd"
## PLACEHOLDER people of Kilfarrow (World & Levels tool, not shipped): the watch on the
## two gates, those who tend the dead, the market, the refugees round their fire and the
## keepers, each a still figure at their own work, until Art and Animation have real
## townsfolk (issue #179). kilfarrow_people.gd models them. Original work.

const TOWNSFOLK := preload("res://tools/world/levels/kilfarrow_people.gd")

const WOOLS := {
	"HABIT": Color(0.27, 0.235, 0.185),
	"BLACK": Color(0.052, 0.05, 0.06),
	"DEEP_WOAD": Color(0.085, 0.13, 0.225),
	"WINE": Color(0.23, 0.055, 0.06),
	"MADDER": MADDER,
	"RUSSET": RUSSET,
	"UNDYED": UNDYED,
	"SLATE": SLATE,
	"MOSS": MOSS,
	"SAFFRON": SAFFRON,
}

## Who is who (see ballywrack_folk.gd): kilfarrow_people._hands explains the trades.
const TOWN_LOOKS := {
	"almoner":
	{
		"pose": "stand",
		"does": "alms",
		"kirtle": Color(0.36, 0.32, 0.25),
		"apron": Color(0.075, 0.068, 0.066),
		"hem": 0.07,
		"head": "tonsure",
		"hair": "white",
		"beard": 0.5,
		"stoop": 0.4
	},
	"farrier":
	{
		"pose": "stand",
		"does": "horseshoe",
		"kirtle": UNDYED,
		"apron": HIDE,
		"hem": 0.6,
		"head": "band",
		"hair": "dark",
		"beard": 0.5,
		"bare_arms": true
	},
	"mercer":
	{
		"pose": "stand",
		"does": "cloth",
		"bolt": Color(0.1, 0.18, 0.38),
		"kirtle": Color(0.21, 0.052, 0.042),
		"hat": Color(0.11, 0.15, 0.25),
		"hem": 0.36,
		"head": "chaperon",
		"hair": "grey",
		"beard": 0.4
	},
	"rag_wife":
	{
		"pose": "stand",
		"does": "rags",
		"kirtle": MOSS,
		"mantle": UNDYED,
		"hem": 0.08,
		"head": "veil",
		"stoop": 0.5
	},
	"road_kern":
	{
		"pose": "stand",
		"does": "spear",
		"kirtle": SAFFRON,
		"hem": 0.55,
		"head": "bare",
		"hair": "red",
		"beard": 0.5,
		"mantle": UNDYED
	},
	"gate_guard":
	{
		"pose": "stand",
		"does": "spear",
		"kirtle": Color(0.31, 0.29, 0.25),
		"quilted": true,
		"hem": 0.6,
		"head": "kettle",
		"hair": "dark",
		"beard": 0.4,
		"mantle": Color(0.085, 0.13, 0.225)
	},
	"axeman":
	{
		"pose": "stand",
		"does": "axe",
		"kirtle": Color(0.31, 0.29, 0.25),
		"quilted": true,
		"hem": 0.6,
		"head": "bascinet",
		"hair": "brown",
		"beard": 0.6,
		"mantle": RUSSET
	},
	"alms_guard":
	{
		"pose": "stand",
		"does": "lantern",
		"kirtle": SAFFRON,
		"quilted": true,
		"hem": 0.55,
		"head": "kettle",
		"hair": "brown",
		"beard": 0.3,
		"mantle": MOSS
	},
	"pyre_keeper":
	{
		"pose": "stand",
		"does": "rake",
		"kirtle": SLATE,
		"apron": HIDE,
		"hem": 0.45,
		"head": "hood",
		"hair": "dark",
		"beard": 0.4,
		"stoop": 0.3
	},
	"turf_carrier":
	{
		"pose": "stand",
		"does": "creel",
		"kirtle": Color(0.21, 0.13, 0.075),
		"hem": 0.6,
		"head": "straw",
		"hair": "brown",
		"beard": 0.4,
		"stoop": 0.6
	},
	"sweeper":
	{
		"pose": "stand",
		"does": "broom",
		"kirtle": Color(0.3, 0.075, 0.055),
		"apron": LINEN,
		"hem": 0.1,
		"head": "roll",
		"stoop": 0.35
	},
	"widow":
	{
		"pose": "kneel",
		"does": "pray",
		"kirtle": SLATE,
		"head": "veil",
		"mantle": Color(0.13, 0.115, 0.14),
		"nod": 0.15
	},
	"keener":
	{
		"pose": "stand",
		"does": "keen",
		"kirtle": Color(0.24, 0.23, 0.25),
		"mantle": SLATE,
		"hem": 0.08,
		"head": "bare",
		"hair": "white",
		"nod": -0.32
	},
	"gravedigger":
	{
		"pose": "stand",
		"does": "spade",
		"kirtle": Color(0.15, 0.16, 0.175),
		"hem": 0.6,
		"head": "coif",
		"hair": "grey",
		"beard": 0.7,
		"bare_arms": true,
		"stoop": 0.5
	},
	"water_carrier":
	{
		"pose": "stand",
		"does": "yoke",
		"kirtle": Color(0.12, 0.18, 0.3),
		"apron": LINEN,
		"hem": 0.16,
		"head": "coif",
		"hair": "brown"
	},
	"child":
	{"pose": "stand", "does": "point", "kirtle": LINEN, "hem": 0.45, "head": "bare", "hair": "red"},
	"mother":
	{
		"pose": "stand",
		"does": "lead",
		"kirtle": MOSS,
		"mantle": MADDER,
		"hem": 0.09,
		"head": "roll"
	},
	"led_child":
	{
		"pose": "stand",
		"does": "hold_hand",
		"hold": 1.0,
		"kirtle": UNDYED,
		"hem": 0.4,
		"head": "hood",
		"mantle": RUSSET,
		"hair": "brown"
	},
	"nurse":
	{
		"pose": "sit",
		"does": "baby",
		"kirtle": SLATE,
		"hem": 0.12,
		"head": "roll",
		"mantle": Color(0.23, 0.2, 0.15),
		"nod": 0.2
	},
	"warmer":
	{
		"pose": "sit",
		"does": "warm",
		"kirtle": RUSSET,
		"hem": 0.36,
		"head": "hood",
		"hair": "dark",
		"beard": 0.4,
		"mantle": SLATE
	},
	"harper":
	{
		"pose": "sit",
		"does": "harp",
		"kirtle": Color(0.42, 0.37, 0.28),
		"hem": 0.2,
		"head": "bare",
		"hair": "white",
		"beard": 1.0
	},
	"supper":
	{
		"pose": "stand",
		"does": "bowl",
		"kirtle": UNDYED,
		"mantle": MADDER,
		"hem": 0.1,
		"head": "veil",
		"nod": 0.1
	},
	"sitting_child":
	{"pose": "sit", "does": "knees", "kirtle": UNDYED, "hem": 0.36, "head": "bare", "hair": "red"},
	"buyer":
	{
		"pose": "stand",
		"does": "speak",
		"kirtle": Color(0.23, 0.055, 0.06),
		"hem": 0.42,
		"head": "bare",
		"hair": "brown",
		"beard": 0.4,
		"mantle": MOSS
	},
	"pilgrim":
	{
		"pose": "kneel",
		"does": "staff",
		"kirtle": Color(0.27, 0.235, 0.185),
		"head": "straw",
		"hair": "brown",
		"beard": 0.7,
		"mantle": Color(0.34, 0.3, 0.225)
	},
	"bench_elder":
	{
		"pose": "sit",
		"does": "mether",
		"kirtle": SLATE,
		"hem": 0.34,
		"head": "coif",
		"hair": "white",
		"beard": 0.9,
		"mantle": RUSSET,
		"stoop": 0.4
	},
	"gossip":
	{
		"pose": "sit",
		"does": "speak",
		"kirtle": Color(0.12, 0.18, 0.3),
		"hem": 0.12,
		"head": "roll",
		"mantle": UNDYED
	},
	"greens_wife":
	{
		"pose": "stand",
		"does": "greens",
		"kirtle": Color(0.12, 0.18, 0.3),
		"apron": Color(0.33, 0.29, 0.22),
		"hem": 0.12,
		"head": "roll"
	},
	"pewterer":
	{
		"pose": "stand",
		"does": "scales",
		"kirtle": RUSSET,
		"hem": 0.42,
		"head": "chaperon",
		"hat": Color(0.2, 0.21, 0.11),
		"hair": "dark",
		"beard": 0.5
	},
}


func looks() -> Dictionary:
	return TOWN_LOOKS


func figures() -> GDScript:
	return TOWNSFOLK


func wools() -> Dictionary:
	return WOOLS


## The town's walls keep off most of the wind that Ballywrack's cloaks fly in.
func cloth_mat() -> ShaderMaterial:
	var cloth := super()
	cloth.set_shader_parameter("flight", 0.07)
	return cloth
