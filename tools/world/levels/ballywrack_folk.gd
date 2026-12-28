extends RefCounted
## PLACEHOLDER people of Ballywrack (World & Levels tool, not shipped): the watch, the
## shore workers, the drinkers round the salvage fire and the keepers, each a still
## figure at their own work, until Art and Animation have real townsfolk (issue #175).
## One mesh, a plain copy that casts the shadow, and a collider for each entry in the
## layout's town "folk" and each open service with a "look". ballywrack_people.gd models
## them; folk_cloth.gdshader lets the wind have their mantles. Original work.

const PEOPLE := preload("res://tools/world/levels/ballywrack_people.gd")
const CLOTH := preload("res://assets/shaders/world/folk_cloth.gdshader")

const WOAD := Color(0.09, 0.125, 0.18)
const SLATE := Color(0.18, 0.19, 0.205)
const MADDER := Color(0.25, 0.07, 0.048)
const RUSSET := Color(0.26, 0.125, 0.06)
const UNDYED := Color(0.38, 0.325, 0.24)
const SAFFRON := Color(0.44, 0.24, 0.07)
const MOSS := Color(0.15, 0.155, 0.08)
const LINEN := Color(0.48, 0.44, 0.36)
const HIDE := Color(0.16, 0.095, 0.055)
const TARRED := Color(0.065, 0.055, 0.048)
## The top of a fireside settle (ballywrack_yard.gd), and how high a sitting figure's
## haunches are, in metres.
const SETTLE_TOP := 0.41
const HAUNCH := 0.34
const SEAT := Color(0.16, 0.115, 0.08)

## Who is who: an entry's "look" names one of these; hospice_people.draw explains the
## keys and ballywrack_people._hands the trades. The pose must be the entry's own.
const LOOKS := {
	"wrack_wife":
	{
		"pose": "stand",
		"does": "staff",
		"kirtle": SLATE,
		"mantle": MADDER,
		"hem": 0.08,
		"head": "veil",
		"stoop": 0.55
	},
	"smith":
	{
		"pose": "stand",
		"does": "hammer",
		"kirtle": RUSSET,
		"apron": HIDE,
		"hem": 0.6,
		"head": "band",
		"hair": "dark",
		"beard": 0.7,
		"bare_arms": true
	},
	"apprentice":
	{
		"pose": "stand",
		"does": "tongs",
		"kirtle": UNDYED,
		"apron": HIDE,
		"hem": 0.62,
		"head": "bare",
		"hair": "red",
		"bare_arms": true,
		"stoop": 0.3
	},
	"salvor":
	{
		"pose": "stand",
		"does": "scales",
		"kirtle": SAFFRON,
		"hem": 0.45,
		"head": "coif",
		"hair": "grey",
		"beard": 0.7
	},
	"well_keeper":
	{
		"pose": "stand",
		"does": "bowl",
		"kirtle": UNDYED,
		"mantle": WOAD,
		"hem": 0.08,
		"head": "hood",
		"hair": "white",
		"stoop": 0.3
	},
	"kern":
	{
		"pose": "stand",
		"does": "spear",
		"kirtle": SAFFRON,
		"hem": 0.55,
		"head": "bare",
		"hair": "brown",
		"beard": 0.5,
		"mantle": MOSS
	},
	"watchman":
	{
		"pose": "stand",
		"does": "spear",
		"kirtle": UNDYED,
		"quilted": true,
		"hem": 0.62,
		"head": "kettle",
		"hair": "dark",
		"beard": 0.4,
		"mantle": SLATE
	},
	"watchwoman":
	{
		"pose": "stand",
		"does": "spear",
		"kirtle": SLATE,
		"quilted": true,
		"hem": 0.55,
		"head": "kettle",
		"hair": "red",
		"mantle": MOSS
	},
	"net_mender":
	{
		"pose": "sit",
		"does": "net",
		"kirtle": SLATE,
		"hem": 0.36,
		"head": "hood",
		"mantle": RUSSET,
		"hair": "white",
		"beard": 0.9,
		"stoop": 0.5
	},
	"gutter":
	{
		"pose": "sit",
		"does": "gut",
		"kirtle": MADDER,
		"apron": TARRED,
		"hem": 0.14,
		"head": "roll",
		"bare_arms": true,
		"nod": 0.15
	},
	"fishwife":
	{
		"pose": "stand",
		"does": "basket",
		"kirtle": RUSSET,
		"apron": LINEN,
		"hem": 0.16,
		"head": "roll",
		"bare_arms": true
	},
	"washerwoman":
	{
		"pose": "stand",
		"does": "reach",
		"kirtle": MOSS,
		"apron": LINEN,
		"hem": 0.12,
		"head": "veil",
		"bare_arms": true
	},
	"wrack_carrier":
	{
		"pose": "stand",
		"does": "creel",
		"kirtle": UNDYED,
		"hem": 0.58,
		"head": "band",
		"hair": "brown",
		"beard": 0.3,
		"stoop": 0.8
	},
	"wrack_woman":
	{"pose": "stand", "does": "creel", "kirtle": MADDER, "hem": 0.3, "head": "roll", "stoop": 0.7},
	"hauler":
	{
		"pose": "stand",
		"does": "haul",
		"kirtle": RUSSET,
		"hem": 0.62,
		"head": "band",
		"hair": "dark",
		"beard": 0.6,
		"bare_arms": true,
		"stoop": -0.8
	},
	"old_hauler":
	{
		"pose": "stand",
		"does": "haul",
		"kirtle": UNDYED,
		"hem": 0.56,
		"head": "coif",
		"hair": "grey",
		"beard": 0.9,
		"bare_arms": true,
		"stoop": -0.6
	},
	"lookout":
	{
		"pose": "stand",
		"does": "shade",
		"kirtle": SLATE,
		"hem": 0.5,
		"head": "bare",
		"hair": "red",
		"beard": 0.4,
		"mantle": TARRED
	},
	"pointer":
	{
		"pose": "stand",
		"does": "point",
		"kirtle": UNDYED,
		"hem": 0.42,
		"head": "hood",
		"hair": "brown",
		"mantle": RUSSET
	},
	"buyer":
	{
		"pose": "stand",
		"does": "crossed",
		"kirtle": UNDYED,
		"hem": 0.5,
		"head": "bare",
		"hair": "brown",
		"beard": 0.4,
		"mantle": WOAD
	},
	"drinker":
	{
		"pose": "sit",
		"does": "mether",
		"kirtle": UNDYED,
		"hem": 0.36,
		"head": "bare",
		"hair": "dark",
		"beard": 0.7,
		"mantle": RUSSET
	},
	"warmer":
	{
		"pose": "sit",
		"does": "warm",
		"kirtle": SLATE,
		"hem": 0.36,
		"head": "coif",
		"hair": "brown",
		"beard": 0.3,
		"mantle": MADDER
	},
	"storyteller":
	{
		"pose": "sit",
		"does": "speak",
		"kirtle": SAFFRON,
		"hem": 0.2,
		"head": "bare",
		"hair": "white",
		"beard": 1.0,
		"mantle": SLATE,
		"stoop": 0.3
	},
	"nurse":
	{
		"pose": "sit",
		"does": "baby",
		"kirtle": MOSS,
		"hem": 0.12,
		"head": "roll",
		"mantle": UNDYED,
		"nod": 0.2
	},
	"castaway":
	{
		"pose": "sit",
		"does": "knees",
		"kirtle": LINEN,
		"hem": 0.36,
		"head": "bare",
		"hair": "dark",
		"beard": 0.3,
		"mantle": UNDYED,
		"stoop": 0.9
	},
	"praying_widow":
	{
		"pose": "kneel",
		"does": "pray",
		"kirtle": SLATE,
		"head": "veil",
		"mantle": TARRED,
		"nod": 0.15
	},
	"child":
	{
		"pose": "stand",
		"does": "point",
		"kirtle": SAFFRON,
		"hem": 0.45,
		"head": "bare",
		"hair": "red"
	},
	"sitting_child":
	{"pose": "sit", "does": "warm", "kirtle": UNDYED, "hem": 0.36, "head": "bare", "hair": "red"},
}

var b: Object


func _init(builder: Object) -> void:
	b = builder


## Who lives here, who models them, and the dyes a "mantle" may name: another town with
## its own people overrides these (kilfarrow_folk.gd).
func looks() -> Dictionary:
	return LOOKS


func figures() -> GDScript:
	return PEOPLE


func wools() -> Dictionary:
	return get_script().get_script_constant_map()


## The cloth they all wear. The shader's own "flight" is the wind off the sea.
func cloth_mat() -> ShaderMaterial:
	var cloth := ShaderMaterial.new()
	cloth.shader = CLOTH
	return cloth


func build(holder: Node) -> void:
	var cloth := cloth_mat()
	b.save_res(cloth, "folk_cloth")
	for f in b.z["town"]["folk"]:
		_person(holder, f, cloth)
	for s in b.z["town"]["services"]:
		if s["open"] and s.has("look"):
			_person(holder, s, cloth)


func _person(holder: Node, entry: Dictionary, cloth: Material) -> void:
	var id := String(entry["id"])
	var look: Dictionary = looks()[entry["look"]].duplicate()
	if entry.has("pose") and entry["pose"] != look["pose"]:
		push_error("%s: the look %s does not %s" % [id, entry["look"], entry["pose"]])
	if entry.has("mantle"):  # the same kind of person in another colour
		look["mantle"] = wools()[String(entry["mantle"]).to_upper()]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var seed_value := rng.randi()
	var size := 0.66 if entry.get("role", "") == "child" else rng.randf_range(0.96, 1.05)
	var at: Vector3 = _on_ground(entry["pos"], -0.01)
	var to := _on_ground(entry["face"], 0.0) - at
	var stand := Transform3D(Basis(Vector3.UP, atan2(-to.x, -to.z)), at)
	if entry.has("rope_to"):  # [x, y, height]: what their line is made fast to
		var r: Array = entry["rope_to"]
		look["rope"] = stand.affine_inverse() * _on_ground(r, r[2]) / size
	var on_settle: bool = entry.get("on_settle", false)
	var mesh := _figure(look, seed_value, false, on_settle)
	mesh.surface_set_material(0, cloth)
	b.save_res(mesh, "mesh_folk_%s" % id)
	var shade := _figure(look, seed_value, true, on_settle)
	b.save_res(shade, "mesh_folk_%s_shadow" % id)
	var shape: Shape3D = b.call("_cyl", 0.33, 1.7)
	var lift := Transform3D(Basis(), Vector3(0, 0.85, 0))
	# The collider must not be scaled, so the size sits on the mesh alone.
	var node: Node3D = b.call("_prop_body", holder, id, mesh, stand, shape, lift)
	var body := node.get_node("Mesh") as MeshInstance3D
	body.scale = Vector3.ONE * size
	if on_settle:  # a child's feet hang clear of the ground
		body.position.y = float(entry.get("seat_top", SETTLE_TOP)) - HAUNCH * size
	# Every shadow lamp redraws what it reaches, so a plain figure casts the shadow.
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var caster := MeshInstance3D.new()
	caster.mesh = shade
	caster.transform = body.transform
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	b.add(node, caster, "Shadow")


func _on_ground(p: Array, lift: float) -> Vector3:
	return Vector3(p[0], float(b.h_at(p[0], p[1])) + lift, -p[1])


func _figure(look: Dictionary, seed_value: int, coarse: bool, on_settle: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var people: RefCounted = figures().new()
	people.set("coarse", coarse)
	people.call("draw", st, look, seed_value)
	if look["pose"] == "sit" and not on_settle:
		people.call("seat", SEAT)
	st.index()
	return st.commit()
