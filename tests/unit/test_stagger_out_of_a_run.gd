extends "res://tests/test_case.gd"
## A heavy hit on a hero who is moving (#449): while the run melts into the stagger both boots stay
## on or over the floor, step instead of being dragged, and the knees don't snap. Measured on the
## drawn skin of both heroes, without a window or real time.

const FIGURES: Dictionary = {"soldier": "hero", "shieldmaiden": "shieldmaiden"}
const RATES: Array[int] = [60, 144]
## Metres a boot may be under the floor.
const DEPTH := 0.01
## Degrees a knee may turn on the first frame of a hit. It is the blow itself, as before #449.
const KICK := 37.0
## Degrees a second a knee may turn after that, which is no more in a frame than the blow. Up to
## 1400 before #449, when no knee had to lift a foot out of the ground.
const KNEE_SPEED := 2400.0
## Metres a foot may be carried over the ground with its boot down, as a run melts away. Up to
## 1.2 before #449, most of it under the floor, and 0.38 before #493, when he still turned to his
## aim in a stagger and took his feet with him. What is left is the run's own stride fading out.
const DRAG := 0.3
const MELT := 0.14
const LAST := 0.95

const SIDES: Array[Vector3] = [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]
const ON := HitReactions.Weight.HEAVY


## One hero with his animator, run by hand.
class Figure:
	var body: Node3D
	var skeleton: Skeleton3D
	var animator := HeroAnimator.new()
	var reactions := HitReactions.new()
	var capsule := LocomotionScenarios.Capsule.new()
	var sole: float
	var delta: float
	## Lowest skin of each boot, place of each foot and bend of each knee, as last drawn.
	var low := [0.0, 0.0]
	var feet := [Vector3.ZERO, Vector3.ZERO]
	var knees := [0.0, 0.0]
	var head := Vector3.ZERO
	## Per boot: [bones, points in those bones times their weights].
	var _skins: Array[Array] = [[], []]

	func _init(tree: SceneTree, model: String, clips: String, rate: int) -> void:
		delta = 1.0 / rate
		body = (load("res://assets/models/%s/%s.glb" % [model, model]) as PackedScene).instantiate()
		tree.root.add_child(body)
		skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
		skeleton.modifier_callback_mode_process = (Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL)
		var base := "res://assets/animation/%s_" % clips
		reactions.clip_scene = load(base + "hits.glb")
		reactions.clip_data = load(base + "hits.clips.json")
		skeleton.add_child(reactions)
		animator.settings = load("res://data/animation/%s_locomotion.tres" % clips)
		sole = animator.settings.boot_sole
		animator.setup(skeleton, ClipLibrary.open(base + "locomotion.glb"))
		_read_skin()
		reactions.modification_processed.connect(_see)

	func free_all() -> void:
		animator.free()
		body.free()

	func tick(move: Vector3, aim: Vector3) -> void:
		var inputs := LocomotionScenarios.Inputs.new()
		inputs.move = move
		inputs.aim = aim
		if move != Vector3.ZERO:
			reactions.cancel_stagger()
		capsule.position += reactions.take_travel(delta)
		if reactions.holds_facing():
			inputs.aim = Vector3.FORWARD.rotated(Vector3.UP, capsule.facing)
		capsule.drive(animator, inputs, delta)
		skeleton.advance(delta)
		skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)

	func hit(from: Vector3) -> void:
		var at := Transform3D(Basis(Vector3.UP, capsule.facing), capsule.position)
		reactions.react(at, at * from, ON)

	func _see() -> void:
		var poses: Array[Transform3D] = []
		for bone in skeleton.get_bone_count():
			poses.append(skeleton.get_bone_global_pose(bone))
		var place := Transform3D(Basis(Vector3.UP, capsule.facing + PI), capsule.position)
		for i in 2:
			var side: String = ["Left", "Right"][i]
			var least := INF
			for point: Array in _skins[i]:
				var y := 0.0
				for j in point[0].size():
					var pose := poses[point[0][j]]
					y += (pose * (point[1][j] as Vector3)).y * point[2][j]
				least = minf(least, y)
			low[i] = least + sole
			var hip := poses[skeleton.find_bone(side + "UpperLeg")].origin
			var knee := poses[skeleton.find_bone(side + "LowerLeg")].origin
			var ankle := poses[skeleton.find_bone(side + "Foot")].origin
			knees[i] = rad_to_deg((knee - hip).angle_to(ankle - knee))
			feet[i] = place * poses[skeleton.find_bone(side + "Toes")].origin
		head = place * poses[skeleton.find_bone("Head")].origin

	## Every point of the skin under the bare foot that mostly follows a foot or its toes.
	func _read_skin() -> void:
		for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			for surface in mesh.mesh.get_surface_count() if mesh.skin != null else 0:
				_read_surface(mesh.skin, mesh.mesh.surface_get_arrays(surface))

	func _read_surface(skin: Skin, arrays: Array) -> void:
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var each := bones.size() / maxi(points.size(), 1)
		for i in points.size():
			if points[i].y > 0.0:
				continue
			var out: Array[Array] = [[], [], []]
			var leads := ""
			var most := 0.0
			for j in range(i * each, (i + 1) * each):
				if weights[j] <= 0.0:
					continue
				var bone := skin.get_bind_name(bones[j])
				out[0].append(skeleton.find_bone(bone))
				out[1].append(skin.get_bind_pose(bones[j]) * points[i])
				out[2].append(weights[j])
				if weights[j] > most:
					most = weights[j]
					leads = bone
			for side in 2:
				if leads.begins_with(["Left", "Right"][side]):
					_skins[side].append(out)


## What the worst moment of some hits was.
class Worst:
	var depth := 0.0
	var depth_at := ""
	## Degrees a knee turned on the first frame of a hit, and how fast at most after it.
	var kick := 0.0
	var knee := 0.0
	var knee_at := ""
	var drag := 0.0
	var drag_at := ""
	## Least a head moved on the first frame of a hit.
	var answer := INF


var figure: Figure
var _first_head := Vector3.ZERO


func after_each() -> void:
	if figure != null:
		figure.free_all()
		figure = null


func test_no_boot_goes_under_the_floor_however_he_was_moving() -> void:
	for model: String in FIGURES:
		for rate in RATES:
			var worst := _worst_of(model, rate)
			var who := "%s at %d Hz: " % [model, rate]
			assert_true(
				worst.depth < DEPTH,
				who + "a boot %.1f cm deep, %s" % [worst.depth * 100.0, worst.depth_at]
			)
			assert_true(
				worst.knee < KNEE_SPEED,
				who + "a knee at %.0f degrees a second, %s" % [worst.knee, worst.knee_at]
			)
			assert_true(worst.kick < KICK, who + "a knee snapped %.0f degrees" % worst.kick)
			assert_true(
				worst.drag < DRAG, who + "a foot dragged %.2f m, %s" % [worst.drag, worst.drag_at]
			)
			assert_true(
				worst.answer > 0.04, who + "the head moved %.3f m on the first frame" % worst.answer
			)


## Hits out of a run, on the way to a stop, in a turn, in a stagger, and one he runs out of.
func _worst_of(model: String, rate: int) -> Worst:
	var worst := Worst.new()
	figure = Figure.new(tree, model, FIGURES[model], rate)
	var count := 0
	for how: String in ["run", "stop", "turn", "again", "leave"]:
		for side in SIDES:
			for step in 3:
				count += 1
				_play(worst, how, side, 0.4 + step * 0.07 + count * 0.013)
	figure.free_all()
	figure = null
	return worst


func _play(worst: Worst, how: String, side: Vector3, run_for: float) -> void:
	var ahead := Vector3.FORWARD
	figure.reactions.revive()
	figure.capsule = LocomotionScenarios.Capsule.new()
	figure.animator.reset(Vector3.ZERO, 0.0)
	_ticks(run_for, ahead, ahead)
	if how == "turn":
		_ticks(0.05, Vector3.RIGHT, Vector3.RIGHT)
	elif how == "stop":
		_ticks(0.07, Vector3.ZERO, ahead)
	var name := "%s, hit from %s after %.2f s" % [how, side, run_for]
	if how == "again" or how == "leave":
		_watch(worst, side, run_for * 0.3, name)
	if how == "leave":
		_follow(worst, 0.3, Vector3.LEFT, name)
	else:
		_watch(worst, side if how != "again" else -side, LAST, name)


func _ticks(seconds: float, move: Vector3, aim: Vector3) -> void:
	for i in roundi(seconds / figure.delta):
		figure.tick(move, aim)


func _watch(worst: Worst, side: Vector3, seconds: float, name: String) -> void:
	var head := figure.head
	figure.hit(side)
	_follow(worst, seconds, Vector3.ZERO, name)
	worst.answer = minf(worst.answer, _first_head.distance_to(head))


func _follow(worst: Worst, seconds: float, move: Vector3, name: String) -> void:
	var drag := [0.0, 0.0]
	for i in roundi(seconds / figure.delta):
		var knees := figure.knees.duplicate()
		var feet := figure.feet.duplicate()
		var low := figure.low.duplicate()
		figure.tick(move, Vector3.FORWARD)
		if i == 0:
			_first_head = figure.head
		for foot in 2:
			if -figure.low[foot] > worst.depth:
				worst.depth = -figure.low[foot]
				worst.depth_at = "%s, %.2f s in" % [name, i * figure.delta]
			var speed := absf(figure.knees[foot] - knees[foot]) / figure.delta
			if i == 0:
				worst.kick = maxf(worst.kick, speed * figure.delta)
			elif speed > worst.knee:
				worst.knee = speed
				worst.knee_at = "%s, %.2f s in" % [name, i * figure.delta]
			if move == Vector3.ZERO and i * figure.delta < MELT:
				if maxf(low[foot], figure.low[foot]) < 0.01:
					drag[foot] += LocomotionMath.flat(figure.feet[foot] - feet[foot]).length()
				if drag[foot] > worst.drag:
					worst.drag = drag[foot]
					worst.drag_at = name
