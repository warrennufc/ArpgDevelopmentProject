class_name SluaghKit
extends RefCounted
## What every Drowned Oarsman shares: its bones, its clips, its oar and how it
## holds it.

const CLIPS: Array[String] = [
	"res://assets/animation/sluagh_locomotion.glb", "res://assets/animation/sluagh_attacks.glb"
]
const OAR := "res://assets/models/mobs/oar.glb"
## The oar is the tell of the blow. Lit by the zone alone it takes the tone of the ground
## and is lost on it, so it gives a little pale light of its own.
const OAR_GLOW := Color(0.8, 0.76, 0.62)
const OAR_GLOW_ENERGY := 0.4

var rig: MobRig
var library := ClipLibrary.new()
var loops: Array[ClipLibrary.Clip] = []
var idle: Array[ClipLibrary.Clip] = []
var strike: Array[ClipLibrary.Clip] = []
## Metres of one cycle of each loop as (right, forward).
var strides := PackedVector2Array()
## Seconds into the strike at which the blow lands.
var contact := 0.6
var grip := Transform3D.IDENTITY
var oar: Mesh
## How each finger closes round the oar, by bone. The same in every clip, so it is set once
## and not posed again.
var fists: Dictionary[String, Quaternion] = {}
var dark := StandardMaterial3D.new()


func _init(skeleton: Skeleton3D) -> void:
	rig = MobRig.new(skeleton)
	for path in CLIPS:
		library.add(path)
	for clip: StringName in [
		&"sluagh_walk", &"sluagh_chase", &"sluagh_step_right", &"sluagh_step_left"
	]:
		var loop := library.clip(clip)
		loops.append(loop)
		var way := Vector2.from_angle(PI / 2.0 - deg_to_rad(loop.direction))
		strides.append(way * loop.native_speed * loop.length)
	idle.append(library.clip(&"sluagh_idle"))
	strike.append(library.clip(&"sluagh_strike"))
	_close_fists(idle[0].animation)
	contact = strike[0].events["contact"]
	var info := ClipLibrary.read_json(CLIPS[1].get_basename() + ".clips.json")
	grip = _grip(info["sluagh_strike"]["weapon_grip"])
	var scene := ClipLibrary.load_scene(OAR)
	oar = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	var wood := oar.surface_get_material(0).duplicate() as BaseMaterial3D
	wood.emission_enabled = true
	wood.emission = OAR_GLOW
	wood.emission_energy_multiplier = OAR_GLOW_ENERGY
	oar = oar.duplicate()
	oar.surface_set_material(0, wood)
	scene.free()


func _close_fists(from: Animation) -> void:
	for track in from.get_track_count():
		var bone := String(from.track_get_path(track).get_concatenated_subnames())
		if from.track_get_type(track) != Animation.TYPE_ROTATION_3D or not bone in rig.still:
			continue
		if not ("Jaw" in bone or "Eye" in bone):
			fists[bone] = from.rotation_track_interpolate(track, 0.0)


static func _grip(held: Dictionary) -> Transform3D:
	var p: Array = held["position"]
	var q: Array = held["quaternion"]
	return Transform3D(Basis(Quaternion(q[0], q[1], q[2], q[3])), Vector3(p[0], p[1], p[2]))
