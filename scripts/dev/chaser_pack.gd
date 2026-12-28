class_name ChaserPack
extends RefCounted
## Puts out a pack of chasers for the five minute playtest of spec 0007: in an
## arc on the side the hero faces, each on a clear spot, in place of every chaser
## that was there.

const CHASER := preload("res://scenes/world/mobs/melee_chaser.tscn")
const ARC_DEGREES := 100.0
## Metres from the hero, the best first.
const DISTANCES: Array[float] = [8.0, 6.5, 9.5, 5.0]
const RADIUS := 0.4
## Where to look when the arc ahead has no room: these arcs don't overlap.
const TURNS: Array[float] = [0.0, 120.0, 240.0]
## Ground this much higher or lower than the hero is the top of a rock.
const STEP := 0.5


static func put_out(hero: Player, count: int) -> void:
	var tree := hero.get_tree()
	_clear_chasers(tree)
	var ahead := -hero.global_basis.z
	for i in count:
		var share := (i + 0.5) / count - 0.5
		var at := _spot(hero, ahead, share * ARC_DEGREES)
		if at != Vector3.INF:
			var chaser := CHASER.instantiate() as MeleeChaser
			chaser.position = at
			hero.get_parent().add_child(chaser)


## A clear spot this many degrees off the way ahead, or INF.
static func _spot(hero: Player, ahead: Vector3, degrees: float) -> Vector3:
	for turn in TURNS:
		var way := ahead.rotated(Vector3.UP, deg_to_rad(degrees + turn))
		for metres in DISTANCES:
			var at := _ground(hero, hero.global_position + way * metres)
			if at != Vector3.INF and MobSpawner.is_clear(hero, at, RADIUS):
				return at
	return Vector3.INF


## The ones standing about would join in, so they go, and their spawners rest.
static func _clear_chasers(tree: SceneTree) -> void:
	for mob in tree.get_nodes_in_group(&"mobs"):
		if mob is MeleeChaser:
			(mob as MeleeChaser).collision_layer = 0
			mob.remove_from_group(&"mobs")
			mob.queue_free()
	for spawner: MobSpawner in tree.get_nodes_in_group(MobSpawner.GROUP):
		if spawner.mob_scene == CHASER:
			spawner.set_physics_process(false)


## The ground under a spot, or INF where there is none.
static func _ground(hero: Player, at: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(
		at + Vector3.UP * 3.0, at + Vector3.DOWN * 3.0, MeleeChaser.WALLS
	)
	var hit := hero.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or absf(hit["position"].y - hero.global_position.y) > STEP:
		return Vector3.INF
	return hit["position"]
