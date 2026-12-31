extends RefCounted
## Lets a sheet of cloth fall and keeps where it comes to rest (World & Levels tool, not
## shipped; the result is baked into the zone's mesh, nothing is simulated in play).
## Sails, blankets and tilts get the folds real cloth takes: hung from what holds it,
## propped by what is under it, crumpled where there is more cloth than room. Original work.

## How hard the ground and the timbers grip wet wool (0 slides, 1 sticks).
const GRIP := 0.8
const FALL := 9.8 / 3600.0

var pos: PackedVector3Array
## Points that are tied down: index -> true.
var pinned := {}
## [from, to, radius] of each round timber or cask under the cloth. Only the points of the
## sheet meet them, so one thinner than a square of it slips through: use the size of a square.
var bars: Array = []
## Height of the ground at (x, z).
var ground: Callable
## How thick it lies, away from its edges. The soft shade under props is drawn up to
## 0.12 m over the ground (contact_shade.gdshader), so flat cloth must lie above that.
var lift := 0.13
## How far apart layers of it lie; on thin cloth a large one shows as ribs.
var ply := 0.012
## Says of a square, by its middle (u, v), whether it is torn away. Not set: the sheet is whole.
var torn: Callable

var _nu: int
var _nv: int
var _rest_u: float
var _rest_v: float


## A sheet of `size` metres cut into nu x nv squares. `place` gives where the point at
## (u, v), both 0 to 1, starts from.
func _init(nu: int, nv: int, size: Vector2, place: Callable) -> void:
	_nu = nu
	_nv = nv
	_rest_u = size.x / nu
	_rest_v = size.y / nv
	for i in range(nu + 1):
		for j in range(nv + 1):
			pos.append(place.call(float(i) / nu, float(j) / nv))


func at(i: int, j: int) -> Vector3:
	return pos[i * (_nv + 1) + j]


func pin(i: int, j: int) -> void:
	pinned[i * (_nv + 1) + j] = true


## Let it fall for `steps` sixtieths of a second.
func settle(steps: int, passes := 4) -> void:
	var links := _links()
	var last := pos.duplicate()
	for step in range(steps):
		for k in range(pos.size()):
			if pinned.has(k):
				continue
			var p := pos[k]
			pos[k] = p + (p - last[k]) * 0.97 - Vector3(0, FALL, 0)
			last[k] = p
		for q in range(passes):
			for link: Array in links:
				var a: int = link[0]
				var c: int = link[1]
				var gap := pos[c] - pos[a]
				var long := gap.length()
				# Wool does not stretch, and barely resists being folded up.
				var pull: float = link[3] if long > link[2] else link[4]
				if pull == 0.0 or long < 0.0001:
					continue
				var move := gap * ((long - float(link[2])) / long * 0.5 * pull)
				if not pinned.has(a):
					pos[a] += move
				if not pinned.has(c):
					pos[c] -= move
		_keep_out(last)


## [a, c, length, pull when stretched, push when squeezed]
func _links() -> Array:
	var out := []
	var w := _nv + 1
	for i in range(_nu + 1):
		for j in range(w):
			var k := i * w + j
			if i < _nu:
				out.append([k, k + w, _rest_u, 1.0, 0.7])
			if j < _nv:
				out.append([k, k + 1, _rest_v, 1.0, 0.7])
			if i < _nu and j < _nv:
				var slant := Vector2(_rest_u, _rest_v).length()
				out.append([k, k + w + 1, slant, 0.25, 0.1])
				out.append([k + 1, k + w, slant, 0.25, 0.1])
			# Stiffness across two squares keeps a fold as wide as a hand.
			if i < _nu - 1:
				out.append([k, k + w * 2, _rest_u * 2.0, 0.0, 0.16])
			if j < _nv - 1:
				out.append([k, k + 2, _rest_v * 2.0, 0.0, 0.16])
	return out


func _keep_out(last: PackedVector3Array) -> void:
	for k in range(pos.size()):
		if pinned.has(k):
			continue
		var p := pos[k]
		var held := false
		for bar: Array in bars:
			var near := Geometry3D.get_closest_point_to_segment(p, bar[0], bar[1])
			var off := p - near
			var r: float = bar[2]
			if off.length_squared() < r * r:
				p = near + (off.normalized() if off.length_squared() > 1e-6 else Vector3.UP) * r
				held = true
		# Layers lie a finger apart, so two of them never share one surface.
		var i := k / (_nv + 1)
		var j := k % (_nv + 1)
		var hem := minf(minf(i, _nu - i), minf(j, _nv - j)) / 2.0
		var up := 0.02 + lift * minf(hem, 1.0) + ply * float(j % 4)
		var floor_y: float = ground.call(p.x, p.z) + up
		if p.y < floor_y:
			p.y = floor_y
			held = true
		pos[k] = p
		if held:
			last[k] = last[k].lerp(p, GRIP)


func normal(i: int, j: int) -> Vector3:
	var du := at(mini(i + 1, _nu), j) - at(maxi(i - 1, 0), j)
	var dv := at(i, mini(j + 1, _nv)) - at(i, maxi(j - 1, 0))
	return dv.cross(du).normalized()


## How deep in a fold a point lies: below 0 in a hollow, above 0 on a crest.
func crest(i: int, j: int) -> float:
	var round_it := Vector3.ZERO
	for q: Vector2i in [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2)]:
		round_it += at(clampi(i + q.x, 0, _nu), clampi(j + q.y, 0, _nv))
	return at(i, j).y - round_it.y * 0.25


## Draw it: both sides, or for a sheet lying on the ground just the one that faces up.
## `dye` gives the colour at (u, v, point, crest).
func draw(st: SurfaceTool, dye: Callable, both := true) -> void:
	var skin := []
	var facing := 0.0
	for i in range(_nu + 1):
		var row := []
		for j in range(_nv + 1):
			var p := at(i, j)
			var tone: Color = dye.call(float(i) / _nu, float(j) / _nv, p, crest(i, j))
			tone.a = 0.0
			row.append([p, normal(i, j), tone])
			facing += normal(i, j).y
		skin.append(row)
	var sides: Array = [1.0, -1.0] if both else [signf(facing)]
	for i in range(_nu):
		for j in range(_nv):
			if torn.is_valid() and torn.call((i + 0.5) / _nu, (j + 0.5) / _nv):
				continue
			var q := [skin[i][j], skin[i + 1][j], skin[i + 1][j + 1], skin[i][j + 1]]
			for turn: float in sides:
				var side := q.map(
					func(c: Array) -> Array:
						return [c[0], c[1] * turn, c[2] if turn > 0.0 else c[2] * 0.72]
				)
				preload("res://tools/world/levels/shore_kit.gd").face(st, side)
