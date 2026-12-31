extends "res://tests/test_case.gd"
## The hero's grunts and cries: on the moment, one mouth, never a nuisance (#58).

const VOICE_KINDS := {&"strike": 0.5, &"dodge": 0.5, &"flinch": 0.6, &"stagger": 1.0, &"death": 1.3}
const LEAP := preload("res://data/dodges/warrior_leap.tres")
const DASH := preload("res://data/dodges/ranger_dash.tres")
const BLINK := preload("res://data/dodges/mage_blink.tres")

var stage: CombatStage
var voice: HeroVoice
var tick := 0
## [what, physics tick], in order.
var cries: Array[Array] = []


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func _open(data: DodgeData = LEAP, hz := 60) -> Player:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
	stage.player.dodge_data = data
	stage.aim_at(Vector3(8, 0, 0))
	await stage.settle()
	voice = stage.player.model.voice
	cries.clear()
	tick = 0
	stage.ticked.connect(func() -> void: tick += 1)
	voice.cried.connect(func(what: StringName) -> void: cries.append([what, tick]))
	return stage.player


func _heard() -> Array:
	return cries.map(func(entry: Array) -> StringName: return entry[0])


func _hit(heavy: bool, amount := 1.0) -> void:
	var from := stage.player.global_position + Vector3(2, 0, 0)
	stage.player.vitals.take_hit(amount, from, heavy)
	# The hit clip draws its first frame, then its marker is sent.
	await tree.process_frame
	await tree.process_frame


func test_every_cry_has_takes_that_answer_at_once() -> void:
	var sfx := CombatSfx.new()
	for who: String in ["man", "woman"]:
		for what in HeroVoice.RANK:
			var key := StringName("hero_%s_%s" % [who, what])
			assert_true(sfx.variants(key) >= 3, "%s has 3 takes" % key)
			assert_almost_eq(float(sfx.rows[key]["max_seconds"]), VOICE_KINDS[what], 0.001, key)
			for path in sfx.variant_paths(key):
				# Pain is within 6 dB of its peak at once; an effort may swell a little.
				var share := 0.25 if what in [&"strike", &"dodge"] else 0.5
				var peak: float = WavMeter.read(path)["peak"]
				var start: float = WavMeter.read(path, peak * share)["onset"]
				assert_true(start < 0.06, "%s is loud after %.3f s" % [path, start])


func test_the_heroine_cries_and_breathes_in_her_own_voice_only() -> void:
	var player := await _open()
	voice.voice = &"woman"
	var played: Array[String] = []
	voice.cried.connect(func(_what: StringName) -> void: played.append(String(voice._player.name)))
	player.model.breath.breathed.connect(func(key: StringName) -> void: played.append(key))
	player.model.breath.cycle.exertion = 0.9
	stage.mouse(true)
	await stage.seconds(2.0)
	stage.mouse(false)
	await _hit(true)
	await stage.seconds(1.0)
	await _hit(true, 1e9)
	for what: String in ["strike", "stagger", "death", "breath_in", "breath_out"]:
		var hers := played.filter(func(it: String) -> bool: return "_%s" % what in it)
		assert_true(hers.size() > 0, "%s was heard, in %s" % [what, played])
	for it in played:
		assert_true(it.begins_with("hero_woman_"), "%s is not hers" % it)


func test_a_held_attack_grunts_on_the_first_swing_and_then_only_now_and_then() -> void:
	await _open()
	stage.mouse(true)
	await stage.seconds(6.0)
	stage.mouse(false)
	var swings := ceili(6.0 / stage.player.attack.data.total_time())
	assert_true(cries.size() >= 2, "still heard in a long fight")
	assert_true(cries.size() * 2 < swings, "%d grunts in %d swings" % [cries.size(), swings])
	assert_true(cries[0][1] <= 2, "with the first swing, at tick %d" % cries[0][1])
	for i in range(1, cries.size()):
		assert_eq(cries[i][0], &"strike")
		assert_true((cries[i][1] - cries[i - 1][1]) / 60.0 >= 2.2, "rests in between")


func test_only_the_leap_is_voiced_with_its_push_off() -> void:
	for hz: int in [60, 120]:
		for data: DodgeData in [LEAP, DASH, BLINK]:
			await _open(data, hz)
			await stage.tap(&"dodge")
			await stage.seconds(0.8)
			var label := "%s at %d Hz" % [data.kind, hz]
			if data != LEAP:
				assert_eq(_heard(), [], label)
			else:
				assert_eq(_heard(), [&"dodge"], label)
				# The clip's own mark sits 1/60 s in.
				assert_true(cries[0][1] <= hz / 60 + 1, "%s, tick %d" % [label, cries[0][1]])


func test_a_silent_dodge_ends_the_grunt_it_interrupts() -> void:
	for data: DodgeData in [DASH, BLINK]:
		await _open(data)
		stage.mouse(true)
		await stage.ticks(4)
		assert_true(voice.is_sounding(), "grunting")
		await stage.tap(&"dodge")
		stage.mouse(false)
		await stage.ticks(3)
		assert_eq(_heard(), [&"strike"], data.kind)
		assert_false(voice.is_sounding(), data.kind)


func test_a_dash_does_not_cut_pain() -> void:
	await _open(DASH)
	await _hit(true)
	await stage.tap(&"dodge")
	await stage.ticks(3)
	assert_eq(_heard(), [&"stagger"])
	assert_true(voice.is_sounding())


## The body shows less while a key must be answered, but the blow is still heard.
func test_a_heavy_blow_is_heard_while_moving_and_while_swinging() -> void:
	await _open()
	Input.action_press(&"move_up")
	await stage.seconds(0.5)
	await _hit(false)
	await _hit(true)
	assert_eq(_heard(), [&"flinch", &"stagger"], "moving, just after a light hit")
	Input.action_release(&"move_up")
	await _open()
	stage.mouse(true)
	await stage.ticks(4)
	await _hit(true)
	stage.mouse(false)
	assert_eq(_heard(), [&"strike", &"stagger"], "swinging")
	assert_true(voice.is_sounding())


func test_pain_follows_the_hit_that_shows() -> void:
	await _open()
	await _hit(false)
	assert_eq(_heard(), [&"flinch"])
	await stage.seconds(2.0)
	await _hit(true)
	assert_eq(_heard(), [&"flinch", &"stagger"])
	await stage.seconds(0.1)
	await _hit(true)
	assert_eq(cries.size(), 2, "a second blow at once does not start the cry again")
	await _hit(true, 100000.0)
	assert_eq(_heard(), [&"flinch", &"stagger", &"death"])


func test_a_rain_of_light_hits_is_not_a_rain_of_cries() -> void:
	await _open()
	for i in 40:
		await _hit(false, 0.01)
		await stage.seconds(0.1)
	assert_true(cries.size() in [2, 3], "%d cries in about 4 s" % cries.size())


func test_a_stronger_cry_takes_the_mouth_and_a_weaker_one_waits() -> void:
	await _open()
	assert_true(voice.cry(&"dodge"))
	var first := voice._player
	assert_true(voice.cry(&"stagger"), "pain cuts an effort")
	assert_true(voice._player != first, "on a voice of its own, so the cut can fade")
	await stage.seconds(0.1)
	assert_false(first.playing, "the effort is gone")
	assert_true(voice.is_sounding())
	assert_false(voice.cry(&"strike"), "no effort over pain")
	assert_false(voice.cry(&"flinch"))
	assert_eq(voice._now, &"stagger")
	assert_false(voice.cry(&""), "nothing shown, nothing said")


func test_standing_up_again_is_silent_and_rested() -> void:
	var player := await _open()
	await _hit(true, 100000.0)
	assert_true(voice.is_sounding())
	player.vitals.respawn()
	assert_false(voice.is_sounding())
	assert_eq(_heard(), [&"death"])
	await stage.tap(&"dodge")
	await stage.ticks(3)
	assert_eq(_heard(), [&"death", &"dodge"])
