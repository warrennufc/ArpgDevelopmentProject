extends "res://tests/test_case.gd"
## The drawn body of the ordinary enemy (spec 0007, "How it must read"): its feet stay on
## the ground, its blow comes down on the tick that hurts, and a hit shows at once.

const FREE_CLOCK := true
const CHASER := "res://scenes/world/mobs/melee_chaser.tscn"
const DATA := preload("res://data/enemies/chaser.tres")
const RATES: Array[int] = [60, 120]
## Spec 0003, foot_slide_max, in metres a step.
const FOOT_SLIDE_MAX := 0.05
const TOES: Array[String] = ["LeftToes", "RightToes"]
## Most a joint turns in a second, in degrees, unless a hit throws it about: a fast arm
## at the top of a blow does about 1,500.
const MOST_A_SECOND := 2400.0

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func test_its_feet_stay_put_as_it_chases_and_as_it_circles() -> void:
	for hz in RATES:
		for degrees: float in [0.0, 25.0, 45.0, 65.0, 90.0, 270.0]:
			var chaser := await _puppet(hz)
			var way := Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(degrees))
			var slides := await _slides(chaser, way, 3.0)
			var label := "%d Hz, %.0f degrees" % [hz, degrees]
			assert_true(slides.size() >= 6, "%s: %d steps" % [label, slides.size()])
			for slide in slides:
				assert_true(slide < FOOT_SLIDE_MAX, "%s: a foot slid %.3f m" % [label, slide])


func test_standing_it_turns_on_feet_that_step() -> void:
	var chaser := await _puppet(60)
	var body := chaser.figure.body
	for i in 30:
		_show(chaser, Vector3.ZERO)
	var stood := [_toes(chaser, 0), _toes(chaser, 1)]
	var slid := 0.0
	var steps := 0
	# As fast as the hero can run round it.
	for i in 90:
		chaser.rotation.y += deg_to_rad(3.0)
		var was := [body._feet[0].step, body._feet[1].step]
		_show(chaser, Vector3.ZERO)
		for side in 2:
			var now := _toes(chaser, side)
			if was[side] < 0.0 and body._feet[side].step < 0.0:
				slid = maxf(slid, LocomotionMath.flat(now - stood[side]).length())
			elif was[side] < 0.0:
				steps += 1
			stood[side] = now
	assert_true(slid < 0.01, "a standing foot went %.3f m in a frame" % slid)
	assert_true(steps >= 4, "it took %d steps" % steps)


func test_its_blow_comes_down_on_the_tick_that_hurts() -> void:
	for hz in RATES:
		for windup: float in [0.4, 0.6, 0.9]:
			var chaser := await _face_one(hz)
			var body := chaser.figure.body
			chaser.brain.windup_time = windup
			await _until(chaser, ChaserBrain.State.WINDUP)
			var label := "%d Hz, %.1f s" % [hz, windup]
			assert_true(body._striking, label + ": it begins on the first tick")
			assert_eq(body._strike_at, 0.0, label)
			var landed := [0]
			chaser.struck.connect(func(_hurt: bool) -> void: landed[0] += 1)
			while landed[0] == 0:
				assert_true(body._strike_at < body._kit.contact, label + ": not before")
				await stage.ticks(1)
			assert_almost_eq(body._strike_at, body._kit.contact, 0.0001, label)
			await stage.ticks(1)
			assert_almost_eq(body._strike_at, body._kit.contact + 1.0 / hz, 0.0001, label)


## Spec 0007, "How it must read": up early, down in the circle, and low until it is over.
func test_its_oar_goes_up_and_comes_down_in_the_circle() -> void:
	var chaser := await _face_one(120)
	await _until(chaser, ChaserBrain.State.WINDUP)
	chaser.figure.body.set_process(false)
	var body := chaser.figure.body
	var middle := chaser.global_position
	for i in 120:
		await stage.ticks(1)
		body.show_at(chaser.global_transform, 1.0 / 120.0, 1.0)
		var tip := _oar_tip(chaser)
		var seconds := body._strike_at
		if seconds > 0.2 and seconds < 0.45:
			var head := _place_of(chaser, "Head").origin
			assert_true(tip.y > head.y + 0.6, "%.2f s: %.2f m up" % [seconds, tip.y - head.y])
		if absf(seconds - body._kit.contact) < 0.004:
			var away := MeleeChaser.planar_distance(middle, tip)
			assert_true(away >= 2.0 and away <= 2.4, "it strikes %.2f m away" % away)
			assert_true(tip.y < 1.0, "%.2f m over the ground" % tip.y)


func test_a_hit_bends_its_trunk_away_at_once_and_its_feet_stay() -> void:
	for degrees: float in [0.0, 90.0, 180.0, 270.0]:
		for windup: bool in [false, true]:
			var chaser := await _puppet(60)
			if windup:
				chaser.brain._enter(ChaserBrain.State.WINDUP)
			for i in 30:
				if windup:
					chaser.brain._timer = 0.3
				_show(chaser, Vector3.ZERO)
			var trunk := _trunk(chaser)
			var feet := [_toes(chaser, 0), _toes(chaser, 1)]
			var way := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(degrees))
			chaser.figure.rock_away(chaser.global_position - way)
			_show(chaser, Vector3.ZERO)
			var bent := _trunk(chaser)
			var label := "%.0f degrees%s" % [degrees, ", winding up" if windup else ""]
			var least := 10.0 if windup else 20.0
			var turned := rad_to_deg(bent.angle_to(trunk))
			assert_true(turned >= least, "%s: %.1f degrees in the first frame" % [label, turned])
			assert_true((bent - trunk).dot(way) > 0.1, label + ": away from the blow")
			for side in 2:
				var moved: float = _toes(chaser, side).distance_to(feet[side])
				assert_true(moved < 0.03, "%s: a foot went %.3f m" % [label, moved])


func test_nothing_it_goes_through_makes_a_joint_jump() -> void:
	var rng := RandomNumberGenerator.new()
	var fastest := 0.0
	var worst := ""
	for fight in 3:
		rng.seed = 700 + fight
		stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
		await stage.settle()
		stage.player.health.life_regen_per_second = 1e6
		stage.player.set_physics_process(false)
		var mobs: Array[MeleeChaser] = []
		for i in 4:
			var at := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * (3.0 + i)
			mobs.append(stage.spawn(CHASER, at) as MeleeChaser)
			mobs[i].figure.body.set_process(false)
			mobs[i].health.base_life = 1e9
			mobs[i].health.restore_full()
		var was: Array[Array] = [[], [], [], []]
		var faced := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
		for tick in 480:
			await stage.ticks(1)
			if tick % 90 == 0:
				stage.player.position = Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3))
			for i in 4:
				var mob := mobs[i]
				var hit := rng.randf() < 0.01
				if hit:
					mob.take_hit(1.0, stage.player.global_position)
					mob.push_away(stage.player.global_position, 0.8, rng.randf() < 0.3)
				mob.figure.body.show_at(mob.global_transform, 1.0 / 60.0, 1.0)
				var now := _joints(mob)
				# Over a foot that stays put, its joints turn as fast as the whole body does.
				var round := absf(angle_difference(faced[i], mob.rotation.y))
				faced[i] = mob.rotation.y
				if not hit and not was[i].is_empty():
					for bone in now.size():
						var turned: float = (
							rad_to_deg(now[bone].angle_to(was[i][bone]) - round) * 60.0
						)
						if turned > fastest:
							fastest = turned
							worst = (
								"%s, fight %d, tick %d, %s"
								% [
									mob.figure.body._rig.names[bone],
									fight,
									tick,
									ChaserBrain.State.keys()[mob.brain.state]
								]
							)
				was[i] = now
		await CombatStage.close(stage)
		stage = null
	print("  fastest joint %.0f degrees a second: %s" % [fastest, worst])
	assert_true(fastest < MOST_A_SECOND, "%.0f degrees a second: %s" % [fastest, worst])


func test_a_pack_does_not_march_in_step() -> void:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
	await stage.settle()
	stage.camera.size = 30.0
	var mobs: Array[MeleeChaser] = []
	for i in 6:
		mobs.append(stage.spawn(CHASER, Vector3(i * 1.5 - 4.0, 0, -9.0)) as MeleeChaser)
	await stage.seconds(1.5)
	var sum := Vector2.ZERO
	for mob in mobs:
		assert_true(mob.walking() != Vector3.ZERO, "it walks")
		sum += Vector2.from_angle(mob.figure.body._phase * TAU)
	assert_true(sum.length() / mobs.size() < 0.5, "all on the same foot")


func test_it_shares_its_skin_and_keeps_its_own_eyes_out() -> void:
	var first := await _puppet(60)
	var second := stage.spawn(CHASER, Vector3(2, 0, 0)) as MeleeChaser
	for part in ["Body", "Oar", "Body_EyeLeft"]:
		var one := first.figure.find_child(part, true, false) as MeshInstance3D
		var two := second.figure.find_child(part, true, false) as MeshInstance3D
		assert_true(one.mesh == two.mesh, part)
	first.figure.darken()
	var eye := second.figure.find_child("Body_EyeLeft", true, false) as MeshInstance3D
	assert_true(eye.material_override == null, "the other one still sees")


func test_its_fingers_close_round_the_oar_and_let_go_in_death() -> void:
	var chaser := await _puppet(60)
	_show(chaser, Vector3.ZERO)
	var skeleton := _skeleton(chaser)
	var oar := chaser.figure.find_child("Oar", true, false) as MeshInstance3D
	var shaft := (_place_of(chaser, "RightHand") * oar.transform).affine_inverse()
	for side in ["Left", "Right"]:
		for finger in ["Index", "Middle", "Ring", "Little"]:
			var at := shaft * _place_of(chaser, "%s%sDistal" % [side, finger]).origin
			var gap := Vector2(at.x, at.z).length()
			assert_true(gap < 0.05, "%s %s: %.3f m off the shaft" % [side, finger, gap])
	var bone := skeleton.find_bone("RightMiddleProximal")
	var gripped := skeleton.get_bone_pose_rotation(bone)
	chaser.figure.darken()
	for i in 40:
		chaser.figure.body._go_limp(1.0 / 60.0)
	assert_true(skeleton.get_bone_pose_rotation(bone).angle_to(gripped) > 0.2, "hands fall open")


## Lit by the zone alone it is as dark or as pale as the ground, and the tell is lost.
func test_its_oar_gives_light_of_its_own() -> void:
	var chaser := await _puppet(60)
	var oar := chaser.figure.find_child("Oar", true, false) as MeshInstance3D
	var wood := oar.get_active_material(0) as BaseMaterial3D
	assert_true(wood.emission_enabled)
	assert_true((wood.emission * wood.emission_energy_multiplier).get_luminance() > 0.2)


func test_only_those_in_the_picture_are_posed() -> void:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
	await stage.settle()
	stage.camera.size = 18.0
	stage.aim_at(Vector3.ZERO)
	var near := stage.spawn(CHASER, Vector3(4, 0, 0)) as MeleeChaser
	var far := stage.spawn(CHASER, Vector3(60, 0, 0)) as MeleeChaser
	await stage.seconds(0.2)
	assert_false(near.figure.body._fresh)
	assert_true(far.figure.body._fresh, "nobody sees it")


## One that goes where a test sends it, drawn when the test says so.
func _puppet(hz: int) -> MeleeChaser:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
	await stage.settle()
	var chaser := stage.spawn(CHASER, Vector3.ZERO) as MeleeChaser
	chaser.set_physics_process(false)
	chaser.figure.body.set_process(false)
	chaser.brain._enter(ChaserBrain.State.CHASE)
	return chaser


func _face_one(hz: int) -> MeleeChaser:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
	await stage.settle()
	return stage.spawn(CHASER, Vector3(0, 0, -2.0)) as MeleeChaser


func _until(chaser: MeleeChaser, state: ChaserBrain.State) -> void:
	for i in 3 * stage.hz:
		await stage.ticks(1)
		if chaser.brain.state == state:
			return
	fail("it never came to %s" % ChaserBrain.State.keys()[state])


## One tick and the frame drawn on it.
func _show(chaser: MeleeChaser, walking: Vector3) -> void:
	var delta := 1.0 / stage.hz
	chaser._weight.velocity = walking
	chaser.global_position += walking * delta
	chaser.figure.pose(delta, chaser.brain.windup_share())
	chaser.figure.body.show_at(chaser.global_transform, delta, 1.0)


## Sends it along way at its walking speed: how far each foot slid in each of its steps
## over the ground, once it is at full speed.
func _slides(chaser: MeleeChaser, way: Vector3, seconds: float) -> PackedFloat32Array:
	var found := PackedFloat32Array()
	var body := chaser.figure.body
	var landed: Array[Vector3] = [Vector3.INF, Vector3.INF]
	var farthest := PackedFloat32Array([0.0, 0.0])
	for i in roundi(seconds * stage.hz):
		var speed := minf(DATA.move_speed, DATA.speed_up * (i + 1.0) / stage.hz)
		_show(chaser, way * speed)
		if i < 0.6 * stage.hz:
			continue
		var loop: ClipLibrary.Clip = body._kit.loops[body._most]
		for side in 2:
			if loop.is_planted(side, body._phase):
				var at := LocomotionMath.flat(_toes(chaser, side))
				if landed[side] == Vector3.INF:
					landed[side] = at
				farthest[side] = maxf(farthest[side], at.distance_to(landed[side]))
			elif landed[side] != Vector3.INF:
				found.append(farthest[side])
				landed[side] = Vector3.INF
				farthest[side] = 0.0
	return found


func _skeleton(chaser: MeleeChaser) -> Skeleton3D:
	return chaser.figure.body._skeleton


func _toes(chaser: MeleeChaser, side: int) -> Vector3:
	var skeleton := _skeleton(chaser)
	var bone := skeleton.find_bone(TOES[side])
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin


func _oar_tip(chaser: MeleeChaser) -> Vector3:
	var oar := chaser.figure.find_child("Oar", true, false) as MeshInstance3D
	var box := oar.mesh.get_aabb()
	var at := _place_of(chaser, "RightHand") * oar.transform
	return at * Vector3(box.get_center().x, box.end.y, box.get_center().z)


func _place_of(chaser: MeleeChaser, bone: String) -> Transform3D:
	var skeleton := _skeleton(chaser)
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))


func _trunk(chaser: MeleeChaser) -> Vector3:
	var skeleton := _skeleton(chaser)
	var bone := skeleton.find_bone("UpperChest")
	return skeleton.global_basis * skeleton.get_bone_global_pose(bone).basis.y.normalized()


func _joints(chaser: MeleeChaser) -> Array[Quaternion]:
	var turns: Array[Quaternion] = []
	for bone in chaser.figure.body._rig.bones:
		turns.append(_skeleton(chaser).get_bone_pose_rotation(bone))
	return turns
