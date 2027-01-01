extends "res://tests/test_case.gd"
## Everything solid on a hero or an enemy carries the mark that keeps the red attack
## circle off it (#444). A new body, or a new part on one, fails here without it. Loose
## bits that fall off a dead body (WaterBreak) lie on the ground and need none.

const CHASER := "res://scenes/world/mobs/melee_chaser.tscn"
const BODIES: Array[String] = [
	"res://scenes/player/player.tscn",
	CHASER,
	"res://scenes/world/mobs/shellback_crab_mob.tscn",
	"res://scenes/world/mobs/each_uisce_mob.tscn",
	"res://scenes/world/mobs/training_dummy.tscn",
]
const WRITES := "stencil_mode write, %d;"


func test_every_solid_part_of_every_body_is_marked() -> void:
	for path in BODIES:
		var body := (load(path) as PackedScene).instantiate() as Node3D
		tree.root.add_child(body)
		await tree.physics_frame
		assert_true(_check(body, path.get_file()) > 0, path + " has parts")
		body.free()


func test_no_mob_scene_is_left_out_of_this_test() -> void:
	for file in DirAccess.get_files_at("res://scenes/world/mobs"):
		var path := "res://scenes/world/mobs/" + file
		if path.ends_with(".tscn") and not path in BODIES:
			# A creature's figure is checked as part of its mob.
			assert_true(path.replace(".tscn", "_mob.tscn") in BODIES, path)


func test_both_heroes_and_worn_armour_are_marked() -> void:
	for shader: Shader in [
		PainterlyLook.PAINTERLY, PainterlyLook.HAIR, PainterlyLook.EYE, WornGear.UNDER_ARMOUR
	]:
		assert_true(_marks(shader), shader.resource_path)


func test_a_dead_chasers_eyes_stay_marked() -> void:
	var chaser := load(CHASER).instantiate() as MeleeChaser
	tree.root.add_child(chaser)
	(chaser.get_node("Figure") as ChaserFigure).darken()
	_check(chaser, "dead chaser")
	chaser.free()


func test_the_circle_shows_through_a_crumbling_chaser_but_not_a_living_one() -> void:
	var scene := load(CHASER) as PackedScene
	var living := scene.instantiate() as MeleeChaser
	var dead := scene.instantiate() as MeleeChaser
	for chaser: MeleeChaser in [living, dead]:
		tree.root.add_child(chaser)
	dead.figure.darken()
	dead.figure.lie(Transform3D.IDENTITY, 0.0)
	_check(dead, "lying")
	dead.figure.lie(Transform3D.IDENTITY, 0.3)
	for part: MeshInstance3D in dead.figure.find_children("*", "MeshInstance3D", true, false):
		var paint := part.get_active_material(0) as BaseMaterial3D
		assert_eq(paint.stencil_mode, BaseMaterial3D.STENCIL_MODE_DISABLED, part.name)
	_check(living, "living")
	living.free()
	dead.free()


func test_the_circle_leaves_the_same_mark_out() -> void:
	var reads := "stencil_mode read, compare_not_equal, %d;" % BodyMark.BODY
	assert_true(AttackRing.SHADER.code.contains(reads))


func test_see_through_paint_is_left_alone() -> void:
	var paint := StandardMaterial3D.new()
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	BodyMark.put(paint)
	BodyMark.put(null)
	assert_eq(paint.stencil_mode, BaseMaterial3D.STENCIL_MODE_DISABLED)


## Checks each solid surface under body and returns how many there are.
func _check(body: Node, label: String) -> int:
	var solid := 0
	for part: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if part is AttackRing or part.mesh == null:
			continue
		for surface in part.mesh.get_surface_count():
			var paint := part.get_active_material(surface)
			var marked := false
			if paint is ShaderMaterial:
				marked = _marks((paint as ShaderMaterial).shader)
			elif paint is BaseMaterial3D:
				var plain := paint as BaseMaterial3D
				if plain.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
					continue
				marked = (
					plain.stencil_mode == BaseMaterial3D.STENCIL_MODE_CUSTOM
					and plain.stencil_flags == BaseMaterial3D.STENCIL_FLAG_WRITE
					and plain.stencil_reference == BodyMark.BODY
				)
			solid += 1
			assert_true(marked, "%s: %s, surface %d" % [label, body.get_path_to(part), surface])
	return solid


func _marks(shader: Shader) -> bool:
	return shader.code.contains(WRITES % BodyMark.BODY)
