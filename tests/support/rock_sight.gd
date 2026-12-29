class_name RockSight
extends ZoneSight
## ZoneSight that also counts the instanced rock: basalt columns, fallen drums and
## boulders, up to several metres tall, drawn as MultiMeshes and so not under
## Props, or as merged pieces. Without them a wall of columns in front of a fight passes unseen.


func _init(zone: Node3D, holder: String, kinds: Array[String]) -> void:
	super(zone)
	for n in zone.get_node(holder).find_children("*", "MeshInstance3D", true, false):
		if String(n.name).split("_")[0] in kinds:  # columns merged into one mesh
			_add_wall(n as MeshInstance3D)
	for n in zone.get_node(holder).find_children("*", "MultiMeshInstance3D", true, false):
		var rock := n as MultiMeshInstance3D
		if String(rock.name).split("_")[0] in kinds:
			_add_rock(zone, rock)


func _add_rock(zone: Node3D, rock: MultiMeshInstance3D) -> void:
	# From the buffer: headless, get_instance_transform() answers identity.
	var one := rock.multimesh.mesh.get_faces()
	var faces := PackedVector3Array()
	for i in range(rock.multimesh.instance_count):
		faces.append_array(MultiMeshPlaces.transform_of(rock.multimesh, i) * one)
	var bounds := AABB(faces[0], Vector3.ZERO)
	for v in faces:
		bounds = bounds.expand(v)
	var triangles := TriangleMesh.new()
	triangles.create_from_faces(faces)
	# Something for blocker() to name; it leaves with the zone.
	var label := MeshInstance3D.new()
	label.name = "Sight_%s" % rock.name
	zone.add_child(label)
	walls.append([Transform3D.IDENTITY, bounds, triangles, label])
