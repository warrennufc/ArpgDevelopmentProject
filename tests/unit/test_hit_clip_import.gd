extends "res://tests/test_case.gd"
## The staggers of both heroes as Godot imported them. Its importer reads clips at
## 30 frames a second and drops keys unless told not to, and a planted foot then slid
## by up to 2.5 cm although it stands still in the file (#388).

const HEROES: Array[String] = ["hero", "shieldmaiden"]
## Which way each stagger throws the body, in the model's space (it faces +Z).
const PUSH := {
	"stagger_front": Vector3.FORWARD,
	"stagger_back": Vector3.BACK,
	"stagger_left": Vector3.LEFT,
	"stagger_right": Vector3.RIGHT,
}
const MAX_SLIDE := 0.0005


func test_planted_feet_stand_still_in_the_imported_staggers() -> void:
	for hero in HEROES:
		var path := "res://assets/animation/%s_hits.glb" % hero
		var scene: Node3D = (load(path) as PackedScene).instantiate()
		tree.root.add_child(scene)
		var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var metadata := ClipLibrary.read_json(path.get_basename() + ".clips.json")
		for clip: String in PUSH:
			var stances: Dictionary = metadata[clip]["planted_frames"]
			for foot: String in stances:
				for stance: Array in stances[foot]:
					player.play(clip)  # again: it ends on its last frame
					var slide := _slide(player, skeleton, metadata[clip], foot, stance)
					assert_true(
						slide < MAX_SLIDE,
						"%s %s: foot %s slides %.1f mm" % [hero, clip, foot, slide * 1000.0]
					)
		scene.free()


## The furthest the toe joint gets over the ground from where it landed, in metres.
func _slide(
	player: AnimationPlayer, skeleton: Skeleton3D, clip: Dictionary, foot: String, stance: Array
) -> float:
	var toes := skeleton.find_bone("LeftToes" if foot == "l" else "RightToes")
	var push: Vector3 = PUSH[str(player.current_animation)]
	var landed := Vector3.INF
	var worst := 0.0
	for frame in range(int(stance[0]), int(stance[1]) + 1):
		player.seek(frame / float(clip["fps"]), true)
		var at := skeleton.get_bone_global_pose(toes).origin
		at += push * float(clip["root_travel"]["by_frame"][frame])
		at.y = 0.0
		if landed == Vector3.INF:
			landed = at
		worst = maxf(worst, at.distance_to(landed))
	return worst
