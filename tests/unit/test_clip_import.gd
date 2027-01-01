extends "res://tests/test_case.gd"
## Every clip library plays as it is in its file. Unless told otherwise, Godot's
## importer reads a .glb at 30 frames a second and drops keys it thinks nobody will
## miss, and a foot was then up to 11 cm off its place in the dash (#416).

const FOLDER := "res://assets/animation/"
## Finer than any clip is made at, so that each of its frames is read as it is.
const FILE_FPS := 120.0
## Metres any joint may be from its place in the file.
const MOST_OFF := 0.0005


func test_every_library_plays_as_it_is_in_its_file() -> void:
	var checked := 0
	for file in DirAccess.get_files_at(FOLDER):
		if file.get_extension() == "glb":
			_check_library(FOLDER + file)
			checked += 1
	assert_true(checked >= 7, "found only %d clip libraries" % checked)


func _check_library(path: String) -> void:
	var imported := _Body.new((load(path) as PackedScene).instantiate(), tree)
	var in_file := _Body.new(_read_file(path), tree)
	var info := ClipLibrary.read_json(path.get_basename() + ".clips.json")
	for clip in in_file.player.get_animation_list():
		if not imported.player.has_animation(clip):
			assert_true(false, "%s: %s was not imported" % [path.get_file(), clip])
			continue
		var fps := float(info[clip]["fps"])
		var worst := 0.0
		var worst_at := ""
		for frame in floori(in_file.player.get_animation(clip).length * fps + 0.01) + 1:
			imported.pose(clip, frame / fps)
			in_file.pose(clip, frame / fps)
			for bone in in_file.skeleton.get_bone_count():
				var off := imported.joint(bone).distance_to(in_file.joint(bone))
				if off > worst:
					worst = off
					worst_at = "%s, frame %d" % [in_file.skeleton.get_bone_name(bone), frame]
		assert_true(
			worst <= MOST_OFF,
			"%s %s: %.1f mm off, %s" % [path.get_file(), clip, worst * 1000.0, worst_at]
		)
	imported.scene.free()
	in_file.scene.free()


## The .glb read past the importer and its settings.
func _read_file(path: String) -> Node:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	assert_eq(document.append_from_file(path, state), OK, path)
	return document.generate_scene(state, FILE_FPS)


## One copy of a library's skeleton, posed by hand.
class _Body:
	var scene: Node
	var player: AnimationPlayer
	var skeleton: Skeleton3D

	func _init(root: Node, tree: SceneTree) -> void:
		scene = root
		tree.root.add_child(scene)
		player = scene.find_children("*", "AnimationPlayer", true, false)[0]
		skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

	func pose(clip: String, time: float) -> void:
		if player.current_animation != clip:
			skeleton.reset_bone_poses()  # a joint a clip leaves alone stands as at rest
			player.play(clip)
		player.seek(time, true)

	func joint(bone: int) -> Vector3:
		return skeleton.get_bone_global_pose(bone).origin
