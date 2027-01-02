class_name HeroKind
extends RefCounted
## The two bodies a hero can have: the soldier and the shieldmaiden (#249). Everything drawn
## and heard that differs between them is listed here; no rule may ever read it.
## The words are those of a save (spec 0011): "male" and "female".

const MALE := "male"
const FEMALE := "female"
const KINDS := {
	MALE:
	{
		"model": "res://assets/models/soldier/soldier.glb",
		"clips": "res://assets/animation/hero_%s",
		"settings": "res://data/animation/hero_locomotion.tres",
		"voice": &"man",
		"gear": "soldier",
		# Tip of the nose on the rest pose: where breath leaves.
		"nose": Vector3(0.0, 1.68, 0.185),
	},
	FEMALE:
	{
		"model": "res://assets/models/shieldmaiden/shieldmaiden.glb",
		"clips": "res://assets/animation/shieldmaiden_%s",
		"settings": "res://data/animation/shieldmaiden_locomotion.tres",
		"voice": &"woman",
		"gear": "shieldmaiden",
		"nose": Vector3(0.0, 1.594, 0.17),
	},
}


## What a body is made of. A word nobody knows is the soldier's.
static func of(body: String) -> Dictionary:
	return KINDS.get(body, KINDS[MALE])


## The glb of one clip library: locomotion, dodges or hits.
static func clips(body: String, library: String) -> String:
	return String(of(body)["clips"]) % library + ".glb"


## The glb of a worn piece made for this body, or nothing when it has none.
static func gear(body: String, piece: String) -> String:
	var path := "res://assets/models/gear/%s_%s.glb" % [piece, of(body)["gear"]]
	return path if piece != "" and ResourceLoader.exists(path) else ""
