extends "res://tools/world/levels/hospice_gates.gd"
## Landmarks and camp dressing of the Hospice of the Last Lantern (World & Levels
## tool, not shipped), matched to the concept pack
## docs/art/inspiration/2026-12-25-act4-hospice-last-lantern and to real places
## named in docs/art/inspiration/reference/act4-rathsolas.md: a stone "lantern of
## the dead", and a pilgrims' hospital like St John's at Newtown Trim. Local +Z
## faces plan south, toward the camera side. Tall pieces stand on the north and
## west sides, so nothing here hides the court. Original work.


func build_all(props: Node) -> void:
	super(props)
	# A lantern's own stone must not shade the light it holds.
	var body := props.get_node("LM_last_lantern/Mesh") as MeshInstance3D
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var h: Dictionary = b.z["hospice"]
	for i in range(h["tents"].size()):
		var t: Array = h["tents"][i]
		_begin(Vector2(t[0], t[1]))
		_tent(t[2], CLOTHS[int(t[3])], CLOTHS[(int(t[3]) + 2) % 4], t.size() > 4)
		# A tent pitched on the walking floor is solid; one behind its edge need not be.
		var on_floor: bool = b.field_at(b.sd_walk, t[0], t[1]) < 0.0
		_end(props, "tent_%02d" % i, 1.5 if on_floor else 0.0)
	_build_yard(props, h["yard"])
	for i in range(h["lantern_posts"].size()):
		_begin(Vector2(h["lantern_posts"][i][0], h["lantern_posts"][i][1]))
		_lantern_post()
		_end(props, "lantern_post_%02d" % i, 0.18)
	for i in range(h["candles"].size()):
		var c: Array = h["candles"][i]
		_begin(Vector2(c[0], c[1]))
		for k in range(int(c[3])):
			var a := rng.randf() * TAU
			var r := float(c[2]) * sqrt(rng.randf())
			_candle(gp(cos(a) * r, sin(a) * r))
		_end(props, "candles_%02d" % i, 0.0)
	for i in range(h["hearths"].size()):
		_begin(Vector2(h["hearths"][i][0], h["hearths"][i][1]))
		_hearth(h["hearths"][i][2])
		_end(props, "hearth_%02d" % i, float(h["hearths"][i][2]) + 0.1)


## No crater here, and the layout's obstacles are the hearths and posts above.
func _crater_rim(_props: Node) -> void:
	pass


func _obstacles(_props: Node) -> void:
	pass


func _lm_last_lantern() -> void:
	## A lantern of the dead: worn steps, a clustered shaft, a glazed stone head.
	var y := 0.0
	for s: Array in [[1.7, 0.3], [1.32, 0.28], [0.98, 0.28]]:
		STONEWORK.step(st, y, s[0], s[1], rng)
		y += s[1]
		# Candles crowd together where people knelt, and the wax runs over the edge.
		for k in range(int(s[0] * 4.0)):
			var mid := TAU * (k + rng.randf_range(0.0, 0.7)) / int(s[0] * 4.0)
			var out := Vector3(cos(mid), 0, sin(mid))
			STONEWORK.wax(st, out * s[0] * 0.86 + Vector3(0, y, 0), out, s[0] * 0.95, rng)
			for c in range(rng.randi_range(2, 5)):
				var a := mid + rng.randf_range(-0.11, 0.11) / float(s[0])
				var r: float = s[0] * rng.randf_range(0.8, 0.89)
				_candle(Vector3(cos(a) * r, y, sin(a) * r))
	STONEWORK.step(st, y, 0.66, 0.5, rng)
	STONEWORK.shaft(st, y + 0.5, 3.0, 5, rng)
	STONEWORK.band(st, y + 0.5, 0.45, 0.2)
	STONEWORK.band(st, y + 2.0, 0.4, 0.13)
	STONEWORK.band(st, y + 3.4, 0.5, 0.18)
	STONEWORK.band(st, y + 3.56, 0.68, 0.17)
	var h := y + 3.73
	KIT.box(_fire(), Transform3D(), Vector3(0, h + 0.5, 0), Vector3(0.56, 0.86, 0.56), PANE_HOT)
	for sx in [-0.4, 0.4]:
		for sz in [-0.4, 0.4]:
			KIT.box(st, Transform3D(), Vector3(sx, h + 0.5, sz), Vector3(0.15, 1.0, 0.15), ASHLAR)
	KIT.box(st, Transform3D(), Vector3(0, h + 1.05, 0), Vector3(1.04, 0.14, 1.04), ASHLAR)
	for k in range(4):
		var turn := Transform3D(Basis(Vector3.UP, k * PI * 0.5), Vector3(0, h, 0))
		KIT.beam(st, turn * Vector3(-0.36, 0.72, 0.42), turn * Vector3(0, 1.02, 0.42), 0.1, ASHLAR)
		KIT.beam(st, turn * Vector3(0.36, 0.72, 0.42), turn * Vector3(0, 1.02, 0.42), 0.1, ASHLAR)
		KIT.tri(
			st,
			turn * Vector3(-0.5, 1.12, 0.52),
			turn * Vector3(0.5, 1.12, 0.52),
			turn * Vector3(0, 1.62, 0.52),
			ASHLAR,
			turn.basis * Vector3.BACK
		)
		KIT.box(st, turn, Vector3(0, 0.5, 0.31), Vector3(0.04, 0.9, 0.04), IRON)
	KIT.cone(st, Transform3D(), Vector3(0, h + 1.12, 0), 0.62, 1.25, 8, ASHLAR)
	KIT.box(st, Transform3D(), Vector3(0, h + 2.55, 0), Vector3(0.07, 0.5, 0.07), ASHLAR)
	KIT.box(st, Transform3D(), Vector3(0, h + 2.6, 0), Vector3(0.32, 0.07, 0.07), ASHLAR)
	# Staves the pilgrims leave when they arrive, and small bundles at the foot.
	for k in range(9):
		var a := 3.45 + k * 0.19 + rng.randf_range(-0.06, 0.06)
		var foot := gp(cos(a) * 1.9, sin(a) * 1.9)
		var lean := a + rng.randf_range(-0.25, 0.25)
		var rest := Vector3(cos(lean) * 0.58, rng.randf_range(1.3, 1.5), -sin(lean) * 0.58)
		KIT.beam(st, foot, foot.lerp(rest, rng.randf_range(1.0, 1.25)), 0.042, TIMBER)
	_rag_line(Vector3(0, y + 2.9, 0), gp(-5.4, -8.6, 2.5))
	_rag_line(Vector3(0, y + 2.9, 0), gp(7.6, 13.0, 2.3))
