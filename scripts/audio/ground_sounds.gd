class_name GroundSounds
extends RefCounted
## What the ground of a zone sounds like, metre by metre.
##
## A zone's ground is one body, so it can carry only one tag. But its mesh carries, for
## every metre, what the ground shader paints there: its colour, how wet it is (alpha) and
## how paved, trodden or snowy it is (UV2). This reads the same numbers by the same rules,
## so a step sounds like the ground the player sees, also after a zone is rebuilt.
##
## Water is a mesh of its own, so the zone's drawn water is read too: its height over every
## metre, held against the foot, tells where he wades. The skin of water on a beach (the
## "film" of sea_water.gdshader) tells how far up the sand the swash keeps it wet.
##
## The zone carries it, so it is read once, in 20 to 300 ms, and goes when the zone goes.
## A ground shader that is not listed here sounds like stone; a new one needs its rules in
## [method surface] (tests/unit/test_ground_sounds.gd fails until it has them).

const META := &"ground_sounds"
## Where a worn way in the towns begins to show through the grass and leaves beside it, as
## way_worn() in town_rain.gdshaderinc draws it from 0.3. A road laid at 0.3 is baked a hair
## to either side of that, so this sits just under it.
const WORN_THIN := -0.28
## Water shaders (assets/shaders/world/) are named like this. The river in Dunkeel's gorge
## is not: nobody comes near it.
const WATER := "_water"
## Metres of water over the ground from which a foot splashes. Less is a wet floor.
const WADE := 0.03
## Metres from the water's edge that a film keeps sand wet: as far as the swash of the sea
## runs (swash_reach() in coast_common.gdshaderinc), and the damp rim of a channel.
const SWASH := 4.0
const DAMP_RIM := 1.0
## How near the middle of a metre a corner of the water must lie to speak for it.
const NEAR := 0.26
## Ground shaders that bake nothing but a colour: the surface of the nearest of these
## colours counts. They are the tones of the level dressers (tools/world/levels/dress_*.gd).
const SAND_TONES := {
	Color(0.47, 0.41, 0.31): &"sand",
	Color(0.41, 0.36, 0.265): &"sand",
	Color(0.56, 0.53, 0.44): &"sand",  # blown shell
	Color(0.24, 0.21, 0.17): &"wet_sand",
	Color(0.235, 0.225, 0.12): &"brush",  # marram
	Color(0.17, 0.14, 0.07): &"brush",  # wrack
	Color(0.105, 0.13, 0.055): &"grass",
	Color(0.2, 0.2, 0.095): &"grass",
	Color(0.3, 0.255, 0.185): &"earth",  # the track
	Color(0.15, 0.15, 0.16): &"stone",  # basalt
}
const MOOR_TONES := {
	Color(0.47, 0.38, 0.21): &"grass",
	Color(0.37, 0.28, 0.14): &"brush",
	Color(0.19, 0.13, 0.12): &"brush",  # heather
	Color(0.4, 0.2, 0.09): &"brush",  # bracken
	Color(0.08, 0.065, 0.055): &"mud",  # peat
	Color(0.15, 0.115, 0.085): &"mud",
	Color(0.4, 0.335, 0.24): &"shingle",
	Color(0.63, 0.6, 0.56): &"shingle",  # rime on the trodden line
}
const HILL_TONES := {
	Color(0.185, 0.145, 0.07): &"grass",
	Color(0.08, 0.065, 0.055): &"mud",
	Color(0.43, 0.385, 0.3): &"shingle",
	Color(0.13, 0.13, 0.13): &"stone",
	Color(0.6, 0.62, 0.65): &"snow",  # under the hole in the roof
}
const CITY_TONES := {
	Color(0.4, 0.35, 0.2): &"grass",
	Color(0.27, 0.28, 0.15): &"grass",
	Color(0.19, 0.19, 0.11): &"grass",
	Color(0.36, 0.19, 0.09): &"brush",
	Color(0.3, 0.22, 0.14): &"earth",  # the road outside the walls
	Color(0.22, 0.165, 0.11): &"earth",
	Color(0.1, 0.085, 0.07): &"mud",
	Color(0.29, 0.26, 0.23): &"shingle",  # rubble, ash and grit
	Color(0.2, 0.185, 0.17): &"shingle",
	Color(0.085, 0.08, 0.075): &"shingle",
	Color(0.44, 0.39, 0.33): &"shingle",
}

var _from := Vector2i.ZERO
var _size := Vector2i.ZERO
## Index into _names for each metre, row by row.
var _cells := PackedByteArray()
var _names: Array[StringName] = [SurfaceProbe.DEFAULT]
## Height of the drawn water for each metre, far below everything where there is none.
var _water := PackedFloat32Array()


func _init(terrain: Node) -> void:
	var box := AABB()
	for chunk: MeshInstance3D in terrain.get_children():
		box = chunk.get_aabb() if not box.has_volume() else box.merge(chunk.get_aabb())
	_from = Vector2i(roundi(box.position.x), roundi(box.position.z))
	_size = Vector2i(roundi(box.size.x), roundi(box.size.z)) + Vector2i.ONE
	_cells.resize(_size.x * _size.y)
	for chunk: MeshInstance3D in terrain.get_children():
		_read(chunk.mesh)
	_water.resize(_cells.size())
	_water.fill(-INF)
	for drawn: MeshInstance3D in terrain.get_parent().find_children("*", "MeshInstance3D"):
		if is_water(drawn.mesh):
			_read_water(drawn.mesh)


## The ground of the zone that holds node, or null outside the zones.
static func around(node: Node) -> GroundSounds:
	var zone := node
	while zone != null and not zone.has_meta(&"zone_id"):
		zone = zone.get_parent()
	if zone == null or not zone.has_node(^"Terrain"):
		return null
	if not zone.has_meta(META):
		zone.set_meta(META, GroundSounds.new(zone.get_node(^"Terrain")))
	return zone.get_meta(META)


## Whether a mesh is drawn as water.
static func is_water(mesh: Mesh) -> bool:
	if mesh == null or mesh.get_surface_count() == 0:
		return false
	var material := mesh.surface_get_material(0) as ShaderMaterial
	if material == null or material.shader == null:
		return false
	return material.shader.resource_path.get_file().get_basename().ends_with(WATER)


## The contract surface at a place on the ground of the zone: water if it stands over the
## foot there, or else what covers most of the nine metres round the foot, so that a tuft
## in a road does not change the sound of a single step. The middle one decides a tie.
func surface_at(at: Vector3) -> StringName:
	var middle := Vector2i(roundi(at.x), roundi(at.z)) - _from
	var area := Rect2i(Vector2i.ZERO, _size)
	if not area.has_point(middle):
		return SurfaceProbe.DEFAULT
	if _water[middle.y * _size.x + middle.x] - at.y > WADE:
		return &"shallow_water"
	var found := _cells[middle.y * _size.x + middle.x]
	var near: Dictionary[int, int] = {}
	for y in range(middle.y - 1, middle.y + 2):
		for x in range(middle.x - 1, middle.x + 2):
			if area.has_point(Vector2i(x, y)):
				var id := _cells[y * _size.x + x]
				near[id] = near.get(id, 0) + 1
	for id: int in near:
		if near[id] > near[found]:
			found = id
	return _names[found]


func _read(mesh: Mesh) -> void:
	var material := mesh.surface_get_material(0) as ShaderMaterial
	if material == null:
		return
	var shader := StringName(material.shader.resource_path.get_file().get_basename())
	if surface(shader, Color.BLACK, Vector2.ZERO) == &"":
		return
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var uv2s: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	for i in points.size():
		var x := roundi(points[i].x) - _from.x
		var id := _id(surface(shader, colors[i], uv2s[i]))
		_cells[(roundi(points[i].z) - _from.y) * _size.x + x] = id


## Water is drawn on a grid of whole metres or of half a metre and finer, so wherever it
## covers the middle of a metre it has a corner near that middle. Corners further out are
## left: with them the narrow pans in Barrowdeep would splash on their dry lips too.
func _read_water(mesh: Mesh) -> void:
	var material: ShaderMaterial = mesh.surface_get_material(0)
	var channel: bool = material.get_shader_parameter(&"channel") == true
	var film: bool = material.get_shader_parameter(&"film") == true
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors := PackedColorArray()
	var shore := PackedVector2Array()
	if film or channel:
		colors = arrays[Mesh.ARRAY_COLOR]
	if film:
		shore = arrays[Mesh.ARRAY_TEX_UV]
	var reach := DAMP_RIM if channel else SWASH
	var dry: Array[int] = [_id(&"sand"), _id(&"earth")]  # half wet sand has the track's tone
	var wet := _id(&"wet_sand")
	for i in points.size():
		var x := roundi(points[i].x) - _from.x
		var y := roundi(points[i].z) - _from.y
		if x < 0 or y < 0 or x >= _size.x or y >= _size.y:
			continue
		if absf(points[i].x - x - _from.x) > NEAR or absf(points[i].z - y - _from.y) > NEAR:
			continue
		var at := y * _size.x + x
		if film:
			# UV.x is how far off the water's edge lies, COLOR.b how well water climbs here.
			if shore[i].x < reach * colors[i].b and _cells[at] in dry:
				_cells[at] = wet
		# A channel's red is how much of it shows: none in a dry hollow behind its bank.
		elif points[i].y > _water[at] and (not channel or colors[i].r > 0.5):
			_water[at] = points[i].y


func _id(found: StringName) -> int:
	var id := _names.find(found)
	if id < 0:
		id = _names.size()
		_names.append(found)
	return id


## What a ground shader (assets/shaders/world/) paints for a vertex. The limits are the
## middle of the edges the shaders draw; their headers say what the numbers mean. Empty
## for a shader without rules.
static func surface(shader: StringName, c: Color, uv2: Vector2) -> StringName:
	var found := &""
	match shader:
		&"coast_ground":  # UV2.x: the gritty path up the cliff
			found = &"shingle" if uv2.x > 0.5 else _nearest(SAND_TONES, c)
			if found == &"sand" or found == &"wet_sand":  # thin turf on dry sand is as dark
				found = &"wet_sand" if c.a > 0.6 else &"sand"
		&"clachan_ground":  # UV2: trodden (over 1 a puddle), set cobbles
			found = &"stone" if uv2.y > 0.48 else &"shingle"
			if uv2.x < 0.46:
				found = &"grass"
			elif uv2.x > 1.3:
				found = &"mud"
		&"basalt_shelf":  # UV2: bare rock (below it shingle and shell), turf
			found = _stone(c.a, 0.6) if uv2.x > 0.41 else &"shingle"
			if uv2.y > 0.5:
				found = &"grass"
		&"moor_ground":  # UV2: snow, trodden road
			found = _nearest(MOOR_TONES, c)
			if uv2.x > 0.5:
				found = &"snow"
			elif uv2.y > 0.5:
				found = &"mud" if c.a > 0.5 else &"shingle"
		&"hold_ground":  # r snow, g slush, b ore dust; UV2: flags, way of spar
			found = _stone(c.a, 0.6)
			if uv2.x < 0.5 and (c.b > 0.5 or uv2.y > 0.48):
				found = &"shingle"
			if c.r > 0.51 or c.g > 0.5:
				found = &"snow"
		&"barrow_terrain":  # UV2.x: under the roof, clay and flags over limestone
			found = _stone(c.a, 0.5) if uv2.x > 0.5 else _nearest(HILL_TONES, c)
		&"mine_ground":  # UV2: trodden spar, the ash in the mountain's heart
			found = &"shingle" if uv2.x > 0.5 else _stone(c.a, 0.5)
			if uv2.y > 0.5:
				found = &"sand"
			elif c.b > 0.56 and c.b > c.r * 0.97:  # bright spar is warmer
				found = &"snow"
		&"wood_floor":  # r litter, g moss, b clay; UV2: bog, open floor worn to clay
			found = &"grass" if c.g > c.r and c.g > c.b else &"brush"
			if uv2.x > 0.35:
				found = &"mud"
			elif c.b > 0.5 or uv2.y > 1.7:
				found = &"mud" if c.a > 0.5 else &"earth"
		&"town_ground", &"town_street":  # r grass, g mud, b litter; UV2: paving, below 0 chips
			found = &"mud" if c.a > 0.6 else &"earth"
			if uv2.x > 0.48:
				found = _stone(c.a, 0.6)
			elif uv2.y < -0.45:
				found = &"shingle"
			elif uv2.y < WORN_THIN:
				found = &"mud" if c.a > 0.6 else &"earth"
			elif c.b > c.r and c.b > c.g:
				found = &"brush"
			elif c.r > c.g:
				found = &"grass"
		&"city_ground":  # UV2.x: paving
			found = _stone(c.a, 0.4) if uv2.x > 0.5 else _nearest(CITY_TONES, c)
	return found


static func _stone(wet: float, limit: float) -> StringName:
	return &"wet_stone" if wet > limit else &"stone"


static func _nearest(tones: Dictionary, c: Color) -> StringName:
	var best := INF
	var found := SurfaceProbe.DEFAULT
	for tone: Color in tones:
		var off := Vector3(tone.r - c.r, tone.g - c.g, tone.b - c.b).length_squared()
		if off < best:
			best = off
			found = tones[tone]
	return found
