extends "res://tests/test_case.gd"
## What the hero shows when he is hit (spec 0008, rule 7): the red screen edge says how
## bad it was and never strobes, and only a big hit bleeds and moves the camera. And
## his own flash on an enemy never hides the attack that is coming.

const FREE_CLOCK := true
const CHASER := "res://scenes/world/mobs/melee_chaser.tscn"
const HORSE := "res://scenes/world/mobs/each_uisce_mob.tscn"
const FROM := Vector3(2, 0, 0)

var stage: CombatStage
var show: HitFeedback
var t: Dictionary
## [tick, strength] of every time the edge jumped up.
var pulses: Array = []
var tick := 0


func before_each() -> void:
	t = JSON.parse_string(FileAccess.get_file_as_string(HitTable.PATH))


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


## Blows by tick, S small or B big, and the ticks the edge must answer on.
func test_the_edge_keeps_the_specs_rhythm() -> void:
	var cases := [
		[{0.0: "S", 0.1: "B"}, [0.0, 0.1], "jumps over a lit small pulse"],
		[{0.0: "S", 0.2: "B"}, [0.0, 0.2], "a big hit doesn't wait for the gap"],
		[{0.0: "S", 0.2: "S"}, [0.0], "a small one does"],
		[{0.0: "B", 0.1: "B"}, [0.0], "a lit big pulse answers the next"],
		[{0.0: "B", 0.2: "B"}, [0.0, 0.2], "but not once it is out"],
		[{0.0: "S", 0.4: "S", 0.8: "S"}, [0.0, 0.4], "small hits leave a place free"],
		[{0.0: "S", 0.4: "S", 0.5: "B", 0.7: "B"}, [0.0, 0.4, 0.5, 1.0], "waits for room"],
		[{0.0: "S", 0.4: "S", 0.5: "B", 0.7: "B", 0.8: "B"}, [0.0, 0.4, 0.5, 1.0], "one for two"],
	]
	for hz: int in [60, 120]:
		for case: Array in cases:
			var answers := _play(case[0], hz, 1.5)
			var wanted: Array = case[1].map(func(at: float) -> int: return roundi(at * hz))
			var ticks := answers.map(func(pulse: Array) -> int: return pulse[0])
			assert_eq(ticks, wanted, "%d Hz: %s" % [hz, case[2]])
	var last: Array = _play({0.0: "S", 0.1: "B"}, 120, 0.5)[-1]
	assert_almost_eq(last[1], t["hero_hits"]["big"]["edge"], 0.001)


## However the blows fall, no second ever holds more than three.
func test_the_edge_never_lights_more_than_three_times_in_a_second() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	for round in 40:
		var hz := 60 if round % 2 else 120
		var blows := {}
		var at := 0.0
		while at < 20.0:
			blows[at] = "B" if dice.randf() < round / 40.0 else "S"
			at += dice.randf_range(0.0, 0.4)
		var ticks := _play(blows, hz, 21.0).map(func(pulse: Array) -> int: return pulse[0])
		assert_true(ticks.size() > 20, "it does light")
		for i in ticks.size() - 3:
			assert_true(ticks[i + 3] - ticks[i] >= hz, "round %d, tick %d" % [round, ticks[i]])


## Standing in the pack, with real blows, a quarter of them slams.
func test_a_real_pack_does_not_strobe() -> void:
	for slams: bool in [false, true]:
		await _open(120)
		stage.player.health.base_life = 1e6
		stage.player.health.stamina = 0
		stage.player.health.restore_full()
		var blows := [0]
		stage.player.vitals.struck.connect(
			func(_kind: StringName, _from: Vector3) -> void:
				blows[0] += 1
				if slams and blows[0] % 4 == 0:
					show.edge.hit(t["hero_hits"]["big"])
		)
		for i in 7:
			stage.spawn(CHASER, Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 7.0) * 2.5)
		stage.hurry(8)
		await stage.seconds(20.0)
		assert_true(blows[0] > 30, "%d blows landed" % blows[0])
		assert_true(pulses.size() > 15, "%d pulses" % pulses.size())
		for i in pulses.size() - 3:
			assert_true(pulses[i + 3][0] - pulses[i][0] >= 120, "at tick %d" % pulses[i][0])
		await after_each()


func test_each_blow_shows_its_own_row() -> void:
	for hz: int in [60, 120]:
		# Blow, heavy or not, row: his maximum life is 100.
		for case: Array in [
			[15.0, false, "small"], [15.1, false, "big"], [1.0, true, "big"], [1e6, false, "killed"]
		]:
			await _open(hz)
			var row: Dictionary = t["hero_hits"][case[2]]
			var label := "%s at %d Hz" % [case[2], hz]
			assert_almost_eq(stage.player.health.max_life, 100.0)
			stage.player.take_hit(case[0], FROM, case[1])
			await stage.ticks(1)
			assert_almost_eq(show.edge.strength(), row["edge"], 0.001, label + ": on its tick")
			assert_eq(show.spray.started, int(row["blood"]), label + ": blood")
			assert_almost_eq(show.kick.offset().length(), row["kick_px"], 0.001, label)
			assert_true(show.numbers.shown().is_empty(), "the hero gets no number")
			await stage.seconds(0.2)
			assert_eq(show.edge.strength(), 0.0, label + ": and it is over")
			await after_each()


func test_a_blow_he_is_safe_from_shows_nothing() -> void:
	await _open(120, preload("res://data/dodges/ranger_dash.tres"))
	await stage.tap(&"dodge")
	assert_false(stage.player.take_hit(50.0, FROM, true))
	await stage.ticks(1)
	assert_eq(pulses, [])
	assert_eq(show.kick.offset(), Vector2.ZERO)


## What a blow cost him decides, not what it was sent with.
func test_a_hit_halved_by_the_leap_is_small() -> void:
	await _open(120)
	await stage.tap(&"dodge")
	await stage.seconds(0.25)
	assert_almost_eq(stage.player.dodge.damage_share(), 0.5, 0.001, "in the air")
	stage.player.take_hit(20.0, FROM)
	await stage.ticks(1)
	assert_eq(pulses.size(), 1)
	assert_almost_eq(pulses[0][1], t["hero_hits"]["small"]["edge"], 0.001)


func test_the_worst_blow_of_a_tick_is_the_one_shown() -> void:
	await _open(120)
	stage.player.take_hit(1.0, FROM, true)
	stage.player.take_hit(1.0, -FROM)
	await stage.ticks(60)
	assert_eq(pulses.size(), 1, "one pulse for both")
	assert_almost_eq(pulses[0][1], t["hero_hits"]["big"]["edge"], 0.001)


func test_a_costly_blow_staggers_him_though_it_is_not_heavy() -> void:
	for amount: float in [15.0, 15.1]:
		await _open(120)
		stage.player.take_hit(amount, FROM)
		await stage.ticks(3)
		assert_eq(stage.player.model.reactions.is_full_body(), amount > 15.0, "%.1f" % amount)
		await after_each()


## Small hits spray nothing, so they may not keep the spray's clock running either.
func test_a_small_hit_leaves_the_spray_alone() -> void:
	await _open(120)
	stage.player.take_hit(1.0, FROM, true)
	await stage.ticks(1)
	var last: float = show.spray.get(&"_last")
	await stage.seconds(0.1)
	stage.player.take_hit(1.0, FROM)
	await stage.ticks(1)
	assert_eq(show.spray.get(&"_last"), last)


func test_his_blood_takes_no_enemys_place() -> void:
	var many := []
	many.resize(30)
	many.fill(74.0)
	var total := 8.0
	for share in HitFeedback.spray_shares(many, 8.0):
		total += share * 74.0
	assert_almost_eq(total, t["limits"]["particles_max"], 0.01)
	assert_eq(HitFeedback.spray_shares([26.0, 26.0, 26.0, 26.0], 8.0), [1.0, 1.0, 1.0, 1.0])


## He is struck on the tick his own axe lands: one kick, the harder of the two.
func test_a_blow_given_and_taken_on_one_tick_kicks_once() -> void:
	await _open(120)
	var chaser := stage.spawn(CHASER, Vector3(0, 0, -1.4)) as MeleeChaser
	await stage.ticks(2)
	stage.player.take_hit(1.0, FROM, true)
	stage.player.attack.swing.contact.emit(Vector3.FORWARD)
	await stage.ticks(1)
	assert_true(chaser.health.life < chaser.health.max_life)
	assert_eq(show.spray.started, 26 + 8)
	assert_almost_eq(show.kick.offset().length(), 4.0, 0.001)


func test_a_flash_never_hides_an_attack_that_is_coming() -> void:
	for path: String in [CHASER, HORSE]:
		await _open(120)
		var mob := stage.spawn(path, Vector3(0, 0, -1.8))
		var brain: ChaserBrain = mob.get(&"brain")
		await stage.ticks(1)
		assert_almost_eq(HitFeedback.flash_on(mob, 0.45), 0.45, 0.001, "not yet")
		for i in 240:
			if brain.state == ChaserBrain.State.WINDUP:
				break
			await stage.ticks(1)
		assert_eq(brain.state, ChaserBrain.State.WINDUP, path)
		stage.player.attack.swing.contact.emit(Vector3.FORWARD)
		assert_eq(brain.state, ChaserBrain.State.WINDUP, "the blow didn't stop it")
		assert_almost_eq(_white(mob), t["limits"]["flash_in_windup_max"], 0.001, path)
		assert_almost_eq(HitFeedback.flash_on(mob, 0.08), 0.08, 0.001, "a weaker one stays")
		await after_each()


func _open(hz: int, dodge: DodgeData = null) -> void:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
	if dodge != null:
		stage.player.dodge_data = dodge
	await stage.settle()
	show = stage.player.get_node(^"Feedback") as HitFeedback
	pulses = []
	tick = 0
	stage.ticked.connect(func() -> void: tick += 1)
	show.edge.pulsed.connect(func(strength: float) -> void: pulses.append([tick, strength]))


## Plays blows, by second, to an edge alone.
func _play(blows: Dictionary, hz: int, seconds: float) -> Array:
	var by_tick := {}
	for at: float in blows:
		by_tick[roundi(at * hz)] = blows[at]
	var edge := HurtFlash.new()
	var answers := []
	var now := [0]
	edge.pulsed.connect(func(strength: float) -> void: answers.append([now[0], strength]))
	for i in ceili(seconds * hz):
		now[0] = i
		if by_tick.has(i):
			edge.hit(t["hero_hits"]["big" if by_tick[i] == "B" else "small"])
		edge._physics_process(1.0 / hz)
	edge.free()
	return answers


## How white the mob's whitest mesh is.
func _white(mob: Node3D) -> float:
	var most := 0.0
	for mesh: MeshInstance3D in mob.find_children("*", "MeshInstance3D", true, false):
		var paint := mesh.material_overlay as StandardMaterial3D
		if paint != null:
			most = maxf(most, paint.albedo_color.a)
	return most
