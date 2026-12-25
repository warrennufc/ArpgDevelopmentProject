class_name HitRules
extends RefCounted
## How each mob role answers a hit (bestiary rule 4). Hit-stop is always 0 ms:
## a reaction only moves the body, it never pauses anything.

enum Role { FODDER, BRUISER, ELITE }
enum Reaction {
	## Nothing moves.
	NONE,
	## Armour takes it: a click and a rattle, the body stands firm.
	CLICK,
	## The body is rocked but what it was doing goes on.
	FLINCH,
	## The body is broken off its attack.
	STAGGER,
}


## poise is the damage an elite has soaked up lately, this hit included, and stagger_share what
## breaks it. Both are shares of its maximum life.
static func reaction(role: Role, heavy: bool, poise: float, stagger_share: float) -> Reaction:
	match role:
		Role.BRUISER:
			return Reaction.FLINCH if heavy else Reaction.CLICK
		Role.ELITE:
			return Reaction.STAGGER if poise >= stagger_share else Reaction.NONE
	return Reaction.FLINCH
