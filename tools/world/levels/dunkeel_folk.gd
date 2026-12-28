extends "res://tools/world/levels/kilfarrow_folk.gd"
## PLACEHOLDER people of Dunkeel (World & Levels tool, not shipped): the watch on the
## gate and the oil, a shift of miners, those who break and wash the ore, the few allowed
## at the fire, and the keepers, each a still figure at their own work, until Art and
## Animation have real townsfolk (issue #177). dunkeel_people.gd models them. Original
## work.

const MINERS := preload("res://tools/world/levels/dunkeel_people.gd")

const GREY_WOOL := Color(0.25, 0.25, 0.27)
const DUN := Color(0.31, 0.235, 0.155)
const RUST_RED := Color(0.33, 0.1, 0.06)
const COLD_BLUE := Color(0.12, 0.17, 0.27)

## Who is who (see ballywrack_folk.gd): dunkeel_people._hands explains the trades.
const MINE_LOOKS := {
	"mine_reeve":
	{
		"pose": "stand",
		"does": "keys",
		"kirtle": Color(0.2, 0.06, 0.055),
		"mantle": SLATE,
		"hat": Color(0.09, 0.1, 0.14),
		"hem": 0.1,
		"head": "chaperon",
		"hair": "grey",
		"beard": 0.6,
	},
	"pick_smith":
	{
		"pose": "stand",
		"does": "pick_iron",
		"kirtle": UNDYED,
		"apron": HIDE,
		"hem": 0.6,
		"head": "band",
		"hair": "red",
		"beard": 0.8,
		"bare_arms": true,
	},
	"oil_chandler":
	{
		"pose": "stand",
		"does": "pour",
		"kirtle": Color(0.36, 0.23, 0.07),
		"apron": TARRED,
		"hem": 0.3,
		"head": "coif",
		"hair": "grey",
		"beard": 0.2,
		"nod": 0.12,
	},
	"oath_keeper":
	{
		"pose": "stand",
		"does": "axe",
		"kirtle": UNDYED,
		"quilted": true,
		"hem": 0.55,
		"head": "bare",
		"hair": "white",
		"beard": 1.0,
		"mantle": GREY_WOOL,
		"stoop": 0.35,
	},
	"gate_axe":
	{
		"pose": "stand",
		"does": "axe",
		"kirtle": Color(0.33, 0.3, 0.26),
		"quilted": true,
		"hem": 0.58,
		"head": "bascinet",
		"hair": "dark",
		"beard": 0.7,
		"mantle": COLD_BLUE,
	},
	"bow_watch":
	{
		"pose": "stand",
		"does": "crossbow",
		"kirtle": GREY_WOOL,
		"quilted": true,
		"hem": 0.5,
		"head": "kettle",
		"hair": "red",
		"mantle": RUST_RED,
	},
	"oil_warden":
	{
		"pose": "stand",
		"does": "spear",
		"kirtle": SAFFRON,
		"quilted": true,
		"hem": 0.55,
		"head": "kettle",
		"hair": "dark",
		"beard": 0.4,
		"mantle": COLD_BLUE,
	},
	"adit_guard":
	{
		"pose": "stand",
		"does": "axe",
		"kirtle": UNDYED,
		"quilted": true,
		"hem": 0.58,
		"head": "bascinet",
		"hair": "brown",
		"beard": 0.5,
		"mantle": RUSSET,
	},
	"shift_miner":
	{
		"pose": "stand",
		"does": "pick",
		"kirtle": DUN,
		"seat_leather": HIDE,
		"cowl": Color(0.19, 0.075, 0.05),
		"hem": 0.62,
		"head": "gugel",
		"hair": "dark",
		"beard": 0.5,
		"stoop": 0.3,
	},
	"meal_carter":
	{
		"pose": "stand",
		"does": "sack",
		"kirtle": MOSS,
		"hem": 0.6,
		"head": "felt",
		"hair": "brown",
		"beard": 0.5,
		"stoop": 0.35,
	},
	"sweeper":
	{
		"pose": "stand",
		"does": "broom",
		"kirtle": RUST_RED,
		"apron": Color(0.36, 0.32, 0.25),
		"hem": 0.1,
		"head": "roll",
		"stoop": 0.35,
	},
	"off_shift":
	{
		"pose": "sit",
		"does": "mether",
		"kirtle": DUN,
		"cowl": COLD_BLUE,
		"hem": 0.36,
		"head": "gugel",
		"hair": "brown",
		"beard": 0.4,
	},
	"water_carrier":
	{
		"pose": "stand",
		"does": "yoke",
		"kirtle": COLD_BLUE,
		"apron": Color(0.36, 0.32, 0.25),
		"hem": 0.16,
		"head": "roll",
	},
	"cold_miner":
	{
		"pose": "stand",
		"does": "warm",
		"kirtle": GREY_WOOL,
		"seat_leather": HIDE,
		"hat": Color(0.36, 0.3, 0.21),
		"hem": 0.6,
		"head": "felt",
		"hair": "dark",
		"beard": 0.6,
	},
	"fire_miner":
	{
		"pose": "sit",
		"does": "warm",
		"kirtle": RUSSET,
		"hem": 0.36,
		"head": "felt",
		"hat": Color(0.2, 0.19, 0.2),
		"hair": "grey",
		"beard": 0.6,
		"mantle": GREY_WOOL,
	},
	"old_hewer":
	{
		"pose": "sit",
		"does": "speak",
		"kirtle": DUN,
		"hem": 0.34,
		"head": "bare",
		"hair": "white",
		"beard": 1.0,
		"mantle": RUST_RED,
		"stoop": 0.4,
	},
	"sitting_child":
	{
		"pose": "sit",
		"does": "knees",
		"kirtle": UNDYED,
		"hem": 0.36,
		"head": "hood",
		"mantle": COLD_BLUE,
	},
	"oil_buyer":
	{
		"pose": "stand",
		"does": "jar",
		"kirtle": SLATE,
		"hem": 0.09,
		"head": "veil",
		"mantle": MADDER,
	},
	"widow":
	{
		"pose": "kneel",
		"does": "pray",
		"kirtle": GREY_WOOL,
		"head": "veil",
		"mantle": Color(0.13, 0.12, 0.16),
		"nod": 0.15,
	},
	"washer":
	{
		"pose": "stand",
		"does": "wring",
		"kirtle": MOSS,
		"apron": Color(0.36, 0.32, 0.25),
		"hem": 0.12,
		"head": "roll",
		"bare_arms": true,
		"nod": 0.1,
	},
	"wheelwright":
	{
		"pose": "stand",
		"does": "adze",
		"kirtle": RUSSET,
		"apron": HIDE,
		"hem": 0.55,
		"head": "coif",
		"hair": "grey",
		"beard": 0.5,
		"bare_arms": true,
		"stoop": 0.7,
	},
	"ore_breaker":
	{
		"pose": "kneel",
		"does": "cob",
		"kirtle": DUN,
		"cowl": MOSS,
		"head": "gugel",
		"hair": "red",
		"beard": 0.3,
		"nod": 0.05,
	},
	"ore_sorter":
	{
		"pose": "kneel",
		"does": "sort",
		"kirtle": COLD_BLUE,
		"apron": Color(0.36, 0.32, 0.25),
		"head": "roll",
	},
	"ore_carrier":
	{
		"pose": "stand",
		"does": "ore_creel",
		"kirtle": UNDYED,
		"seat_leather": HIDE,
		"hem": 0.58,
		"head": "felt",
		"hair": "brown",
		"beard": 0.3,
		"stoop": 0.8,
	},
	"buddler":
	{
		"pose": "stand",
		"does": "rake",
		"kirtle": GREY_WOOL,
		"apron": HIDE,
		"hem": 0.5,
		"head": "gugel",
		"cowl": RUSSET,
		"hair": "dark",
		"beard": 0.4,
		"stoop": 0.3,
	},
	"windlass_hand":
	{
		"pose": "stand",
		"does": "crank",
		"kirtle": UNDYED,
		"seat_leather": HIDE,
		"cowl": Color(0.19, 0.075, 0.05),
		"hem": 0.6,
		"head": "gugel",
		"hair": "brown",
		"beard": 0.5,
		"stoop": 0.3,
	},
	"windlass_mate":
	{
		"pose": "stand",
		"does": "crank",
		"grip": -0.1,
		"kirtle": RUSSET,
		"seat_leather": HIDE,
		"hem": 0.6,
		"head": "felt",
		"hair": "red",
		"beard": 0.6,
		"stoop": 0.2,
	},
	"tub_pusher":
	{
		"pose": "stand",
		"does": "push",
		"kirtle": GREY_WOOL,
		"seat_leather": HIDE,
		"cowl": SAFFRON,
		"hem": 0.62,
		"head": "gugel",
		"hair": "dark",
		"beard": 0.4,
		"stoop": 1.0,
	},
	"tub_boy":
	{
		"pose": "stand",
		"does": "blow",
		"kirtle": DUN,
		"cowl": COLD_BLUE,
		"hem": 0.45,
		"head": "gugel",
		"hair": "red",
	},
}


func looks() -> Dictionary:
	return MINE_LOOKS


func figures() -> GDScript:
	return MINERS


## Down in the crack there is hardly a wind, and it snows on everyone.
func cloth_mat() -> ShaderMaterial:
	var cloth := super()
	cloth.set_shader_parameter("flight", 0.05)
	cloth.set_shader_parameter("snow", 0.55)
	return cloth
