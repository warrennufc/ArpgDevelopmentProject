extends "res://tests/test_case.gd"
## No hit-stop, 0 ms on every hit (M, 18 December; #34). Every skill look in
## data/skills/ is played out with the kits that use it, and the attacker, the
## enemy and an enemy standing by are watched on every drawn frame: their clips
## must keep up with the game's clock from the press to well after the hit.

const Showcase := preload("res://scripts/dev/skill_showcase.gd")
const SKILL_DIR := "res://data/skills/"
## Clip time an actor may fall behind the clock over a whole skill, in seconds.
## Well under one 60 fps frame, so a single frozen frame fails.
const MAX_LOST := 0.004
## Fights stand this far apart, so none reaches the next.
const SPACING := 20.0
## Watched after the skill's own length: a stop could be set to start late.
const AFTERMATH := 0.25


func test_nobody_freezes_when_a_skill_hits() -> void:
	await _play_every_skill(false)


func test_nobody_freezes_on_a_critical_killing_blow() -> void:
	await _play_every_skill(true)


## A kit or a look added later must be watched too.
func test_every_skill_look_is_watched() -> void:
	var watched := {}
	for kit: StringName in Showcase.SEQUENCES:
		for skill: SkillFx in _skills_of(kit):
			watched[skill.resource_path] = true
	for file in DirAccess.get_files_at(SKILL_DIR):
		if load(SKILL_DIR + file) is SkillFx:
			assert_true(watched.has(SKILL_DIR + file), file + " is in no showcase sequence")


## The watch itself: a stop of 20 ms, or slow motion, must show.
func test_the_watch_notices_a_stop() -> void:
	var fight := Fight.new()
	tree.root.add_child(fight)
	fight.setup(&"warrior", load(SKILL_DIR + "warrior_basic.tres"))
	for i in 3:  # past the first pose of their idle
		await tree.process_frame
	fight.enemy.set_speed(0.0)
	await tree.create_timer(0.02).timeout
	fight.enemy.set_speed(1.0)
	fight.hero.set_speed(0.5)
	await tree.create_timer(0.1).timeout
	assert_true(fight.lost[fight.enemy] > MAX_LOST, "a frozen enemy is noticed")
	assert_true(fight.lost[fight.hero] > MAX_LOST, "a slowed attacker is noticed")
	assert_true(fight.lost[fight.bystander] <= MAX_LOST, "the others keep moving")
	fight.free()


func _play_every_skill(crit_and_kill: bool) -> void:
	var fights: Array[Fight] = []
	var longest := 0.0
	for kit: StringName in Showcase.SEQUENCES:
		for skill: SkillFx in _skills_of(kit):
			var fight := Fight.new()
			fight.position.x = fights.size() * SPACING
			tree.root.add_child(fight)
			fight.setup(kit, skill)
			fights.append(fight)
			longest = maxf(longest, skill.total_time)
	await tree.process_frame
	for fight in fights:
		fight.start(crit_and_kill)
	# A bolt in flight adds at most this to its skill.
	await tree.create_timer(longest + 0.5 + AFTERMATH).timeout
	for fight in fights:
		_check(fight)
	await _clear(fights)


func _check(fight: Fight) -> void:
	var skill := fight.skill
	if skill.delivery != SkillFx.Delivery.DODGE:
		assert_eq(fight.hits.size(), 1, "%s: hits" % fight.name)
	for who: FxActor in fight.lost:
		var lost: float = fight.lost[who]
		assert_true(
			absf(lost) <= MAX_LOST,
			"%s: the %s's clip is %.1f ms behind the clock" % [fight.name, who.name, lost * 1000.0]
		)
	assert_eq(fight.clock_stops, 0, "%s: frames with the game's clock changed" % fight.name)


func _skills_of(kit: StringName) -> Array[SkillFx]:
	var out: Array[SkillFx] = []
	for step: StringName in Showcase.SEQUENCES[kit]:
		var skill := load(SKILL_DIR + String(step).trim_suffix("!") + ".tres") as SkillFx
		if not out.has(skill):
			out.append(skill)
	return out


func _clear(fights: Array[Fight]) -> void:
	# Let go of sounds still ringing, or they show as leaks when the runner quits.
	for fight in fights:
		for player in fight.find_children("*", "AudioStreamPlayer3D", true, false):
			(player as AudioStreamPlayer3D).stop()
		fight.queue_free()
	await tree.create_timer(0.3).timeout
	SfxBank.clear_cache()


## One attacker, one enemy and one enemy standing by, watched every frame.
class Fight:
	extends Node3D
	var skill: SkillFx
	var hero: FxActor
	var enemy: FxActor
	var bystander: FxActor
	var hits: Array[Dictionary] = []
	## Actor -> seconds its clips are behind the game's clock.
	var lost := {}
	var clock_stops := 0
	var _fx := SkillFxPlayer.new()
	# By actor: the clip and place in it last frame, and whether it has just begun.
	var _clip := {}
	var _at := {}
	var _starting := {}

	func setup(kit: StringName, with: SkillFx) -> void:
		skill = with
		name = "%s %s" % [kit, skill.id]
		# After the actors have moved on this frame, and even in a paused game.
		process_priority = 1000
		process_mode = Node.PROCESS_MODE_ALWAYS
		var reach: float = Showcase.RANGE[kit]
		hero = _actor("attacker", Showcase.CHARACTERS[kit], Vector3.ZERO)
		enemy = _actor("enemy", Showcase.ENEMY, Vector3(0, 0, -reach))
		bystander = _actor("bystander", Showcase.ENEMY, Vector3(2, 0, -reach))
		_fx.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(_fx)
		_fx.hit_landed.connect(func(event: Dictionary) -> void: hits.append(event))

	func start(crit_and_kill: bool) -> void:
		var is_dodge := skill.delivery == SkillFx.Delivery.DODGE
		_fx.perform(skill, hero, null if is_dodge else enemy, crit_and_kill, crit_and_kill)

	func _actor(role: String, scene: PackedScene, at: Vector3) -> FxActor:
		var actor := FxActor.new()
		actor.name = role
		actor.model_scene = scene
		actor.painterly = false
		actor.process_mode = Node.PROCESS_MODE_PAUSABLE
		actor.position = at
		add_child(actor)
		lost[actor] = 0.0
		return actor

	func _process(delta: float) -> void:
		if get_tree().paused or not is_equal_approx(Engine.time_scale, 1.0):
			clock_stops += 1
		for actor: FxActor in lost:
			_watch(actor, delta)

	func _watch(actor: FxActor, delta: float) -> void:
		var clip := StringName(actor.anim.current_animation)
		var at := actor.anim.current_animation_position if clip != &"" else 0.0
		var before: StringName = _clip.get(actor, &"")
		var was_at: float = _at.get(actor, 0.0)
		if clip == &"" and before == &"death":
			return  # only the dead lie still
		_clip[actor] = clip
		_at[actor] = at
		if clip != before or at < was_at:
			_starting[actor] = true  # a new clip, a replay or a loop
			return
		if _starting.get(actor, false) and at == 0.0:
			_starting[actor] = false  # Godot draws a clip's first pose for one frame
			return
		_starting[actor] = false
		var speed := 1.0
		if actor == hero and clip == skill.animation:
			# Windup, then recovery: each at its own set speed, and no third one.
			var rest := skill.recovery_speed(actor.anim.current_animation_length)
			var set_to := actor.anim.get_playing_speed() / actor.anim.speed_scale
			speed = rest if is_equal_approx(set_to, rest) else skill.play_speed()
		lost[actor] += delta - (at - was_at) / speed
