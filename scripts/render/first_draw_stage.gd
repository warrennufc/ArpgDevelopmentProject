class_name FirstDrawStage
extends Node3D
## Where [FirstDraw] sets up what it draws once: real bodies and effects in the real
## scene, under its lights, that do nothing. Freeing it leaves no trace.
##
## Nobody on it thinks, moves, sounds, is hit, is in a group or stands in anyone's way,
## and nothing here rolls the game's dice.

## Share of its size at which armour is drawn during play: less than a pixel.
const UNSEEN := 0.0005
## Every figure a damage number can hold.
const FIGURES := "0123456789"

## Paints on dying bodies that were swapped before they were drawn for the last time.
var _paints: Array[Resource] = []


func _init() -> void:
	process_mode = Node.PROCESS_MODE_DISABLED
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Puts an enemy on the stage that only looks like one.
func add_mob(scene: PackedScene) -> Node3D:
	var mob := scene.instantiate() as Node3D
	var voices := mob.find_children("*", "MobSounds", true, false)
	# From the inmost out: one goes with all it holds.
	voices.reverse()
	for voice: Node in voices:
		voice.free()
	for part: Node in [mob] + mob.find_children("*", "", true, false):
		part.process_mode = Node.PROCESS_MODE_INHERIT
		for group in part.get_groups():
			part.remove_from_group(group)
		if part is CollisionObject3D:
			(part as CollisionObject3D).collision_layer = 0
			(part as CollisionObject3D).collision_mask = 0
	add_child(mob)
	return mob


## Shows all an enemy can show in a fight: its warning on the ground, whatever hangs
## hidden on it, and the flash of a blow.
func fight() -> void:
	for ring: AttackRing in find_children("*", "AttackRing", true, false):
		ring.warn(global_position, global_position, 1.0, 1.0)
	for part: Node3D in find_children("*", "Node3D", true, false):
		part.show()
	var block := HitTable.block(&"weights")
	for weight: String in block:
		BodyFlash.on(self, block[weight]["flash"], 0.0)
	# As if a newer hit had come, so that the flash stays for the frame.
	set_meta(&"flash", get_meta(&"flash") + 1)


## Shows the same enemies dead and half crumbled.
func let_die() -> void:
	_paints = paints()
	for figure: ChaserFigure in find_children("*", "ChaserFigure", true, false):
		figure.darken()
		figure.lie(figure.global_transform, 0.5)


## Puts a copy of every effect that hangs on the hero on the stage: sprays, numbers,
## breath. The hero's own stay as they are. Rings on the ground are laid by [method fight].
func add_effects(hero: Node3D) -> void:
	var done := {}
	for part: GeometryInstance3D in hero.find_children("*", "GeometryInstance3D", true, false):
		var look := [part.get_class(), part.material_override, _mesh_of(part)]
		if part is Label3D:
			look = [(part as Label3D).font, (part as Label3D).font_size]
		var is_body := part is MeshInstance3D and (part as MeshInstance3D).skin != null
		if not is_body and not done.has(look):
			done[look] = true
			add_child(_picture_of(part))


## Puts the hero's rags on the stage as they are painted under armour.
func add_covered_rags(hero: Node3D) -> void:
	for gear: WornGear in hero.find_children("*", "WornGear", true, false):
		var skeleton := gear.get_parent() as Skeleton3D
		for body: MeshInstance3D in skeleton.find_children(
			WornGear.BODY_MESH, "MeshInstance3D", true, false
		):
			var copy := MeshInstance3D.new()
			copy.mesh = body.mesh
			copy.skin = body.skin
			add_child(copy)
			copy.skeleton = copy.get_path_to(skeleton)
			for i in body.mesh.get_surface_count():
				var paint := body.get_active_material(i)
				var made_of := body.mesh.surface_get_material(i).resource_name
				if made_of.begins_with(WornGear.COVERS_ROWS[WornGear.RAGS_ROW]):
					paint = paint.duplicate()
					(paint as ShaderMaterial).shader = WornGear.UNDER_ARMOUR
				copy.set_surface_override_material(i, paint)


## Puts a piece of armour on the stage, painted as [WornGear] paints it.
func add_gear(piece: PackedScene) -> void:
	var made := piece.instantiate()
	PainterlyLook.apply(made)
	add_child(made)


## Puts the looks of [FxFactory] on the stage, from which the skills and the states
## ([StatusFx]) are made. Its own emitters would roll the game's dice.
func add_skill_effects() -> void:
	var additive := {true: true}
	for state: StringName in StatusFx.PRESETS:
		additive[not StatusFx.PRESETS[state].get("mixed", false)] = true
	for light: bool in additive:
		var quad := QuadMesh.new()
		quad.material = FxFactory.sprite_material(light)
		add_child(_many(quad, true, true))
	FxFactory.glow(self, global_position, Color.WHITE, 0.1)
	# The first lamp of a scene makes the renderer build everything once more.
	FxFactory.light(self, global_position, Color.WHITE, 0.1)
	FxFactory.ring(self, global_position, Color.WHITE, 0.1)


## Every paint on the stage, to be held on to.
func paints() -> Array[Resource]:
	var all: Array[Resource] = _paints.duplicate()
	for part: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		var on_it: Array[Material] = [part.material_override, part.material_overlay]
		var mesh := _mesh_of(part)
		for i in mesh.get_surface_count() if mesh != null else 0:
			on_it.append(mesh.surface_get_material(i))
			if part is MeshInstance3D:
				on_it.append((part as MeshInstance3D).get_surface_override_material(i))
		for paint in on_it:
			if paint != null and paint not in all:
				all.append(paint)
	return all


## Paints of their own on what is laid over the screen but hidden now, such as the red
## edge when the hero is hurt.
static func hidden_paints(scene: Node) -> Array[Material]:
	var all: Array[Material] = []
	for item: CanvasItem in scene.find_children("*", "CanvasItem", true, false):
		if item.material != null and not item.visible and item.material not in all:
			all.append(item.material)
	return all


static func _mesh_of(part: GeometryInstance3D) -> Mesh:
	if part is MeshInstance3D:
		return (part as MeshInstance3D).mesh
	if part is MultiMeshInstance3D and (part as MultiMeshInstance3D).multimesh != null:
		return (part as MultiMeshInstance3D).multimesh.mesh
	return null


## The same thing to the renderer, without the script that moves it.
static func _picture_of(part: GeometryInstance3D) -> GeometryInstance3D:
	var picture: GeometryInstance3D
	if part is Label3D:
		picture = part.duplicate(0)
		(picture as Label3D).text = FIGURES
		picture.show()
	elif part is MultiMeshInstance3D and (part as MultiMeshInstance3D).multimesh != null:
		var many := (part as MultiMeshInstance3D).multimesh
		picture = _many(many.mesh, many.use_colors, many.use_custom_data)
	elif part is AttackRing:
		# It has no mesh until it warns, and then another kind than a streak.
		picture = AttackRing.new()
	else:
		picture = MeshInstance3D.new()
		var mesh := _mesh_of(part)
		# A streak has no mesh until something moves.
		var is_empty := mesh == null or mesh.get_surface_count() == 0
		(picture as MeshInstance3D).mesh = _streak() if is_empty else mesh
	picture.material_override = part.material_override
	picture.cast_shadow = part.cast_shadow
	return picture


static func _many(mesh: Mesh, colors: bool, custom: bool) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = colors
	many.use_custom_data = custom
	many.mesh = mesh
	many.instance_count = 1
	many.set_instance_transform(0, Transform3D.IDENTITY)
	var picture := MultiMeshInstance3D.new()
	picture.multimesh = many
	picture.custom_aabb = AABB(-Vector3.ONE, Vector3.ONE * 2.0)
	return picture


## One triangle as a blade's streak is made: places, colours and spots on the picture.
static func _streak() -> Mesh:
	var streak := ImmediateMesh.new()
	streak.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for corner: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.UP]:
		streak.surface_set_color(Color.WHITE)
		streak.surface_set_uv(Vector2.ZERO)
		streak.surface_add_vertex(corner * 0.1)
	streak.surface_end()
	return streak
