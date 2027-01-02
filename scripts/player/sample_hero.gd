extends RefCounted
## PLACEHOLDER (#474): the hero every sheet starts as while nothing drops yet. Level 18,
## dressed in gear of his level, with a part-filled bag and three skill points to spend.
## The Warrior's three Riveted pieces in the bag have models, so he can be seen putting them on.
## The rolls are the real ones of spec 0005, always the same, so pictures can be compared.

const LEVEL := 18
const XP_SHARE := 0.62
const GOLD := 1286
const SILVER := 34
const SEED := 1887
const OWN_CLOTH := {"warrior": "plate", "ranger": "leather", "mage": "runecloth"}
const HANDS := {"warrior": ["two_hand_axe", ""], "ranger": ["bow", ""], "mage": ["wand", "focus"]}
const TORC := {"warrior": "iron_torc", "ranger": "antler_torc", "mage": "ogham_torc"}
const SPENT := {
	"warrior":
	{
		"cleave": 5,
		"blood_up": 2,
		"reapers_spin": 2,
		"open_veins": 1,
		"battle_shout": 3,
		"headlong": 1
	},
	"ranger":
	{
		"piercing_shot": 5,
		"hawk_on_the_rath": 2,
		"evasive_stance": 2,
		"herons_patience": 1,
		"caltrops": 3,
		"pinning_shot": 1
	},
	"mage":
	{"ember_bolt": 5, "banked_coals": 2, "pyre": 2, "cauterize": 1, "hoar_ring": 3, "whin_fire": 1}
}
## What lies in the bag: [base, rarity, item level]. CLOTH stands for the class's own.
const BAG := [
	["CLOTH_chest_b2", 2, 20],
	["CLOTH_head_b2", 1, 18],
	["leather_head_b2", 1, 17],
	["runecloth_gloves_b2", 2, 19],
	["CLOTH_boots_b2", 2, 20],
	["CLOTH_gloves_b2", 1, 18],
	["CLOTH_head_b3", 2, 22],
	["one_hand_axe_b2", 2, 20],
	["shield_b2", 1, 18],
	["dagger_b2", 2, 20],
	["staff_b2", 2, 19],
	["two_hand_axe_b2", 2, 20],
	["bow_b2", 1, 18],
	["sapphire_ring", 2, 20],
	["topaz_ring", 1, 15],
	["cord_torc", 2, 20],
	["hide_belt", 2, 19],
	["leather_boots_b2", 0, 16],
	["plate_gloves_b2", 0, 15],
]


static func make(hero: String) -> HeroSheet:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + HeroSheet.CLASSES.find(hero)
	var sheet := HeroSheet.new(hero, LEVEL)
	sheet.xp = XP_SHARE * sheet.xp_to_next()
	sheet.gold = GOLD
	sheet.silver = SILVER
	var cloth: String = OWN_CLOTH[hero]
	var dressed := {
		"head": [cloth + "_head_b1", 1],
		"chest": [cloth + "_chest_b1", 1],
		"gloves": [cloth + "_gloves_b1", 2],
		"boots": [cloth + "_boots_b1", 1],
		"belt": ["rope_belt", 1],
		"amulet": [TORC[hero], 2],
		"ring_1": ["ruby_ring", 1],
	}
	for i in 2:
		if HANDS[hero][i] != "":
			dressed[["main_hand", "off_hand"][i]] = [HANDS[hero][i] + "_b2", 2 - i]
	for place: String in dressed:
		sheet.worn[place] = GearItem.roll(
			rng, StringName(dressed[place][0]), dressed[place][1], LEVEL - 2, hero
		)
	for i in BAG.size():
		var id: String = BAG[i][0].replace("CLOTH", cloth)
		sheet.bag[i] = GearItem.roll(rng, StringName(id), BAG[i][1], BAG[i][2], hero)
	for id: String in SPENT[hero]:
		for i in int(SPENT[hero][id]):
			sheet.skills.spend(StringName(id))
	return sheet
