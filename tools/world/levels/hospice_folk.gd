extends RefCounted
## PLACEHOLDER people for the Hospice of the Last Lantern (World & Levels tool,
## not shipped): pilgrims, a gate watch and the keepers, standing, sitting or
## kneeling, until Art and Animation have real townsfolk (issue #171). One small
## mesh and a collider for each entry in the layout's town "folk", and for each
## open service that has a keeper. hospice_people.gd models them. Original work.

const PEOPLE := preload("res://tools/world/levels/hospice_people.gd")
const HOODED := preload("res://tools/world/levels/hooded_folk.gd")

const WOAD := Color(0.1, 0.165, 0.3)
const GREY := Color(0.2, 0.205, 0.215)
const MADDER := Color(0.34, 0.065, 0.045)
const RUSSET := Color(0.27, 0.125, 0.06)
const UNDYED := Color(0.4, 0.34, 0.25)
const SAFFRON := Color(0.47, 0.25, 0.07)
const NIGHT := Color(0.05, 0.06, 0.15)
const MOSS := Color(0.15, 0.15, 0.085)
const LINEN := Color(0.5, 0.45, 0.36)
const HIDE := Color(0.17, 0.1, 0.055)

## Who is who: a folk entry's "look" names one of these (hospice_people.draw explains
## the keys). The pose must be the one the entry gives.
const LOOKS := {
	"lantern_keeper":
	{
		"pose": "stand",
		"does": "lantern",
		"kirtle": GREY,
		"mantle": UNDYED,
		"hem": 0.12,
		"head": "bare",
		"hair": "white",
		"beard": 1.0,
		"stoop": 0.35
	},
	"smith":
	{
		"pose": "stand",
		"does": "hammer",
		"kirtle": RUSSET,
		"apron": HIDE,
		"hem": 0.6,
		"head": "band",
		"hair": "red",
		"beard": 0.6,
		"bare_arms": true
	},
	"pedlar":
	{
		"pose": "stand",
		"does": "speak",
		"kirtle": SAFFRON,
		"mantle": MOSS,
		"hem": 0.55,
		"head": "straw",
		"hair": "brown",
		"beard": 0.2
	},
	"star_reader":
	{
		"pose": "stand",
		"does": "astrolabe",
		"kirtle": NIGHT,
		"mantle": WOAD,
		"hem": 0.08,
		"head": "coif",
		"hair": "white",
		"beard": 0.8,
		"stoop": 0.6
	},
	"watchman":
	{
		"pose": "stand",
		"does": "spear",
		"kirtle": UNDYED,
		"quilted": true,
		"hem": 0.62,
		"head": "kettle",
		"hair": "brown",
		"beard": 0.3,
		"mantle": WOAD
	},
	"watchwoman":
	{
		"pose": "stand",
		"does": "spear",
		"kirtle": GREY,
		"quilted": true,
		"hem": 0.55,
		"head": "kettle",
		"hair": "red"
	},
	"gallowglass":
	{
		"pose": "stand",
		"does": "axe",
		"kirtle": UNDYED,
		"quilted": true,
		"hem": 0.58,
		"head": "bascinet",
		"hair": "dark",
		"beard": 0.8,
		"mantle": GREY
	},
	"infirmarian":
	{"pose": "stand", "does": "bowl", "kirtle": GREY, "apron": LINEN, "hem": 0.1, "head": "veil"},
	"goodwife":
	{
		"pose": "stand",
		"does": "clasp",
		"kirtle": RUSSET,
		"hem": 0.09,
		"head": "roll",
		"mantle": GREY
	},
	"mother":
	{"pose": "stand", "does": "lead", "kirtle": GREY, "hem": 0.09, "head": "veil", "mantle": WOAD},
	"child":
	{
		"pose": "stand",
		"does": "hold_hand",
		"hold": 1.0,
		"kirtle": RUSSET,
		"hem": 0.42,
		"head": "bare",
		"hair": "red"
	},
	"buyer":
	{
		"pose": "stand",
		"does": "crossed",
		"kirtle": SAFFRON,
		"hem": 0.5,
		"head": "bare",
		"hair": "dark",
		"beard": 0.4,
		"mantle": RUSSET
	},
	"walker":
	{
		"pose": "stand",
		"does": "staff",
		"kirtle": UNDYED,
		"hem": 0.45,
		"head": "hood",
		"hair": "brown",
		"beard": 0.5,
		"mantle": RUSSET
	},
	"old_walker":
	{
		"pose": "stand",
		"does": "staff",
		"kirtle": GREY,
		"hem": 0.3,
		"head": "straw",
		"hair": "grey",
		"beard": 1.0,
		"stoop": 1.0,
		"mantle": MOSS
	},
	"praying_man":
	{
		"pose": "kneel",
		"does": "pray",
		"kirtle": UNDYED,
		"head": "bare",
		"hair": "brown",
		"beard": 0.4,
		"mantle": MADDER
	},
	"praying_wife":
	{"pose": "kneel", "does": "pray", "kirtle": RUSSET, "head": "roll", "mantle": MOSS},
	"praying_girl":
	{"pose": "kneel", "does": "pray", "kirtle": UNDYED, "head": "bare", "hair": "red"},
	"praying_old":
	{
		"pose": "kneel",
		"does": "clasp",
		"kirtle": GREY,
		"head": "hood",
		"hair": "white",
		"beard": 1.0,
		"stoop": 0.8,
		"mantle": GREY
	},
	"praying_widow":
	{"pose": "kneel", "does": "pray", "kirtle": GREY, "head": "veil", "mantle": WOAD, "nod": 0.15},
	"mourner":
	{
		"pose": "kneel",
		"does": "rest",
		"kirtle": GREY,
		"head": "hood",
		"mantle": RUSSET,
		"stoop": 0.9,
		"nod": 0.2
	},
	"sitting_man":
	{
		"pose": "sit",
		"does": "warm",
		"kirtle": UNDYED,
		"hem": 0.36,
		"head": "bare",
		"hair": "dark",
		"beard": 0.6,
		"mantle": RUSSET
	},
	"sitting_wife":
	{"pose": "sit", "does": "baby", "kirtle": MADDER, "hem": 0.12, "head": "roll", "nod": 0.2},
	"sitting_old":
	{
		"pose": "sit",
		"does": "knees",
		"kirtle": GREY,
		"hem": 0.2,
		"head": "hood",
		"hair": "white",
		"beard": 0.9,
		"stoop": 0.7,
		"mantle": WOAD
	},
	"sitting_eater":
	{
		"pose": "sit",
		"does": "bowl",
		"kirtle": SAFFRON,
		"hem": 0.36,
		"head": "coif",
		"hair": "brown",
		"beard": 0.1,
		"mantle": GREY
	},
	"sitting_child":
	{
		"pose": "sit",
		"does": "warm",
		"kirtle": SAFFRON,
		"hem": 0.36,
		"head": "bare",
		"hair": "brown"
	},
}
const SEAT := Color(0.15, 0.095, 0.058)

var b: Object


func _init(builder: Object) -> void:
	b = builder


func build(holder: Node) -> void:
	var folk: Array = b.z["town"]["folk"]
	if not folk.any(func(f: Dictionary) -> bool: return f.has("look")):
		HOODED.new(b).build(holder)  # Dunkeel and Kilfarrow have no looks yet
		return
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.roughness = 0.95
	cloth.metallic_specular = 0.2
	# A mantle is one sheet, seen from the inside where it falls open.
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	b.save_res(cloth, "folk_cloth")
	for f in folk:
		_person(holder, f, String(f["look"]), cloth)
	for s in b.z["town"]["services"]:
		if s["open"] and s.has("look"):
			_person(holder, s, String(s["look"]), cloth)


func _person(holder: Node, entry: Dictionary, who: String, m: Material) -> void:
	var look: Dictionary = LOOKS[who].duplicate()
	var id := String(entry["id"])
	if entry.has("pose") and entry["pose"] != look["pose"]:
		push_error("%s: the look %s does not %s" % [id, who, entry["pose"]])
	if entry.has("mantle"):  # the same kind of person in another colour
		look["mantle"] = get_script().get_script_constant_map()[String(entry["mantle"]).to_upper()]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var seed_value := rng.randi()
	var mesh := _figure(look, seed_value, false)
	mesh.surface_set_material(0, m)
	b.save_res(mesh, "mesh_folk_%s" % id)
	var shade := _figure(look, seed_value, true)
	b.save_res(shade, "mesh_folk_%s_shadow" % id)
	var x: float = entry["pos"][0]
	var y: float = entry["pos"][1]
	var to := Vector2(entry["face"][0] - x, entry["face"][1] - y)
	var size := 0.66 if entry.get("role", "") == "child" else rng.randf_range(0.96, 1.05)
	var basis := Basis(Vector3.UP, atan2(-to.x, to.y))
	var at := Vector3(x, float(b.h_at(x, y)) - 0.01, -y)
	var shape: Shape3D = b.call("_cyl", 0.33, 1.7)
	var lift := Transform3D(Basis(), Vector3(0, 0.85, 0))
	# The collider must not be scaled, so the size sits on the mesh alone.
	var node: Node3D = b.call("_prop_body", holder, id, mesh, Transform3D(basis, at), shape, lift)
	var body := node.get_node("Mesh") as MeshInstance3D
	body.scale = Vector3.ONE * size
	# Every shadow lamp redraws what it reaches, so a plain figure casts the shadow.
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var caster := MeshInstance3D.new()
	caster.mesh = shade
	caster.scale = Vector3.ONE * size
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	b.add(node, caster, "Shadow")


func _figure(look: Dictionary, seed_value: int, coarse: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var people: RefCounted = PEOPLE.new()
	people.set("coarse", coarse)
	people.call("draw", st, look, seed_value)
	if look["pose"] == "sit":
		people.call("seat", SEAT)
	st.index()
	return st.commit()
