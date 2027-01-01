extends RefCounted
## The random numbers the stone and ground shaders read (World & Levels tool, not
## shipped): 256 x 256, r and g, where g is r shifted by the shaders' GRAIN_STEP
## (37, 17), so that one read gives two layers of a noise, and b and a on their own.

const SIZE := 256
## One file for all zones: a copy a zone put the same 260 kB in the repository each time.
## Delete it and build any zone to make it again.
const SHARED := "res://assets/textures/world/grain_table.res"


static func texture(_b: Object = null) -> Texture2D:
	if not ResourceLoader.exists(SHARED):
		DirAccess.make_dir_recursive_absolute(SHARED.get_base_dir())
		var made := ImageTexture.create_from_image(numbers())
		ResourceSaver.save(made, SHARED, ResourceSaver.FLAG_COMPRESS)
	return load(SHARED) as Texture2D


static func numbers() -> Image:
	var r := RandomNumberGenerator.new()
	r.seed = 256037017
	var raw := PackedByteArray()
	raw.resize(SIZE * SIZE * 4)
	for i in range(SIZE * SIZE):
		for channel in [0, 2, 3]:
			raw[i * 4 + channel] = r.randi() & 255
	for y in range(SIZE):
		for x in range(SIZE):
			var from := ((y + 17) % SIZE) * SIZE + (x + 37) % SIZE
			raw[(y * SIZE + x) * 4 + 1] = raw[from * 4]
	return Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, raw)
