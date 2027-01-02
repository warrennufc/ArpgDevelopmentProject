extends "res://tests/test_case.gd"
## QA (issue #35): "input needs to match output at every layer" (M). The other
## tests press one key at a chosen moment. Here a player mashes keys, buttons and
## the mouse in the middle of a fight, the same way every run, and every single
## tick is checked: a press the rules allow is answered on the tick that reads it,
## and what is seen, heard and hurt by a blow all falls on one tick. Nothing may
## ever stop the clock (hit-stop is 0 ms, M 2026-12-18).

const FREE_CLOCK := true
const TICK_RATES: Array[int] = [60, 120]
const WASD := Player.ControlScheme.WASD_MOUSE_AIM
const CLICK := Player.ControlScheme.CLICK_TO_MOVE
const CHASER := "res://scenes/world/mobs/melee_chaser.tscn"
const DUMMY := "res://scenes/world/mobs/training_dummy.tscn"
const DODGES: Array[DodgeData] = [
	preload("res://data/dodges/warrior_leap.tres"),
	preload("res://data/dodges/ranger_dash.tres"),
	preload("res://data/dodges/mage_blink.tres"),
]
const KEYS: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right"]
const SECONDS := 20.0
const SPEED_UP := 8
## Fewer answers of a kind than this and the fight was too tame to prove anything.
const FEWEST := 5

var stage: CombatStage
var dice := RandomNumberGenerator.new()
var label := ""
var tick := 0
## How often each promise was put to the test.
var kept := {}
## Broken promises already reported: one line for each kind in each fight.
var _told := {}

## What was so just before the tick, once its input was pressed.
var _was_free := false
var _was_ready := false
var _was_busy := false
var _elapsed := 0.0
var _dodge_tick := -1
var _target_in_reach := false
var _lives := {}

var _started_at := -1
var _contact_due := -1
## First tick on which the last swing's whole time is surely over (spec 0002: moving
## never makes him attack faster). A dodge clears it.
var _rested_from := 0
var _struck: Array[Dictionary] = []


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null
	# Sounds cut off with the stage need a moment, or the run ends with them open.
	for i in 30:
		await tree.process_frame


func test_every_press_in_a_fight_is_answered_on_its_own_tick() -> void:
	for scheme: Player.ControlScheme in [WASD, CLICK]:
		kept.clear()
		for hz in TICK_RATES:
			for dodge in DODGES:
				label = "%s, %d Hz, scheme %d" % [dodge.display_name, hz, scheme]
				await _fight(scheme, hz, dodge)
		var promises: Array[String] = ["dodge", "swing", "contact", "hit", "clock"]
		if scheme == WASD:
			promises.append("walk")
		for promise in promises:
			var times: int = kept.get(promise, 0)
			assert_true(times >= FEWEST, "scheme %d: only %d of %s" % [scheme, times, promise])


func _fight(scheme: Player.ControlScheme, hz: int, dodge: DodgeData) -> void:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, scheme, hz)
	var player := stage.player
	player.dodge_data = dodge
	_make_endless(player.health)
	for at: Vector3 in [Vector3(4, 0, 0), Vector3(-3, 0, 4), Vector3(0, 0, -5)]:
		_make_endless(stage.spawn(CHASER, at).get_node(^"Health"))
	_make_endless(stage.spawn(DUMMY, Vector3(3, 0, 3)).get_node(^"Health"))
	player.attack.swing.started.connect(func(_aim: Vector3) -> void: _started_at = tick)
	player.attack.hit_landed.connect(_struck.append)
	await stage.settle()
	stage.hurry(SPEED_UP)
	dice.seed = 35
	_started_at = -1
	_contact_due = -1
	_rested_from = 0
	for i in int(SECONDS * hz):
		tick = i
		var pressed := _mash()
		_look_before(pressed)
		await stage.ticks(1)
		_check(pressed)
		Input.action_release(&"dodge")


## One tick of mashing. Returns the actions that went down on it.
func _mash() -> Array[StringName]:
	var pressed: Array[StringName] = []
	if _chance(3.0):
		var mobs := MeleeAim.living(tree)
		var at := mobs[dice.randi() % mobs.size()].global_position
		if dice.randf() < 0.3:
			at = Vector3(dice.randf_range(-6, 6), 0, dice.randf_range(-6, 6))
		stage.aim_at(at)
	if Input.is_action_pressed(&"attack_primary"):
		if _chance(4.0):
			stage.mouse(false)
	elif _chance(3.0):
		stage.mouse(true)
		pressed.append(&"attack_primary")
	if _chance(1.0):
		Input.action_press(&"dodge")
		pressed.append(&"dodge")
	for key in KEYS:
		if Input.is_action_pressed(key):
			if _chance(3.0):
				Input.action_release(key)
		elif stage.player.control_scheme == WASD and _chance(0.8):
			Input.action_press(key)
			pressed.append(key)
	return pressed


func _look_before(pressed: Array[StringName]) -> void:
	var player := stage.player
	var swing := player.attack.swing
	_was_ready = player.dodge.cooldown_share() == 0.0
	_was_free = not player.dodge.is_running() and not swing.is_dodging()
	_was_busy = swing.is_busy()
	_elapsed = swing.elapsed
	_dodge_tick = player.dodge.tick if player.dodge.is_running() else -1
	_struck.clear()
	_lives.clear()
	for mob in MeleeAim.living(tree):
		_lives[mob] = _life(mob)
	var under := player._mob_under_cursor() if pressed.has(&"attack_primary") else null
	_target_in_reach = under != null and player.attack.in_reach(under)


func _check(pressed: Array[StringName]) -> void:
	var player := stage.player
	var dodged := player.dodge.is_running() and player.dodge.tick == 1
	if pressed.has(&"dodge") and _was_ready:
		_keep("dodge", dodged, "a ready dodge waits")
		var drawn := player.model.animator.state == HeroAnimator.State.DODGING
		_keep("dodge", drawn, "the rule dodges, the body does not")
		_keep("dodge", not player.attack.is_winding_up(), "the dodge does not end the swing")
	if dodged:
		_contact_due = -1
		_rested_from = 0
	elif _was_free and not _was_busy:
		_check_fresh_press(pressed)
	_check_blow(dodged)
	_check_clock(dodged)


## Presses made while nothing else was going on.
func _check_fresh_press(pressed: Array[StringName]) -> void:
	var player := stage.player
	if pressed.has(&"attack_primary"):
		var in_reach := player.control_scheme == WASD or _target_in_reach
		if in_reach and tick >= _rested_from:
			_keep("swing", _started_at == tick, "a free hero does not swing on the press")
	elif not player.attack.swing.is_busy() and pressed.any(KEYS.has):
		if Input.get_vector(KEYS[2], KEYS[3], KEYS[0], KEYS[1]) != Vector2.ZERO:
			_keep("walk", player.wish_velocity != Vector3.ZERO, "a key goes down, the legs wait")
			var moves := player.current_speed() > 0.0 or _is_boxed_in()
			_keep("walk", moves, "a key goes down and he does not move")


## He walks straight into an enemy who stands against him.
func _is_boxed_in() -> bool:
	var player := stage.player
	for i in player.get_slide_collision_count():
		var hit := player.get_slide_collision(i)
		if hit.get_normal().dot(player.wish_velocity.normalized()) < -0.7:
			return hit.get_collider().is_in_group(&"mobs")
	return false


## A swing faces its aim at once and lands on its contact tick, and that one tick
## carries the damage, the event and the sound.
func _check_blow(dodged: bool) -> void:
	var player := stage.player
	var swing := player.attack.swing
	if player.attack.is_winding_up():
		var off := angle_difference(player.rotation.y, Player.facing_yaw(player.attack.swing_aim))
		_keep("swing", absf(off) < 0.001, "he swings one way and faces another")
	if _started_at == tick:
		_rested_from = tick + PlayerDodge.tick_of(player.attack.data.total_time(), stage.hz)
		# Out of standing, this tick is the swing's first. Straight after another
		# swing it is still that one's last.
		var first := tick if swing.elapsed > 0.0 else tick + 1
		_contact_due = first + PlayerDodge.tick_of(player.attack.data.windup, stage.hz) - 1
	var hurt := 0
	for mob: Node3D in _lives:
		if _life(mob) < _lives[mob]:
			hurt += 1
	assert_eq(hurt, _struck.size(), _at("damage and hit events on one tick"))
	if hurt > 0:
		_keep("contact", tick == _contact_due, "a blow lands off its contact tick")
	if tick == _contact_due:
		_keep("contact", not player.attack.is_winding_up(), "still winding up when it should land")
	for event in _struck:
		_keep("hit", _is_heard(event), "a blow lands and is not heard")
	assert_false(dodged and hurt > 0, _at("a dodge on the tick of the blow still hits"))


## 0 ms hit-stop: a swing or dodge that was running has moved on by one tick.
func _check_clock(dodged: bool) -> void:
	var player := stage.player
	var swing := player.attack.swing
	if _was_busy and swing.is_busy() and _started_at != tick:
		var moved_on := is_equal_approx(swing.elapsed, _elapsed + 1.0 / stage.hz)
		_keep("clock", moved_on, "the swing stops")
	if _dodge_tick >= 0 and player.dodge.is_running() and not dodged:
		_keep("clock", player.dodge.tick == _dodge_tick + 1, "the dodge stops")
	_keep("clock", Engine.time_scale == float(SPEED_UP), "the game's clock changes")


## A voice of the axe's impact is sounding at the mob it struck.
func _is_heard(event: Dictionary) -> bool:
	var voices: Array = stage.player.model.bridge.combat_audio._pools.get(&"impact_sparth", [])
	for voice: AudioStreamPlayer3D in voices:
		if voice.playing and voice.global_position.is_equal_approx(event["position"]):
			return true
	return false


func _keep(promise: String, was_kept: bool, broken: String) -> void:
	kept[promise] = kept.get(promise, 0) + 1
	if was_kept:
		assertions += 1
	elif not _told.has(label + broken):
		_told[label + broken] = true
		fail(_at(broken))


func _at(what: String) -> String:
	return "%s, %.3f s: %s" % [label, float(tick) / stage.hz, what]


## Something that happens this many times a second, whatever the tick rate.
func _chance(per_second: float) -> bool:
	return dice.randf() < per_second / stage.hz


func _life(mob: Node3D) -> float:
	return (mob.get_node(^"Health") as Health).life


func _make_endless(health: Health) -> void:
	health.base_life = 1.0e6
	health.stamina = 0
	health.restore_full()
