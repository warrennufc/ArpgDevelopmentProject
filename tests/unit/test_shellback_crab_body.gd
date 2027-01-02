extends "res://tests/test_case.gd"
## The Shellback Crab's skinned model on the bones its script makes: it fits the
## rig, keeps to its budget and leaves motion, reach and the eyes as they were.

const Course := preload("res://tests/support/creature_course.gd")
const CRAB := "res://scenes/world/mobs/shellback_crab.tscn"
const RIG := "res://docs/art/blender/creatures/shellback_crab_rig.json"
## Body and eyes together.
const MOST_TRIANGLES := 12000
const MOST_TEXELS := 2048
## The blockout's hatch, in the crab's frame: the motion was keyed round it.
const HATCH_HALF_WIDTH := 0.66
const HATCH_TOP := 0.96
## The blockout's worst (at the slam), measured the same way.
const DEEPEST_BRUSH := 0.026

var _points := PackedVector3Array()
var _owners: Array[StringName] = []


func _course() -> Course:
	var course := Course.new()
	course.setup(tree, CRAB)
	return course


## Every corner of the body at rest, and the bone it hangs on.
func _read_body(creature: ProceduralCreature) -> void:
	_points = PackedVector3Array()
	_owners = []
	var arrays := creature.body_mesh.mesh.surface_get_arrays(0)
	_points = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var each := bones.size() / _points.size()
	for i in _points.size():
		var best := 0
		for k in each:
			if weights[i * each + k] > weights[i * each + best]:
				best = k
		_owners.append(creature.body_mesh.skin.get_bind_name(bones[i * each + best]))


func _posed(creature: ProceduralCreature, i: int) -> Vector3:
	var bone := creature.skeleton.find_bone(_owners[i])
	var rest := creature.skeleton.get_bone_global_rest(bone)
	return creature.skeleton.get_bone_global_pose(bone) * (rest.affine_inverse() * _points[i])


func test_keeps_to_its_budget() -> void:
	var course := _course()
	var crab := course.creature
	var total := 0
	for part: MeshInstance3D in crab.skeleton.find_children("*", "MeshInstance3D", true, false):
		total += part.mesh.get_faces().size() / 3
		assert_eq(part.mesh.get_surface_count(), 1, "one material for " + part.name)
	assert_true(total > 5000 and total <= MOST_TRIANGLES, "%d triangles" % total)
	assert_eq(crab.skeleton.get_bone_count(), 35, "no bone was added")
	var look := crab.body_mesh.get_active_material(0) as ShaderMaterial
	assert_eq(look.shader, PainterlyLook.PAINTERLY)
	for picture: String in ["albedo_tex", "mr_tex", "normal_tex"]:
		var texture: Texture2D = look.get_shader_parameter(picture)
		assert_true(texture.get_width() <= MOST_TEXELS, picture)
	course.free_creature()


## The model was built on a dump of the rig. If the motion data moves a joint,
## dump it again and rebuild, or segments come apart at the joints.
func test_was_built_on_the_rig_as_it_is_now() -> void:
	var course := _course()
	var skeleton := course.creature.skeleton
	var rig: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RIG))
	assert_eq(rig["bones"].size(), skeleton.get_bone_count())
	for bone: Dictionary in rig["bones"]:
		var rest := skeleton.get_bone_global_rest(skeleton.find_bone(bone["name"]))
		var axes: Array[Vector3] = [rest.origin, rest.basis.x, rest.basis.y, rest.basis.z]
		for i in 4:
			var was := Vector3(bone["rest"][i][0], bone["rest"][i][1], bone["rest"][i][2])
			assert_true(axes[i].distance_to(was) < 0.0001, "%s has moved" % bone["name"])
	course.free_creature()


func test_every_bone_carries_its_part() -> void:
	var course := _course()
	_read_body(course.creature)
	for i in course.creature.skeleton.get_bone_count():
		var bone := StringName(course.creature.skeleton.get_bone_name(i))
		assert_true(bone in _owners, "%s moves nothing" % bone)
	course.free_creature()


func test_feet_and_claws_end_where_the_motion_thinks() -> void:
	var course := _course()
	var data := course.creature.data
	_read_body(course.creature)
	var lowest := INF
	for i in _points.size():
		if _owners[i].begins_with("Leg"):
			lowest = minf(lowest, _points[i].y)
	assert_true(lowest > -0.003, "a leg goes %.1f mm into the ground" % (lowest * -1000.0))
	var limbs := {}
	for i in data.legs.size():
		limbs["Leg%d_2" % i] = data.legs[i].foot
	for side in 2:
		limbs["Arm%d_2" % side] = data.arms[side].foot
	for bone: String in limbs:
		var gap := INF
		for i in _points.size():
			if _owners[i] == StringName(bone):
				gap = minf(gap, _points[i].distance_to(limbs[bone]))
		assert_true(gap < 0.003, "%s ends %.1f mm off" % [bone, gap * 1000.0])
	course.free_creature()


func test_the_hatch_stays_inside_the_knees() -> void:
	var course := _course()
	_read_body(course.creature)
	for i in _points.size():
		if _owners[i] == &"Hatch":
			assert_true(absf(_points[i].x) < HATCH_HALF_WIDTH, "too wide at %s" % _points[i])
			assert_true(_points[i].y < HATCH_TOP, "too high at %s" % _points[i])
	course.free_creature()


## How deep legs come into the boards at the slam, in the flinch and in death.
func test_legs_brush_the_hatch_no_deeper_than_the_blockout_did() -> void:
	var acts := {
		"slam": func(c: ProceduralCreature) -> void: c.attack(),
		"flinch": func(c: ProceduralCreature) -> void: c.take_hit(80.0, true, Vector3(0, 0, -3)),
		"death": func(c: ProceduralCreature) -> void: c.die(),
	}
	for act: String in acts:
		var course := _course()
		course.run(0.3, Vector3.ZERO, 0.0, 60)
		_read_body(course.creature)
		(acts[act] as Callable).call(course.creature)
		var deepest := 0.0
		for step in 20:
			course.run(0.05, Vector3.ZERO, 0.0, 60)
			deepest = maxf(deepest, _brush(course.creature))
		assert_true(deepest <= DEEPEST_BRUSH, "%s: %.1f cm" % [act, deepest * 100.0])
		course.free_creature()


## How far the deepest leg corner lies inside the box of the boards.
func _brush(creature: ProceduralCreature) -> float:
	var seat := Transform3D(Basis.from_euler(Vector3(0.07, 0.05, -0.03)), Vector3(0.0, 0.75, 0.02))
	var bone := creature.skeleton.find_bone("Hatch")
	var into := (creature.skeleton.get_bone_global_pose(bone) * seat).affine_inverse()
	var deepest := 0.0
	for i in _points.size():
		if _owners[i].begins_with("Leg"):
			var at := into * _posed(creature, i)
			var inside := minf(0.6 - absf(at.x), 0.6 - absf(at.z))
			deepest = maxf(deepest, minf(inside, 0.05 - absf(at.y)))
	return deepest


func test_grip_opens_the_crusher() -> void:
	var course := _course()
	var crab := course.creature
	course.run(0.3, Vector3.ZERO, 0.0, 60)
	_read_body(crab)
	var shut := _gape(crab)
	crab.attack()
	course.run(0.8, Vector3.ZERO, 0.0, 60)
	assert_true(_gape(crab) > shut + 0.25, "from %.2f to %.2f m" % [shut, _gape(crab)])
	course.free_creature()


## Between the finger's tip and the tip of the hand, on the big claw.
func _gape(creature: ProceduralCreature) -> float:
	var tips := [Vector3.ZERO, Vector3.ZERO]
	var furthest := [0.0, 0.0]
	var wrist := creature.skeleton.find_bone("Arm1_2")
	var into := creature.skeleton.get_bone_global_rest(wrist).affine_inverse()
	for i in _points.size():
		var which := [&"Arm1_2", &"Finger1"].find(_owners[i])
		if which >= 0 and (into * _points[i]).y > furthest[which]:
			furthest[which] = (into * _points[i]).y
			tips[which] = _posed(creature, i)
	return (tips[0] as Vector3).distance_to(tips[1])


func test_only_the_dead_one_loses_its_eyes() -> void:
	var dying := _course()
	var other := _course()
	var eyes := func(c: Course) -> StandardMaterial3D:
		return (c.creature.skeleton.get_node("Glow") as MeshInstance3D).get_active_material(0)
	assert_true(eyes.call(dying) != eyes.call(other), "eyes share a material")
	assert_eq(
		dying.creature.body_mesh.get_active_material(0),
		other.creature.body_mesh.get_active_material(0),
		"bodies share theirs"
	)
	dying.creature.die()
	dying.run(2.4, Vector3.ZERO, 0.0, 60)
	assert_true(eyes.call(dying).albedo_color.is_equal_approx(ShellbackCrab.EYE_OUT))
	assert_eq(eyes.call(other).albedo_color, ShellbackCrab.EYE)
	dying.creature.reset()
	assert_eq(eyes.call(dying).albedo_color, ShellbackCrab.EYE)
	dying.free_creature()
	other.free_creature()


func test_a_hit_whitens_body_and_eyes() -> void:
	var course := _course()
	BodyFlash.on(course.creature, 0.5, 0.05)
	for part: MeshInstance3D in course.creature.find_children("*", "MeshInstance3D", true, false):
		assert_true(part.material_overlay != null, part.name)
	BodyFlash.off(course.creature)
	assert_true(course.creature.body_mesh.material_overlay == null)
	course.free_creature()


## Every bind takes the mesh out of its bone's rest, or the whole body stands wrong.
func test_binds_undo_the_rests() -> void:
	var course := _course()
	var skeleton := course.creature.skeleton
	for part: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		assert_true(part.skin != null and part.skin.get_bind_count() > 0, part.name)
		for i in part.skin.get_bind_count():
			var bone := part.skin.get_bind_bone(i)
			assert_eq(part.skin.get_bind_name(i), StringName(skeleton.get_bone_name(bone)))
			var left := skeleton.get_bone_global_rest(bone) * part.skin.get_bind_pose(i)
			assert_true(left.is_equal_approx(Transform3D.IDENTITY), skeleton.get_bone_name(bone))
	course.free_creature()
