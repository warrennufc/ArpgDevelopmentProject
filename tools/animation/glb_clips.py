"""Copies one animation from a glb into another without touching a single key (plain Python).

Blender re-samples and re-bases clips when it exports them; an approved clip has to stay what was
approved. Tracks are matched by node name; only rotations and the Hips position come along.
"""
import json
import struct

COMPONENTS = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}


def read_glb(path):
    """The glTF document (a dict) and its binary buffer (a bytearray)."""
    with open(path, "rb") as fh:
        data = fh.read()
    size = struct.unpack_from("<I", data, 12)[0]
    return json.loads(data[20:20 + size]), bytearray(data[28 + size:])


def write_glb(path, doc, buffer):
    buffer = bytes(buffer) + b"\0" * (-len(buffer) % 4)
    doc["buffers"] = [{"byteLength": len(buffer)}]
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(path, "wb") as fh:
        fh.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(buffer)))
        fh.write(struct.pack("<I4s", len(text), b"JSON") + text)
        fh.write(struct.pack("<I4s", len(buffer), b"BIN\0") + buffer)


def accessor_bytes(doc, buffer, index):
    """The raw float bytes behind an accessor (tightly packed, as animation data always is)."""
    accessor = doc["accessors"][index]
    if accessor["componentType"] != 5126:
        raise ValueError("animation data is not 32-bit float")
    view = doc["bufferViews"][accessor["bufferView"]]
    start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
    return bytes(buffer[start:start + accessor["count"] * COMPONENTS[accessor["type"]] * 4])


def copy_animation(source, target, name, keep):
    """Put animation `name` of source into target, replacing one of the same name.

    source and target are (doc, buffer) pairs; keep(node name, path) says which tracks to take.
    Returns the number of tracks copied.
    """
    doc, buffer = source
    out, out_buffer = target
    clip = next(a for a in doc["animations"] if a["name"] == name)
    nodes = {n.get("name"): i for i, n in enumerate(out["nodes"])}
    moved = {}

    def move(index):
        if index not in moved:
            raw = accessor_bytes(doc, buffer, index)
            out_buffer.extend(b"\0" * (-len(out_buffer) % 4))
            out["bufferViews"].append({"buffer": 0, "byteOffset": len(out_buffer), "byteLength": len(raw)})
            out_buffer.extend(raw)
            accessor = {k: v for k, v in doc["accessors"][index].items() if k not in ("bufferView", "byteOffset")}
            out["accessors"].append(dict(accessor, bufferView=len(out["bufferViews"]) - 1))
            moved[index] = len(out["accessors"]) - 1
        return moved[index]

    channels, samplers = [], []
    for channel in clip["channels"]:
        bone, path = doc["nodes"][channel["target"]["node"]].get("name"), channel["target"]["path"]
        if bone not in nodes or not keep(bone, path):
            continue
        sampler = clip["samplers"][channel["sampler"]]
        samplers.append(dict(sampler, input=move(sampler["input"]), output=move(sampler["output"])))
        channels.append({"sampler": len(samplers) - 1, "target": {"node": nodes[bone], "path": path}})
    out["animations"] = [a for a in out.get("animations", []) if a["name"] != name]
    out["animations"].append({"name": name, "channels": channels, "samplers": samplers})
    return len(channels)
