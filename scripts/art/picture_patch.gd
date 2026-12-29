class_name PicturePatch
extends RefCounted
## Reads the lightness of a few points of the last drawn frame without making the
## game wait for the graphics card.
##
## Only a small square round the points is copied, and the card hands it over a
## frame or two later. Where there is no such card interface (headless, the
## Compatibility renderer) nothing is ever answered.

const BYTES := 4

var _copy := RID()
var _side := 0
var _waiting := false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _copy.is_valid():
		RenderingServer.call_on_render_thread(
			RenderingServer.get_rendering_device().free_rid.bind(_copy)
		)


static func can_read() -> bool:
	return RenderingServer.get_rendering_device() != null


## Calls [param answer] with the CIE L* at each of [param points] (viewport pixels),
## or with nothing in the list when this kind of picture cannot be read.
func read(viewport: Viewport, points: PackedVector2Array, answer: Callable) -> void:
	if _waiting or points.is_empty() or not can_read():
		return
	var picture := viewport.get_texture()
	var size := Vector2i(picture.get_size())
	var to_pixels := Vector2(size) / viewport.get_visible_rect().size
	var box := Rect2(points[0] * to_pixels, Vector2.ZERO)
	for point in points:
		box = box.expand(point * to_pixels)
	var side := ceili(maxf(box.size.x, box.size.y)) + 2
	var corner := Vector2i(box.position)
	if (
		side > mini(size.x, size.y)
		or not Rect2i(Vector2i.ZERO, size).encloses(Rect2i(corner, Vector2i(side, side)))
	):
		return  # partly off the screen
	var places := PackedInt32Array()
	for point in points:
		var at := Vector2i(point * to_pixels) - corner
		places.append((at.y * side + at.x) * BYTES)
	_waiting = true
	RenderingServer.call_on_render_thread(
		_fetch.bind(picture.get_rid(), corner, side, places, answer)
	)


func _fetch(
	picture: RID, corner: Vector2i, side: int, places: PackedInt32Array, answer: Callable
) -> void:
	var device := RenderingServer.get_rendering_device()
	var source := RenderingServer.texture_get_rd_texture(picture)
	_waiting = false
	if not source.is_valid():
		return
	var format := device.texture_get_format(source)
	if format.format != RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM:
		answer.call_deferred(PackedFloat32Array())  # an HDR picture needs another reading
		return
	if side != _side:
		if _copy.is_valid():
			device.free_rid(_copy)
		var wanted := RDTextureFormat.new()
		wanted.format = format.format
		wanted.width = side
		wanted.height = side
		wanted.usage_bits = (
			RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
			| RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
		)
		_copy = device.texture_create(wanted, RDTextureView.new())
		_side = side
	var from := Vector3(corner.x, corner.y, 0)
	device.texture_copy(source, _copy, from, Vector3.ZERO, Vector3(side, side, 1), 0, 0, 0, 0)
	_waiting = (
		device.texture_get_data_async(_copy, 0, _seen.bind(weakref(self), places, answer)) == OK
	)


static func _seen(
	bytes: PackedByteArray, patch: WeakRef, places: PackedInt32Array, answer: Callable
) -> void:
	var owner := patch.get_ref() as PicturePatch
	if owner == null:
		return
	owner._waiting = false
	if answer.is_valid():
		answer.call_deferred(lightness_at(bytes, places))


## CIE L* of the RGBA8 pixels that start at [param places].
static func lightness_at(bytes: PackedByteArray, places: PackedInt32Array) -> PackedFloat32Array:
	var all := PackedFloat32Array()
	for i in places:
		all.append(lightness(Color8(bytes[i], bytes[i + 1], bytes[i + 2])))
	return all


## CIE L* of an sRGB colour: 0 black, 100 white, even steps for the eye.
static func lightness(colour: Color) -> float:
	return lightness_of(colour.srgb_to_linear().get_luminance())


## CIE L* of a linear luminance from 0 to 1.
static func lightness_of(y: float) -> float:
	return 116.0 * pow(y, 1.0 / 3.0) - 16.0 if y > 0.008856 else 903.3 * y


## The linear luminance of a CIE L*: what averages and adds up the way light does.
static func luminance(l: float) -> float:
	return pow((l + 16.0) / 116.0, 3.0) if l > 8.0 else l / 903.3
