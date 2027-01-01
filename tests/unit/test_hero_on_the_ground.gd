extends "res://tests/test_case.gd"
## The heroes' boots stand on the floor, not in it (#417): measured on the skin itself,
## as it is drawn.

const HEROES: Dictionary = {
	"res://assets/models/soldier/soldier.glb": preload("res://data/animation/hero_locomotion.tres"),
	"res://assets/models/shieldmaiden/shieldmaiden.glb":
	preload("res://data/animation/shieldmaiden_locomotion.tres"),
}
const WASD := Player.ControlScheme.WASD_MOUSE_AIM
## Metres a boot may be above or under the floor.
const CLOSE := 0.005
## The same while the standing pose and a stagger melt into each other.
const MELTING := 0.01
## Which looks at a stagger fall into that, one every four ticks.
const MELTS: Array[int] = [0, 12]
## Ahead of the hero, behind him, and on either side.
const ATTACKERS: Array[Vector3] = [
	Vector3(0, 0, -2), Vector3(0, 0, 2), Vector3(2, 0, 0), Vector3(-2, 0, 0)
]


## The skin of one foot: every point that mostly follows the foot or the toes.
class Boot:
	var points: PackedVector3Array = []
	var bones: Array[PackedInt32Array] = []
	var weights: Array[PackedFloat32Array] = []
	var skin: Skin

	func lowest(skeleton: Skeleton3D, poses: Array[Transform3D]) -> float:
		var low := INF
		for i in points.size():
			var at := Vector3.ZERO
			for j in bones[i].size():
				var pose := poses[skeleton.find_bone(skin.get_bind_name(bones[i][j]))]
				at += pose * (skin.get_bind_pose(bones[i][j]) * points[i]) * weights[i][j]
			low = minf(low, (skeleton.global_transform * at).y)
		return low


var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func test_the_sole_is_as_thick_as_the_settings_say() -> void:
	for path: String in HEROES:
		var body: Node3D = (load(path) as PackedScene).instantiate()
		tree.root.add_child(body)
		var skeleton := _skeleton_of(body)
		var settings: LocomotionSettings = HEROES[path]
		for boot in _boots(body):
			var low := boot.lowest(skeleton, _poses(skeleton))
			assert_almost_eq(-low, settings.boot_sole, 0.001, path.get_file())
		body.free()


func test_he_stands_and_staggers_on_the_floor_with_no_hop_between() -> void:
	for attacker in ATTACKERS:
		await CombatStage.close(stage)
		stage = CombatStage.create(tree, WASD, 60)
		stage.aim_at(Vector3(0, 0, -8))
		await stage.settle()
		await stage.ticks(20)
		var model := stage.player.model
		var boots := _boots(model)
		var drawn: Array[Transform3D] = []
		var see := func() -> void: drawn.assign(_poses(model.skeleton))
		model.skeleton.skeleton_updated.connect(see)
		await stage.ticks(2)
		for boot in boots:
			var low := boot.lowest(model.skeleton, drawn)
			assert_true(absf(low) < CLOSE, "standing: a boot at %.1f cm" % (low * 100.0))
		var hit := model.reactions.react(
			stage.player.global_transform, attacker, HitReactions.Weight.HEAVY
		)
		for i in 16:
			await stage.ticks(4)
			var low := INF
			for boot in boots:
				low = minf(low, boot.lowest(model.skeleton, drawn))
			# One foot always carries him, so the lower one is on the floor.
			var most := MELTING if i in MELTS else CLOSE
			assert_true(absf(low) < most, "%s: lower boot at %.1f cm" % [hit, low * 100.0])


func _skeleton_of(body: Node) -> Skeleton3D:
	return body.find_children("*", "Skeleton3D", true, false)[0]


func _poses(skeleton: Skeleton3D) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():
		out.append(skeleton.get_bone_global_pose(bone))
	return out


func _boots(body: Node) -> Array[Boot]:
	var out: Array[Boot] = []
	for side: String in ["Left", "Right"]:
		var boot := Boot.new()
		for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			if mesh.skin == null or boot.skin != null:
				continue
			for surface in mesh.mesh.get_surface_count():
				_add_points(boot, mesh, surface, side)
		out.append(boot)
	return out


func _add_points(boot: Boot, mesh: MeshInstance3D, surface: int, side: String) -> void:
	var arrays := mesh.mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var each := bones.size() / maxi(points.size(), 1)
	for i in points.size():
		if points[i].y > 0.02:
			continue
		var of := bones.slice(i * each, (i + 1) * each)
		var by := weights.slice(i * each, (i + 1) * each)
		if not str(mesh.skin.get_bind_name(of[by.find(Array(by).max())])).begins_with(side):
			continue
		boot.skin = mesh.skin
		boot.points.append(points[i])
		boot.bones.append(of)
		boot.weights.append(by)
