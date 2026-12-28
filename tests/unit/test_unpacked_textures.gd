extends "res://tests/test_case.gd"
## Some models have their pictures unpacked into files beside the .glb, and the game draws those
## files, not the ones inside the model. Godot never overwrites a file that is already there, so a
## rebuilt model can land with the old pictures on its new layout: a scrambled hero, with every
## other test green. Fix a failure with docs/art/blender/unpack_textures.py.

const ROOT := "res://assets"
const UNPACKED := "gltf/embedded_image_handling"
const HERO := "res://assets/models/soldier/soldier.glb"
const JSON_START := 20


func _models(folder: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for name in DirAccess.get_files_at(folder):
		var path := folder.path_join(name)
		var settings := ConfigFile.new()
		if name.ends_with(".glb") and settings.load(path + ".import") == OK:
			if settings.get_value("params", UNPACKED, 0) == 1:
				found.append(path)
	for name in DirAccess.get_directories_at(folder):
		found.append_array(_models(folder.path_join(name)))
	return found


## The pictures inside a .glb, as {path Godot unpacks it to: its bytes}.
func _pictures(model: String) -> Dictionary:
	var found := {}
	var bytes := FileAccess.get_file_as_bytes(model)
	if bytes.slice(0, 4).get_string_from_ascii() != "glTF":
		fail("%s is not a model: run git lfs pull" % model)
		return found
	var json_end := JSON_START + bytes.decode_u32(12)
	var gltf: Dictionary = JSON.parse_string(
		bytes.slice(JSON_START, json_end).get_string_from_utf8()
	)
	for image: Dictionary in gltf.get("images", []):
		if not image.has("bufferView"):
			continue
		var view: Dictionary = gltf["bufferViews"][int(image["bufferView"])]
		var from := json_end + 8 + int(view.get("byteOffset", 0))
		var kind := "png" if image["mimeType"] == "image/png" else "jpg"
		var path := "%s_%s.%s" % [model.get_basename(), image["name"], kind]
		found[path] = bytes.slice(from, from + int(view["byteLength"]))
	return found


func test_every_unpacked_picture_is_the_one_inside_its_model() -> void:
	var models := _models(ROOT)
	assert_true(HERO in models, "the hero's pictures are unpacked, so he must be checked")
	for model in models:
		var pictures := _pictures(model)
		for path: String in pictures:
			var same: bool = FileAccess.get_file_as_bytes(path) == pictures[path]
			assert_true(same, "%s is missing or older than %s" % [path, model.get_file()])


func test_the_hero_has_pictures_to_check() -> void:
	assert_true(_pictures(HERO).size() >= 8, "skin, clothes, eyes and hair")
