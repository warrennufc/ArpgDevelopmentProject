extends "res://tests/test_case.gd"
## The class kits are kept for their approved holds, the showcase and the tests
## (#450). A picture beside them that no kit uses is left over from an older
## export: it is imported and shipped, and nobody ever sees it.

const KIT_DIR := "res://assets/characters/"


func test_every_picture_belongs_to_a_kit() -> void:
	var used := {}
	var pictures: Array[String] = []
	for file in DirAccess.get_files_at(KIT_DIR):
		if file.ends_with(".glb"):
			for needed in ResourceLoader.get_dependencies(KIT_DIR + file):
				used[needed.get_slice("::", needed.get_slice_count("::") - 1)] = true
		elif file.get_extension() in ["jpg", "png"]:
			pictures.append(KIT_DIR + file)
	assert_true(pictures.size() > 0, "the kits have pictures (probe sanity)")
	for picture in pictures:
		assert_true(used.has(picture), picture + " is used by no kit")
