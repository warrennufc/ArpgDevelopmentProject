extends "res://tests/test_case.gd"
## Nothing may be drawn for the first time in the middle of a fight (#422). What the
## renderer builds is counted with a screen, by tools/perf/first_draw_check.gd; here it
## is checked that the list is whole and that the warm-up leaves no trace.

const MAIN := "res://scenes/main/main.tscn"
const MOBS := "res://scenes/world/mobs"
const CRAB := "res://scenes/world/mobs/shellback_crab_mob.tscn"
const HAUBERK := "res://assets/models/gear/riveted_hauberk_soldier.glb"
## The longest an enemy may take to warn, and to be gone once it is dead, in ticks.
const PATIENCE := 1200

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


## Every enemy there is: the scenes in the folder that are a body to fight.
static func _all_mobs() -> Array[PackedScene]:
	var mobs: Array[PackedScene] = []
	for file in ResourceLoader.list_directory(MOBS):
		var scene := load(MOBS.path_join(file)) as PackedScene
		if &"mobs" in scene.get_state().get_node_groups(0):
			mobs.append(scene)
	return mobs


## What decides how the renderer draws each surface under [param root] that shows.
static func _looks(root: Node) -> Dictionary:
	var looks := {}
	for part: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if not part.is_visible_in_tree():
			continue
		var mesh: Mesh = null
		if part is MeshInstance3D:
			mesh = (part as MeshInstance3D).mesh
		elif part is MultiMeshInstance3D:
			mesh = (part as MultiMeshInstance3D).multimesh.mesh
		for i in mesh.get_surface_count() if mesh != null else 0:
			var paint := part.material_override
			if paint == null and part is MeshInstance3D:
				paint = (part as MeshInstance3D).get_active_material(i)
			elif paint == null:
				paint = mesh.surface_get_material(i)
			for layer: Material in [paint, part.material_overlay]:
				while layer != null:
					looks[[part.get_class(), part.transparency > 0.0, _kind_of(layer)]] = true
					layer = layer.next_pass
	return looks


static func _kind_of(paint: Material) -> Variant:
	if paint is ShaderMaterial:
		return (paint as ShaderMaterial).shader.code.hash()
	var kind := []
	for property in paint.get_property_list():
		# Switches and choices make another shader; colours, numbers and pictures don't.
		if property["type"] in [TYPE_BOOL, TYPE_INT] and property["usage"] & PROPERTY_USAGE_STORAGE:
			if not property["name"] in ["render_priority", "stencil_reference"]:
				kind.append(paint.get(property["name"]))
	return str(kind)


func test_everything_an_enemy_ever_shows_was_drawn_while_loading() -> void:
	var mobs := _all_mobs()
	assert_true(mobs.size() >= 4, "the enemies are found")
	for scene in mobs:
		var kind := scene.resource_path.get_file().get_basename()
		stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
		await stage.settle()
		var drawn := FirstDrawStage.new()
		stage.add_child(drawn)
		drawn.add_mob(scene)
		drawn.fight()
		var prepared := _looks(drawn)
		drawn.let_die()
		prepared.merge(_looks(drawn))
		drawn.free()
		for look: Array in await _live_and_die(scene):
			assert_true(prepared.has(look), "%s shows something never drawn: %s" % [kind, look])
		await CombatStage.close(stage)
		stage = null


## Every look of a real one: it comes, warns, is struck, dies and is gone.
func _live_and_die(scene: PackedScene) -> Dictionary:
	stage.player.health.base_life = 1e9
	stage.player.health.restore_full()
	var mob := stage.spawn(scene.resource_path, Vector3(0, 0, -1.6))
	var looks := _looks(mob)
	stage.hurry(8)
	var warned := mob is TrainingDummy
	for i in PATIENCE:
		if warned:
			break
		await stage.ticks(1)
		looks.merge(_looks(mob))
		for ring: AttackRing in mob.find_children("*", "AttackRing", true, false):
			warned = warned or ring.visible
	assert_true(warned, "it warned of a blow")
	BodyFlash.on(mob, 0.3, 1.0)
	looks.merge(_looks(mob))
	if mob is TrainingDummy:
		return looks
	mob.call(&"take_hit", 1e9, stage.player.global_position, true)
	for i in PATIENCE:
		await stage.ticks(1)
		if not is_instance_valid(mob):
			return looks
		looks.merge(_looks(mob))
	fail("it never went away")
	return looks


func test_an_enemy_is_found_by_the_name_the_zones_call_it() -> void:
	for scene in _all_mobs():
		var roster := scene.resource_path.get_file().get_basename().trim_suffix("_mob")
		assert_eq(FirstDraw.mobs_named(roster), [scene] as Array[PackedScene], roster)
	var both := FirstDraw.mobs_named("nobody_yet+shellback_crab")
	assert_eq(both, [load(CRAB)] as Array[PackedScene], "a pack of two kinds, one still missing")
	assert_eq(FirstDraw.mobs_named("").size(), 0)


func test_the_list_is_the_scenes_own() -> void:
	var main: Node = load(MAIN).instantiate()
	tree.root.add_child(main)
	assert_not_null(main.get_node_or_null(^"FirstDraw") as FirstDraw, "the fighting ground has it")
	var listed := FirstDraw.mobs_in(tree)
	for spawner: MobSpawner in main.find_children("*", "MobSpawner", true, false):
		assert_true(spawner.mob_scene in listed, "%s is on the list" % spawner.name)
	assert_eq(listed.size(), 4, "each kind once")
	main.free()
	var marker := Marker3D.new()
	marker.add_to_group(FirstDraw.PACKS)
	marker.set_meta(FirstDraw.ROSTER, "drowned_oarsman+shellback_crab")
	tree.root.add_child(marker)
	assert_eq(FirstDraw.mobs_in(tree), [load(CRAB)] as Array[PackedScene], "by a pack marker")
	marker.free()


func test_a_zone_walk_has_it_too() -> void:
	var walk := ZoneWalk.new()
	walk.zone_path = "res://scenes/zones/act1/wrack_mothers_lair.tscn"
	tree.root.add_child(walk)
	var first := walk.get_node_or_null(^"FirstDraw") as FirstDraw
	assert_not_null(first)
	assert_true(ChaserPack.CHASER in first.also, "the chasers the test keys put out")
	walk.free()


func test_without_a_screen_it_does_nothing() -> void:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
	var first := FirstDraw.new()
	stage.add_child(first)
	var once := FirstDraw.warm_gear(load(HAUBERK), stage.player)
	await tree.process_frame
	await tree.process_frame
	assert_eq(first.get_child_count(), 0, "no cover")
	assert_eq(stage.find_children("*", "FirstDrawStage", true, false).size(), 0, "no stage")
	assert_false(is_instance_valid(once), "nor for armour")


func test_without_a_screen_nobody_waits_for_it_forever() -> void:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
	var told := [0, 0]
	var first := FirstDraw.new()
	stage.add_child(first)
	first.finished.connect(func() -> void: told[0] += 1)
	var once := FirstDraw.warm_gear(load(HAUBERK), stage.player)
	once.finished.connect(func() -> void: told[1] += 1)
	for i in 4:
		await tree.process_frame
	assert_eq(told, [1, 1], "the scene's own and the one for armour both say so, once")


func test_a_stage_goes_with_the_one_who_set_it() -> void:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
	await stage.settle()
	var nodes := stage.find_children("*", "", true, false).size()
	var first := FirstDraw.new()
	first.also = [load(CRAB)]
	stage.add_child(first)
	first.begin()
	first._process(0.0)
	assert_eq(stage.find_children("*", "FirstDrawStage", true, false).size(), 1, "it stands")
	first.free()
	for i in 2:
		await tree.process_frame
	assert_eq(stage.find_children("*", "FirstDrawStage", true, false).size(), 0, "no frozen crab")
	assert_eq(stage.find_children("*", "", true, false).size(), nodes, "everything is gone")


func test_a_ring_on_the_hero_is_drawn_as_it_will_be_laid() -> void:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
	await stage.settle()
	# As the ring of a Leap's landing: a warning ring with a paint of its own.
	var ring := AttackRing.new()
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = "shader_type spatial;"
	ring.material_override = paint
	stage.player.add_child(ring)
	var drawn := FirstDrawStage.new()
	stage.add_child(drawn)
	drawn.add_effects(stage.player)
	drawn.fight()
	var pictures := drawn.find_children("*", "MeshInstance3D", true, false).filter(
		func(part: MeshInstance3D) -> bool: return part.material_override == paint
	)
	assert_eq(pictures.size(), 1, "with the very paint he will see")
	assert_false(ring.visible, "his own stays hidden")
	assert_eq(ring.mesh.get_surface_count(), 0, "and empty")
	assert_true(paint in drawn.paints(), "the paint is held on to")
	ring.warn(stage.player.global_position, stage.player.global_position, 1.8, 1.0)
	if not pictures.is_empty():
		assert_true(pictures[0].is_visible_in_tree(), "it shows")
		assert_eq(_build(pictures[0].mesh), _build(ring.mesh), "the same kind of mesh")


## What of a mesh decides the pipeline: how its corners are joined and what each holds.
static func _build(mesh: Mesh) -> Array:
	if not mesh is ArrayMesh:
		return [mesh.get_class()]
	var parts := mesh.surface_get_arrays(0)
	var held := range(Mesh.ARRAY_MAX).filter(func(i: int) -> bool: return parts[i] != null)
	return [mesh.surface_get_primitive_type(0), held]


func test_a_voice_may_have_parts_of_its_own() -> void:
	var body := Node3D.new()
	var voice := MobSounds.new()
	var inner := MobSounds.new()
	body.add_child(voice)
	voice.add_child(Node3D.new())
	voice.add_child(inner)
	inner.add_child(Node3D.new())
	for part: Node in body.find_children("*", "", true, false):
		part.owner = body
	var scene := PackedScene.new()
	assert_eq(scene.pack(body), OK)
	body.free()
	var drawn := FirstDrawStage.new()
	tree.root.add_child(drawn)
	var mob := drawn.add_mob(scene)
	assert_not_null(mob, "it came on the stage")
	if mob != null:
		assert_eq(mob.get_child_count(), 0, "without its voices")
	drawn.free()


func test_it_shows_nobody_and_leaves_nothing() -> void:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
	await stage.settle()
	var nodes := stage.find_children("*", "", true, false).size()
	var first := FirstDraw.new()
	first.also = _all_mobs()
	first.gear = [load(HAUBERK)]
	stage.add_child(first)
	var heard := [0]
	stage.player.model.gear.changed.connect(func() -> void: heard[0] += 1)
	first.begin()
	assert_eq(first.get_child_count(), 1, "the cover is up before anything is drawn")
	seed(422)
	var dice := randi()
	seed(422)
	first._process(0.0)
	assert_eq(randi(), dice, "the game's dice are not touched")
	var on_it := stage.find_children("*", "FirstDrawStage", true, false)
	assert_eq(on_it.size(), 1, "the stage stands")
	if on_it.is_empty():
		return
	assert_eq(on_it[0].find_children("*", "MobSounds", true, false).size(), 0, "no sounds")
	assert_eq(tree.get_nodes_in_group(&"mobs").size(), 0, "nobody to aim at")
	await stage.ticks(2)
	var at := stage.player.global_position
	stage.player.collision_layer = 0
	await stage.ticks(1)
	assert_true(MobSpawner.is_clear(stage, at, 2.0), "nobody stands in the way")
	stage.player.collision_layer = 2
	for i in 4:
		await tree.process_frame
	assert_eq(first.get_child_count(), 0, "the cover is off")
	first.free()
	assert_eq(stage.find_children("*", "", true, false).size(), nodes, "everything is gone")
	assert_eq(heard[0], 0, "his own armour was not touched")


func test_the_red_edge_is_on_the_list() -> void:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
	await stage.settle()
	var edges := stage.find_children("*", "HurtFlash", true, false)
	assert_eq(edges.size(), 1)
	var paint := (edges[0].get_child(0) as ColorRect).material
	assert_true(paint in FirstDrawStage.hidden_paints(stage), "the very paint he will see")


func test_armour_is_drawn_as_it_is_worn() -> void:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
	await stage.settle()
	var drawn := FirstDrawStage.new()
	stage.add_child(drawn)
	drawn.add_gear(load(HAUBERK))
	drawn.add_covered_rags(stage.player)
	var prepared := _looks(drawn)
	var kept := drawn.paints()
	drawn.free()
	assert_true(kept.size() > 0, "its paints are held on to")
	var gear := stage.player.model.gear
	prepared.merge(_looks(gear.get_parent()))
	assert_true(gear.wear(WornGear.Slot.CHEST, load(HAUBERK)))
	for look: Array in _looks(gear.get_parent()):
		assert_true(prepared.has(look), "never drawn: %s" % [look])


func test_a_fight_plays_out_the_same_with_it() -> void:
	var courses := []
	for warm: bool in [false, true]:
		stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
		await stage.settle()
		stage.player.health.base_life = 1000.0
		stage.player.health.stamina = 0
		stage.player.health.restore_full()
		var crab := stage.spawn(CRAB, Vector3(0, 0, -2.6))
		if warm:
			var first := FirstDraw.new()
			first.also = _all_mobs()
			stage.add_child(first)
			first.begin()
		stage.hurry(4)
		var course := []
		for i in 4 * 60:
			await stage.ticks(1)
			var life := stage.player.health.life
			course.append([stage.player.global_position, crab.global_position, life])
		courses.append(course)
		await CombatStage.close(stage)
		stage = null
	assert_almost_eq(courses[0][0][2], 1000.0, 0.01, "he begins whole")
	assert_true(courses[0][-1][2] < 995.0, "the crab struck him")
	assert_eq(courses[0], courses[1], "the same places and life on every tick")
