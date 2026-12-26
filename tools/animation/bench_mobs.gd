extends SceneTree
## Prints what one procedural creature costs per frame on this machine's CPU:
##   godot --headless --script res://tools/animation/bench_mobs.gd

const Course := preload("res://tests/support/creature_course.gd")
const FRAMES := 3000


func _initialize() -> void:
	await process_frame
	for who: String in ["shellback_crab", "each_uisce"]:
		for speed: float in [0.0, 3.0]:
			var course := Course.new()
			course.setup(self, "res://scenes/world/mobs/%s.tscn" % who)
			var creature: ProceduralCreature = course.creature
			var at := Vector3.ZERO
			var start := Time.get_ticks_usec()
			for i in FRAMES:
				at.x += speed / 60.0
				creature.advance(1.0 / 60.0, at, 0.0)
			var each := float(Time.get_ticks_usec() - start) / FRAMES
			print(
				(
					"%s at %.0f m/s: %.0f us per frame, %d triangles, %d bones"
					% [
						who,
						speed,
						each,
						creature.triangle_count(),
						creature.skeleton.get_bone_count()
					]
				)
			)
			course.free_creature()
	quit()
