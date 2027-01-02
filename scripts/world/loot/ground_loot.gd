class_name GroundLoot
extends Node3D
## What a kill pays (spec 0010): experience on the killing tick, and items and gold that fly
## out of the body, land, carry a label and wait to be picked up. One of these stands in
## every scene with enemies, and hears each of them die by its signal [code]died_at[/code].
##
## How much drops is [LootRules]' affair, where it lands [LootLanding]'s, how one thing looks
## and flies [GroundDrop]'s, and the labels are [LootLabels]. Which enemy this was is read
## from its metadata: "level", "rank" and "role", and "summoned" or "neutral" for the ones
## that pay nothing.
##
## Not built here (#477): the sounds of landing (hang them on [signal GroundDrop.landed]), zone
## instances, and the question before a rare is left behind.

## A short line for the player, such as "Bag full".
signal said(words: String)
## Something was picked up: an item, or null and so much gold.
signal taken(item: GearItem, gold: int)

const GROUP := &"ground_loot"
const PICK_UP := &"pick_up"
const MOBS := &"mobs"
## These pay no XP and drop nothing, as metadata or as a group.
const PAY_NOTHING: Array[StringName] = [&"summoned", &"neutral"]
## Farther up or down than this is another floor, in metres.
const SAME_FLOOR := 2.0
const BAG_FULL := "Bag full"
## Levels in one band of gear (spec 0005).
const BAND := 10

## Level of the enemies here that carry none of their own. 0: as high as the hero, for the
## fighting ground and for zones until they have their levels (#477).
@export var zone_level := 0
## Enemies come back here for ever, so only the newest things stay (rule 3).
@export var is_test_floor := false
## Poor items stay out of sight until Alt is held (rule 7).
@export var hides_poor := true
## Once this many spots have been looked at on one tick, whatever still has no place waits for
## the next. It leaves the body a little later then, and lands on time all the same. Only a
## crowded floor asks for so many.
@export var tries_a_tick := 120

var rng := RandomNumberGenerator.new()
var labels := LootLabels.new()
## What lies or flies here, oldest first.
var drops: Array[GroundDrop] = []

## Fallen on this tick or the last, and not sent on their way yet: [drop, body].
var _waiting: Array[Array] = []
## What he has taken, still on its way to him. Each frees itself as it gets there.
var _leaving: Array[GroundDrop] = []
var _numbers: Dictionary = LootRules.numbers()
var _ground: Dictionary = _numbers["ground"]
var _pick: Dictionary = _numbers["pick_up"]
var _landing := LootLanding.new(_ground)
var _player: Player
var _sheet: HeroSheet
## The item he walks to after a click, in click to move.
var _walks_for: GroundDrop
var _key_left := 0.0
## "Bag full" was said for this press already.
var _told := false


func _init() -> void:
	# After the hero and before nobody in particular: what died on this tick is paid by now.
	process_physics_priority = 10
	rng.randomize()
	add_to_group(GROUP)
	add_child(labels)
	labels.loot = self


func _ready() -> void:
	# Read the tables now, not in the middle of the first fight.
	GearTables.mods()
	GroundDrop.warm_up()
	get_tree().node_added.connect(_watch)
	for mob in get_tree().get_nodes_in_group(MOBS):
		_watch(mob)
	_find_hero()


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_watch)
	if is_instance_valid(_player) and _player.loot == self:
		_player.loot = null


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not _find_hero():
		return
	_send_off()
	var at := _player.global_position
	for drop: GroundDrop in drops.duplicate():
		drop.step(delta, at)
		if drop.put_down and _metres(drop) >= float(_pick["dropped_again_m"]):
			drop.put_down = false
	for i in range(_leaving.size() - 1, -1, -1):
		if is_instance_valid(_leaving[i]):
			_leaving[i].step(delta, at)
		else:
			_leaving.remove_at(i)
	if _player.vitals.is_down():
		_walks_for = null
		_key_left = 0.0
		return
	for drop: GroundDrop in drops.duplicate():
		if drop.gold > 0 and _in_reach(drop, _pick["gold_m"]):
			_take(drop)
	_read_key(delta)
	_follow_click()


func _process(_delta: float) -> void:
	if _sheet == null:
		return
	for drop in drops:
		drop.visible = drop.state != GroundDrop.State.FALLEN and not is_hidden(drop)


## The hero of this scene and the sheet of the class he is now. False without one.
func _find_hero() -> bool:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Player
		if _player == null:
			return false
		_player.loot = self
		_player.dodged.connect(func(_dodge: DodgeData) -> void: _walks_for = null)
	var sheet := HeroSheet.of(HeroSheet.class_of(_player.dodge_data))
	if sheet != _sheet:
		if _sheet != null:
			_sheet.levelled.disconnect(_on_levelled)
		_sheet = sheet
		_sheet.levelled.connect(_on_levelled)
	return true


func _watch(node: Node) -> void:
	if not node.is_in_group(MOBS) or not node.has_signal(&"died_at"):
		return
	var heard := _on_died.bind(node)
	if not node.is_connected(&"died_at", heard):
		node.connect(&"died_at", heard)


static func pays(mob: Node) -> bool:
	if mob is TrainingDummy:
		return false
	return not PAY_NOTHING.any(
		func(kind: StringName) -> bool: return mob.get_meta(kind, false) or mob.is_in_group(kind)
	)


func _on_died(where: Vector3, mob: Node) -> void:
	if not pays(mob) or not _find_hero():
		return
	var level: int = mob.get_meta(&"level", zone_level if zone_level > 0 else _sheet.level)
	var rank: String = mob.get_meta(&"rank", "normal")
	var data := mob.get(&"data") as ChaserData
	var role: String = mob.get_meta(&"role", data.role if data else &"chaser")
	var found := LootRules.roll_items(rng, level, rank, _sheet.hero_class)
	var coins := LootRules.roll_gold(rng, level, rank)
	_sheet.gain_kill(level, rank, role)
	for item in found:
		drop_item(item, where)
	if coins > 0:
		_throw(GroundDrop.of_gold(coins), where)


## An item falls from a body at this place.
func drop_item(item: GearItem, where: Vector3) -> GroundDrop:
	return _throw(GroundDrop.of_item(item), where)


## The hero puts an item of his bag on the ground (rule 12).
func put_down(item: GearItem) -> GroundDrop:
	var drop := GroundDrop.of_item(item)
	drop.put_down = true
	return _throw(drop, _player.global_position)


func _throw(drop: GroundDrop, where: Vector3) -> GroundDrop:
	drop.spot = where
	drop.hide()
	add_child(drop)
	drop.landed.connect(_on_landed.bind(drop))
	drops.append(drop)
	_waiting.append([drop, where])
	return drop


## Finds a place for what fell, oldest first, and sends it there.
func _send_off() -> void:
	if not _waiting.is_empty():
		_keep_newest()
	_landing.tries = 0
	while not _waiting.is_empty() and _landing.tries < tries_a_tick:
		var next: Array = _waiting.pop_front()
		if not is_instance_valid(next[0]) or next[0].is_queued_for_deletion():
			continue
		var drop: GroundDrop = next[0]
		var spots := PackedVector3Array()
		for other in drops:
			if other.state != GroundDrop.State.FALLEN:
				spots.append(other.spot)
		var to := _landing.spot(get_world_3d(), next[1], _stands_at(), spots, rng)
		drop.throw(next[1], to, _ground["land_seconds"], rng.randf_range(-1.0, 1.0))


## Where he will walk from: dead, he rises at the zone's start (rule 4).
func _stands_at() -> Vector3:
	if _player.vitals.is_down() and _player.vitals.respawn_point != Vector3.INF:
		return _player.vitals.respawn_point
	return _player.global_position


func _on_landed(drop: GroundDrop) -> void:
	if drop.item == null:
		return
	match drop.item.rarity:
		GearItem.Rarity.RARE:
			drop.raise_beam(_ground["beam_m"]["rare"], UiLook.RARITY[GearItem.Rarity.RARE])
		GearItem.Rarity.UNIQUE:
			drop.raise_beam(_ground["beam_m"]["unique"], UiLook.RARITY[GearItem.Rarity.UNIQUE])


## On the test floor the oldest go first: common, then magic, then rare, never a unique.
## Gold piles have the same limit of their own.
func _keep_newest() -> void:
	if not is_test_floor:
		return
	var most: int = _ground["test_floor_most"]
	var items := drops.filter(func(drop: GroundDrop) -> bool: return drop.item != null)
	for rarity: int in [GearItem.Rarity.COMMON, GearItem.Rarity.MAGIC, GearItem.Rarity.RARE]:
		for drop: GroundDrop in items.duplicate():
			if items.size() > most and drop.item.rarity == rarity:
				items.erase(drop)
				_forget(drop)
				drop.queue_free()
	var piles := drops.filter(func(drop: GroundDrop) -> bool: return drop.item == null)
	for i in piles.size() - most:
		_forget(piles[i])
		piles[i].queue_free()


func _forget(drop: GroundDrop) -> void:
	drops.erase(drop)
	if _walks_for == drop:
		_walks_for = null


## True while the floor shows everything: the Alt key.
static func shows_all() -> bool:
	return Input.is_key_pressed(KEY_ALT)


## A common item more than one band below the hero (rule 7).
func is_hidden(drop: GroundDrop) -> bool:
	if not hides_poor or drop.item == null or drop.item.rarity != GearItem.Rarity.COMMON:
		return false
	return band_of(_sheet.level) - _band_of_item(drop.item) > 1 and not shows_all()


static func band_of(level: int) -> int:
	return ceili(level / float(BAND))


static func _band_of_item(item: GearItem) -> int:
	return item.base.get("band", band_of(item.base["drop_level"]))


## A weapon or off hand that only another class can hold.
func is_for_others(item: GearItem) -> bool:
	var held := item.is_weapon() or item.slot() in GearItem.OFF_HAND
	return held and item.slot() not in HeroSheet.HANDS[_sheet.hero_class]


## True when the hero could take it from where he stands, by F or by a click with WASD.
func in_key_reach(drop: GroundDrop) -> bool:
	return is_instance_valid(_player) and _in_reach(drop, _pick["key_m"])


func _in_reach(drop: GroundDrop, metres: float) -> bool:
	if drop.state != GroundDrop.State.LYING:
		return false
	return _metres(drop) <= metres and absf(drop.spot.y - _player.global_position.y) <= SAME_FLOOR


func _metres(drop: GroundDrop) -> float:
	return MeleeChaser.planar_distance(drop.spot, _player.global_position)


## Takes it, or says why not. False when the bag is full.
func _take(drop: GroundDrop) -> bool:
	if drop.item != null and not _sheet.add_to_bag(drop.item):
		drop.hop()
		said.emit(BAG_FULL)
		return false
	_forget(drop)
	drop.take()
	_leaving.append(drop)
	if drop.gold > 0:
		_sheet.gold += drop.gold
		_sheet.changed.emit()
		labels.show_gold(drop.gold)
	taken.emit(drop.item, drop.gold)
	return true


## F takes the nearest within reach, and held, one after another (rule 9).
func _read_key(delta: float) -> void:
	if Input.is_action_just_pressed(PICK_UP):
		_key_left = 0.0
		_told = false
	elif not Input.is_action_pressed(PICK_UP):
		return
	else:
		_key_left -= delta
	if _told or _key_left > 0.0001:
		return
	var drop := nearest_for_key()
	if drop == null:
		_key_left = 0.0
		return
	_key_left += float(_pick["key_repeat_seconds"])
	_told = not _take(drop)


## What F would take now.
func nearest_for_key() -> GroundDrop:
	var best: GroundDrop = null
	for drop in drops:
		if drop.item == null or drop.put_down or not _in_reach(drop, _pick["key_m"]):
			continue
		if (best == null or _metres(drop) < _metres(best)) and not is_hidden(drop):
			best = drop
	return best


## The left button went down in the world: true when something on the ground takes this
## click, and the hero then neither swings nor walks for it. Loot never eats an attack: with
## an enemy to hit, or Shift, he attacks (rule 10). [param cursor] is the ground under the
## mouse, or null.
func takes_click(cursor: Variant, aim: Vector3) -> bool:
	var walked_for := _walks_for
	_walks_for = null
	var drop := labels.drop_at(get_viewport().get_mouse_position())
	if drop == null or _player.vitals.is_down():
		return false
	var clicks := _player.control_scheme == Player.ControlScheme.CLICK_TO_MOVE
	var at: Vector3 = cursor if cursor != null else _player.global_position + aim
	var attack := _player.attack
	var foe := MeleeAim.pick(
		_player.global_position,
		at,
		_player.hovered,
		attack.data.attack_range,
		MeleeAim.living(get_tree())
	)
	if foe != null:
		if clicks:
			# This scheme only goes for who is under the cursor, and here the label was.
			_player.hovered = foe
		return false
	var in_place := Input.is_key_pressed(KEY_SHIFT)
	if clicks:
		_order(drop, in_place, at, walked_for != null)
		return true
	if in_place or not in_key_reach(drop):
		return false
	_take(drop)
	return true


## A click on a label in click to move: take it, walk there, or with Shift swing on the spot.
func _order(drop: GroundDrop, in_place: bool, at: Vector3, walked_for_loot: bool) -> void:
	var attack := _player.attack
	attack.target = null
	if in_place:
		_player.clear_move_target()
		attack.swing.press(attack.aim_toward(at))
	elif _in_reach(drop, _pick["walk_to_m"]):
		# What he runs for stays, unless that was another item.
		if walked_for_loot:
			_player.clear_move_target()
		_take(drop)
	else:
		attack.swing.request_move(true)
		_player.set_move_target(drop.spot)
		_walks_for = drop


## He walks to what he clicked and takes it. Any other order has ended the walk.
func _follow_click() -> void:
	if _walks_for == null:
		return
	if not _player.has_move_target() or is_instance_valid(_player.attack.target):
		_walks_for = null
	elif _in_reach(_walks_for, _pick["walk_to_m"]):
		_player.clear_move_target()
		_take(_walks_for)
		_walks_for = null


## Life rises by what the level alone adds to the maximum, never by more (rule 16).
func _on_levelled(levels: int) -> void:
	LevelFlare.on(_player)
	var worn := _sheet.worn.values().filter(func(what: Variant) -> bool: return what != null)
	var before := HeroTotals.new(_sheet.hero_class, _sheet.level - levels, worn)
	var health := _player.health
	var now := health.life
	var most := health.max_life
	health.base_life += _sheet.totals().life() - before.life()
	# Setting Stamina is what makes the new base count.
	health.stamina = health.stamina
	# Health has kept his share of the new maximum. He is owed the whole rise.
	health.heal(HeroSheet.life_after_level(now, most, health.max_life) - health.life)
