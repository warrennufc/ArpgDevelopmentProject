extends RefCounted
## The random numbers the stone and ground shaders read (World & Levels tool, not
## shipped): 256 x 256, r and g, where g is r shifted by the shaders' GRAIN_STEP
## (37, 17), so that one read gives two layers of a noise, and b and a on their own.

const SIZE := 256


static func texture(b: Object) -> Texture2D:
	## Made once per zone and saved beside its pieces.
	if b.mats.has("moor_grain"):
		return b.mats["moor_grain"]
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
	var image := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, raw)
	b.mats["moor_grain"] = b.call("save_res", ImageTexture.create_from_image(image), "moor_grain")
	return b.mats["moor_grain"]
