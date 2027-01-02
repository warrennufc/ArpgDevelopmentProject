class_name GroundDrop
extends Node3D
## One item, or a handful of gold, from the moment it leaves a body until it is taken:
## flies in an arc, lies there, hops when the bag is full, and glides to the hero.
## Who may take it, and when, is [GroundLoot]'s affair.
##
## PLACEHOLDER (#477): an item lies as its own bag picture, a flat card on the ground, until
## Art has a model of each kind for the floor. The coins are plain discs.

## It touches the ground. Audio hangs the sounds of spec 0010 here.
signal landed

## FALLEN: it left the body, and the place it goes to is still being looked for.
enum State { FALLEN, FLYING, LYING, TAKEN }

const BEAM_SHADER := preload("res://assets/shaders/loot_beam.gdshader")
const COIN := Color("d8ab45")
## Width and height of a card on the ground in metres, for a big and for a small thing.
const BIG := Vector2(0.62, 0.93)
const SMALL := Vector2(0.4, 0.6)
const SMALL_KINDS: Array[String] = ["ring", "amulet", "belt", "gloves"]
## The camera looks from this side, so cards lie with their foot toward it.
const TOWARD_CAMERA := PI / 4.0
## A card leans up this far from the ground, or its picture is pressed flat.
const LEAN := 0.3
const TURN := 0.55
const LIFT := 0.05
## Height of the body it leaves, and how high the arc goes above that.
const FROM := 0.9
const ARC := 0.75
const HOP_SECONDS := 0.28
const HOP := 0.4
const TAKEN_SECONDS := 0.12
const BEAM_WIDE := 0.34
const BEAM_SECONDS := 0.25

static var _paints := {}
static var _coins: ArrayMesh
static var _cards := {}

## What it is: an item, or nothing but [member gold].
var item: GearItem
var gold := 0
## Where it lands.
var spot := Vector3.ZERO
var state := State.FALLEN
## Falls from the hero's own bag, so F leaves it alone until he has gone away from it.
var put_down := false
## Too poor for him to see, unless he asks (rule 7).
var poor := false

var _age := 0.0
var _left_at := 0.0
var _flight := 0.35
var _born := Engine.get_physics_frames()
var _from := Vector3.ZERO
var _look := MeshInstance3D.new()
var _beam: MeshInstance3D
var _hop_left := 0.0
var _spin := 0.0
var _lies := Basis.IDENTITY
## Where its middle rests over the ground.
var _rests := LIFT


func _init() -> void:
	_look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_look)


static func of_item(what: GearItem) -> GroundDrop:
	var drop := GroundDrop.new()
	drop.item = what
	return drop


static func of_gold(amount: int) -> GroundDrop:
	var drop := GroundDrop.new()
	drop.gold = amount
	return drop


## Sends it on its way from a body at [param from], to land [param seconds] after it fell.
func throw(from: Vector3, to: Vector3, seconds: float, turn: float) -> void:
	state = State.FLYING
	_from = from + Vector3.UP * FROM
	spot = to
	_left_at = _age
	_flight = maxf(seconds - _age, 0.001)
	show()
	_spin = turn
	if item != null:
		var small := item.slot() in SMALL_KINDS
		var size := SMALL if small else BIG
		_look.mesh = _card(size)
		_rests = LIFT + size.y / 2.0 * sin(LEAN)
		_look.material_override = _paint(ItemCell.picture_of(item))
		_lies = Basis(Vector3.UP, TOWARD_CAMERA + turn * TURN) * Basis(Vector3.RIGHT, LEAN)
	else:
		_look.mesh = coins()
		_lies = Basis(Vector3.UP, turn * PI)
	_pose()
	reset_physics_interpolation()


## One tick.
func step(delta: float, hero: Vector3) -> void:
	if Engine.get_physics_frames() == _born:
		return
	_age += delta
	match state:
		State.FLYING:
			if _age >= _left_at + _flight - 0.0001:
				state = State.LYING
				landed.emit()
		State.LYING:
			_hop_left = maxf(_hop_left - delta, 0.0)
		State.TAKEN:
			_from = hero + Vector3.UP
			if _age >= TAKEN_SECONDS:
				queue_free()
	_pose()


func hop() -> void:
	_hop_left = HOP_SECONDS


## It is his now. What is left is only the look of it coming to him.
func take() -> void:
	state = State.TAKEN
	_age = 0.0
	if _beam:
		_beam.hide()


## A pillar of light this high, in its rarity's colour.
func raise_beam(height: float, color: Color) -> void:
	_beam = MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = Vector2(BEAM_WIDE, height)
	sheet.center_offset = Vector3(0, height / 2.0, 0)
	_beam.mesh = sheet
	var paint := ShaderMaterial.new()
	paint.shader = BEAM_SHADER
	paint.render_priority = -1  # red rings are painted over it
	paint.set_shader_parameter(&"colour", color)
	_beam.material_override = paint
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_beam)
	_beam.scale = Vector3(1, 0.01, 1)
	create_tween().tween_property(_beam, ^"scale:y", 1.0, BEAM_SECONDS)


func _pose() -> void:
	match state:
		State.FLYING:
			var share := clampf((_age - _left_at) / _flight, 0.0, 1.0)
			var at := _from.lerp(spot + Vector3.UP * _rests, share)
			at.y += ARC * 4.0 * share * (1.0 - share)
			position = at
			var tumble := Basis(Vector3.RIGHT, (1.0 - share) * TAU)
			_look.basis = _lies * tumble
			_look.scale = Vector3.ONE * lerpf(0.5, 1.0, minf(share * 2.0, 1.0))
		State.LYING:
			var share := _hop_left / HOP_SECONDS
			position = spot + Vector3.UP * (_rests + HOP * 4.0 * share * (1.0 - share))
			_look.basis = _lies
		State.TAKEN:
			var share := clampf(_age / TAKEN_SECONDS, 0.0, 1.0)
			position = spot.lerp(_from, share * share)
			_look.scale = Vector3.ONE * lerpf(1.0, 0.3, share)


static func _card(size: Vector2) -> Mesh:
	if not _cards.has(size):
		var card := PlaneMesh.new()
		card.size = size
		_cards[size] = card
	return _cards[size]


static func _paint(picture: Texture2D) -> StandardMaterial3D:
	if not _paints.has(picture):
		var paint := StandardMaterial3D.new()
		paint.albedo_texture = picture
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		paint.alpha_scissor_threshold = 0.4
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		paint.roughness = 0.9
		_paints[picture] = paint
	return _paints[picture]


## A small heap of coins, one mesh for every pile.
static func coins() -> ArrayMesh:
	if _coins == null:
		var disc := CylinderMesh.new()
		disc.top_radius = 0.085
		disc.bottom_radius = 0.085
		disc.height = 0.025
		disc.radial_segments = 12
		disc.rings = 1
		var heap := SurfaceTool.new()
		var places: Array[Vector3] = [
			Vector3(0, 0, 0),
			Vector3(0.13, 0, 0.05),
			Vector3(-0.1, 0, 0.1),
			Vector3(0.02, 0, -0.14),
			Vector3(0.04, 0.03, 0.03),
			Vector3(-0.15, 0, -0.05),
		]
		for i in places.size():
			var lies := Basis(Vector3(sin(i * 2.4), 0, cos(i * 2.4)), 0.22 if i % 2 else 0.05)
			heap.append_from(disc, 0, Transform3D(lies, places[i]))
		_coins = heap.commit()
		var paint := StandardMaterial3D.new()
		paint.albedo_color = COIN
		paint.metallic = 0.35
		paint.roughness = 0.4
		_coins.surface_set_material(0, paint)
	return _coins
