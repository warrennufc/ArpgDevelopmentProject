class_name LaidStone
extends RefCounted
## Checks on walls laid a stone at a time (tools/world/levels/coast_houses.gd), for the
## smoke tests of the zones that have them.

const TO_CAMERA := Vector3(0.57735, 0.57735, 0.57735)
## Vertex alpha from which clachan.gdshader draws courses of its own on a flat wall.
const DRAWN_ON := 0.5


## What is wrong with a prop's walls, or an empty array: it has laid stones, only the
## sides the camera sees, they cast no shadow but what stands behind them does, and no
## flat wall with courses drawn on it is left.
static func faults(prop: Node3D) -> Array[String]:
	var out: Array[String] = []
	var stones := prop.get_node_or_null("Stones") as MeshInstance3D
	if stones == null:
		return ["%s has no laid stones" % prop.name]
	if stones.mesh.get_faces().size() < 900:
		out.append("%s has hardly a stone" % prop.name)
	if stones.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		out.append("%s: every lamp would draw its stones again" % prop.name)
	var body := prop.get_node("Mesh") as MeshInstance3D
	if body.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		out.append("%s casts no shadow" % prop.name)
	var eye := prop.global_transform.basis.inverse() * TO_CAMERA
	var faces := stones.mesh.get_faces()
	var turned := 0
	for i in range(0, faces.size(), 3):
		# Godot's front faces wind clockwise as seen from the front.
		var n := (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).normalized()
		turned += 1 if n.dot(eye) < -0.1 else 0
	if turned > faces.size() / 3 * 0.02:
		out.append("%s: %d triangles are turned from the camera" % [prop.name, turned])
	var tones: PackedColorArray = body.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	for c in tones:
		if c.a > DRAWN_ON:
			out.append("%s still has courses drawn on a flat wall" % prop.name)
			break
	return out
