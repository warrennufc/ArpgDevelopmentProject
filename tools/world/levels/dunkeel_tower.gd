extends "res://tools/world/levels/dunkeel_buildings.gd"
## Dunkeel's constable's tower house (World & Levels tool, not shipped).
## References: docs/art/inspiration/2026-12-26-act2-dunkeel and
## docs/art/inspiration/reference/act2-slieve-morne.md. Original work.


func tower_house(holder: Node, id: String, pos: Array) -> void:
	## A gallowglass constable's tower house, backed against the cliff: battered
	## foot, few and narrow loops, a box over the door to drop stones from,
	## stepped battlements. Turned a little, so its corner leads.
	var a := 4.3
	var c := 4.2
	var top := 13.2
	begin(pos, _swing(pos, 17.0))
	var levels := [[-1.2, 0.85], [2.6, 0.22], [7.6, 0.08], [top, 0.0]]
	for k in range(levels.size() - 1):
		var l0: Array = levels[k]
		var l1: Array = levels[k + 1]
		for f in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var out := Vector3(f[0], 0, f[1])
			var side := Vector3(-f[1], 0, f[0])
			var ext: float = a if f[0] != 0 else c
			var wide: float = c if f[0] != 0 else a
			var p := func(s: float, l: Array) -> Vector3:
				return out * (ext + l[1]) + side * s * (wide + l[1]) + Vector3(0, l[0], 0)
			KIT.quad(
				st, p.call(-1.0, l0), p.call(1.0, l0), p.call(1.0, l1), p.call(-1.0, l1), TOWER, out
			)
	for s in [-1.0, 1.0]:
		for k in range(20):
			var y := 0.2 + k * 0.62
			var grow: float = lerpf(0.72, 0.2, clampf(y / 2.6, 0.0, 1.0)) if y < 2.6 else 0.12
			var long := 0.8 if k % 2 else 0.46
			box(
				Vector3(s * (a + grow - long * 0.5 + 0.03), y, c + grow - 0.16),
				Vector3(long, 0.36, 0.4),
				vary(BLOCK * Color(1.1, 1.1, 1.1, 1), 0.12)
			)
	for q in [
		[-2.5, 3.9, true], [2.3, 4.6, true], [-0.2, 7.4, true], [2.4, 9.4, false], [-2.6, 9.0, true]
	]:
		_loop(Transform3D(Basis(), Vector3(q[0], q[1], c + 0.17)), q[2])
	for q in [[1.4, 5.2, true], [-1.6, 8.6, false]]:
		var m := Transform3D(
			Basis(Vector3(0, 0, -1), Vector3.UP, Vector3.RIGHT), Vector3(a + 0.17, q[1], q[0])
		)
		_loop(m, q[2])
	_tower_door(c)
	KIT.quad(
		st,
		Vector3(-a, top, -c),
		Vector3(a, top, -c),
		Vector3(a, top, c),
		Vector3(-a, top, c),
		BLOCK,
		Vector3.UP
	)
	_battlements(a, c, top)
	# The gallowglass's cloth still hangs, faded woad over undyed.
	for s in [-1.0, 1.0]:
		_banner(Vector3(s * 1.55 - 0.1, 5.4, c + 0.34), 0.95, 2.7, s)
	finish(
		holder,
		"LM_%s" % id,
		box_shape(Vector3(a * 2.2, 14.0, c * 2.2)),
		Transform3D(Basis(), Vector3(0, 6.5, 0))
	)


func _tower_door(c: float) -> void:
	var z := c + 0.55
	steps(-0.1, 2.6, z + 1.9, z - 0.2, 1.0)
	# A pointed arch of dressed stone round an oak door.
	var spring := 2.5
	for s in [-1.0, 1.0]:
		for k in range(4):
			box(
				Vector3(-0.1 + s * 0.92, 1.18 + k * 0.38, z),
				Vector3(0.42, 0.34, 0.6),
				vary(BLOCK, 0.12)
			)
		for k in range(5):
			var t := (k + 0.5) / 5.0
			var x: float = -0.1 + s * lerpf(0.92, 0.12, t * t)
			var y := spring + 1.05 * sin(t * PI * 0.5)
			box(Vector3(x, y, z), Vector3(0.46, 0.32, 0.6), vary(BLOCK, 0.12))
	KIT.quad(
		st,
		Vector3(-0.95, 0.9, z - 0.12),
		Vector3(0.75, 0.9, z - 0.12),
		Vector3(0.55, 3.3, z - 0.12),
		Vector3(-0.75, 3.3, z - 0.12),
		DARK,
		Vector3.BACK
	)
	for k in range(5):
		var x := -0.74 + k * 0.32
		box(
			Vector3(x, 1.95, z),
			Vector3(0.3, 1.95 + 0.4 * sin(PI * (k + 0.5) / 5.0), 0.08),
			vary(OAK)
		)
	for y in [1.35, 2.3]:
		box(Vector3(-0.1, y, z + 0.06), Vector3(1.6, 0.11, 0.04), IRON)
	for s in [-1.0, 1.0]:
		var hook := Vector3(-0.1 + s * 1.75, 3.05, z + 0.5)
		KIT.beam(st, hook - Vector3(0, 0, 0.7), hook, 0.06, IRON)
		lantern(hook, "tower_lamp" if s > 0 else "small_lamp")
	# The box on corbels above the door.
	for e in [-1.0, -0.33, 0.33, 1.0]:
		KIT.column(
			st, Transform3D(), e - 0.25, e + 0.05, c, c + 0.95, 10.0, 10.8, 10.8, BLOCK, BLOCK
		)
	box(Vector3(-0.1, 11.7, c + 0.5), Vector3(2.7, 1.9, 1.0), TOWER)


func _banner(top: Vector3, wide: float, tall: float, sway: float) -> void:
	KIT.beam(
		st, top + Vector3(-wide * 0.65, 0.05, 0), top + Vector3(wide * 0.65, 0.05, 0), 0.07, OAK
	)
	var rows := 9
	var cols := 5
	var at := func(i: int, j: int) -> Vector3:
		var u := float(i) / cols
		var v := float(j) / rows
		var ragged := 0.22 * sin(i * 2.4 + sway) if j == rows else 0.0
		return (
			top
			+ Vector3(
				(u - 0.5) * wide + 0.05 * sin(v * 4.0 + sway),
				-tall * v + ragged,
				0.07 * sin(u * 7.0 + v * 3.0 + sway) * (0.4 + v)
			)
		)
	for j in range(rows):
		for i in range(cols):
			var edge: bool = i == 0 or i == cols - 1
			var col := Color(0.3, 0.275, 0.23, 0.1) if edge else Color(0.075, 0.115, 0.2, 0.1)
			KIT.quad(
				st,
				at.call(i, j),
				at.call(i + 1, j),
				at.call(i + 1, j + 1),
				at.call(i, j + 1),
				vary(col, 0.1),
				Vector3.BACK
			)


## Irish battlements: each merlon steps up in the middle.
func _battlements(a: float, c: float, top: float) -> void:
	for f in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
		var out := Vector3(f[0], 0, f[1])
		var side := Vector3(-f[1], 0, f[0])
		var ext: float = a if f[0] != 0 else c
		var wide: float = c if f[0] != 0 else a
		var m := Transform3D(Basis(side, Vector3.UP, out), out * ext + Vector3(0, top, 0))
		KIT.column(st, m, -wide, wide, -0.42, 0.06, -0.1, 0.62, 0.62, TOWER, BLOCK)
		for k in range(3):
			var u := lerpf(-wide, wide, (k + 0.5) / 3.0)
			KIT.column(st, m, u - 0.8, u + 0.8, -0.42, 0.06, 0.6, 1.15, 1.15, TOWER, BLOCK)
			if rng.randf() > 0.15:
				KIT.column(st, m, u - 0.38, u + 0.38, -0.42, 0.06, 1.1, 1.72, 1.72, TOWER, BLOCK)
