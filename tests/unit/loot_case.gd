extends "res://tests/test_case.gd"
## What the tests of things on the ground share (spec 0010): a stage with the real hero on
## real ticks, a [GroundLoot], mobs that die on demand, and a mouse that points at labels.

const TICK_RATES: Array[int] = [60, 120]
const WASD := Player.ControlScheme.WASD_MOUSE_AIM
const CLICK := Player.ControlScheme.CLICK_TO_MOVE
const SCHEMES: Array[Player.ControlScheme] = [WASD, CLICK]
const CHASER := "res://scenes/world/mobs/melee_chaser.tscn"
const COMMON := GearItem.Rarity.COMMON
const MAGIC := GearItem.Rarity.MAGIC
const RARE := GearItem.Rarity.RARE
const UNIQUE := GearItem.Rarity.UNIQUE

var stage: CombatStage
var loot: GroundLoot
var hero: Player
var sheet: HeroSheet
## Every line the player was told.
var told: Array[String] = []


## The least a node needs to be a mob that dies.
class Dying:
	extends Node3D
	signal died_at(where: Vector3)

	func _init() -> void:
		add_to_group(&"mobs")


func after_each() -> void:
	_key(KEY_ALT, false)
	_key(KEY_SHIFT, false)
	await CombatStage.close(stage)
	stage = null
	HeroSheet._sheets.clear()


func open(scheme := WASD, hz := 120) -> void:
	await CombatStage.close(stage)
	HeroSheet._sheets.clear()
	stage = CombatStage.create(tree, scheme, hz)
	stage.camera.size = 18.0
	hero = stage.player
	loot = GroundLoot.new()
	loot.rng.seed = 11
	stage.add_child(loot)
	told.clear()
	loot.said.connect(func(words: String) -> void: told.append(words))
	sheet = HeroSheet.of("warrior")
	sheet.bag.fill(null)
	stage.aim_at(Vector3(0, 0, -6))
	await stage.settle()


## Everything that fell is on its way, however much it is.
func send_off() -> void:
	while not loot._waiting.is_empty():
		loot._send_off()


func item(rarity := MAGIC, base := &"ruby_ring", level := 18) -> GearItem:
	return GearItem.roll(loot.rng, base, rarity, level, "warrior")


## Something lying at this exact place, as if it had landed there.
func lay(what: GearItem, at: Vector3, gold := 0) -> GroundDrop:
	var drop := GroundDrop.of_item(what) if what else GroundDrop.of_gold(gold)
	loot.add_child(drop)
	drop.throw(at, at, 0.0, 0.0)
	drop.state = GroundDrop.State.LYING
	loot.drops.append(drop)
	return drop


## A mob dies here on this very call.
func die(at: Vector3, about := {}) -> void:
	var mob := Dying.new()
	for key: String in about:
		mob.set_meta(StringName(key), about[key])
	stage.add_child(mob)
	mob.died_at.emit(at)
	mob.free()


## A chaser that stands where it is put and does nothing.
func stand(at: Vector3) -> MeleeChaser:
	var mob := stage.spawn(CHASER, at) as MeleeChaser
	mob.set_physics_process(false)
	return mob


func in_bag() -> int:
	return sheet.bag.size() - sheet.bag.count(null)


## Moves the picture until the middle of a label is under the mouse.
func point_at(drop: GroundDrop) -> void:
	await tree.process_frame
	# Near the corner of the picture, where the mouse of a headless run is.
	stage.aim_at(drop.spot)
	loot.labels.lay_out(1.0)
	if not loot.labels.plates.has(drop):
		fail("no label to point at: %s %s" % [drop.state, drop.spot])
		return
	var off: Vector2 = loot.labels.plates[drop].get_center()
	off -= stage.get_viewport().get_mouse_position()
	var metre := stage.get_viewport().get_visible_rect().size.y / stage.camera.size
	var view := stage.camera.global_basis
	stage.camera.global_position += (view.x * off.x - view.y * off.y) / metre
	loot.labels.lay_out(1.0)
	assert_eq(loot.labels.drop_at(stage.get_viewport().get_mouse_position()), drop, "pointed at")


## Brings a place well into the picture: the headless mouse is in its top left corner.
func look_toward(at: Vector3) -> void:
	stage.aim_at(at + Vector3(-12, 0, 2))
	stage.camera.reset_physics_interpolation()


func click() -> void:
	stage.mouse(true)
	await stage.ticks(1)
	stage.mouse(false)


func _key(code: Key, down: bool) -> void:
	if Input.is_key_pressed(code) == down:
		return
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func hold_key(code: Key) -> void:
	_key(code, true)
