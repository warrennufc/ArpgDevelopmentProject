"""Write the pictures inside a .glb to the files Godot draws beside it.

    python docs/art/blender/unpack_textures.py assets/models/soldier/soldier.glb

Run it whenever a model under assets/ whose .import says gltf/embedded_image_handling=1 is
replaced. Godot unpacks those pictures once and never overwrites them, so without this the new
model wears the old ones. Then run the import and commit the pictures with the model;
tests/unit/test_unpacked_textures.gd fails if they differ.
"""
import json
import struct
import sys
from pathlib import Path


def pictures(model: Path) -> dict[Path, bytes]:
    """The pictures inside a .glb, keyed by the path Godot unpacks each to."""
    data = model.read_bytes()
    if data[:4] != b"glTF":
        raise SystemExit(f"{model} is not a .glb (run git lfs pull?)")
    json_end = 20 + struct.unpack_from("<I", data, 12)[0]
    gltf = json.loads(data[20:json_end])
    found = {}
    for image in gltf.get("images", []):
        if "bufferView" not in image:
            continue
        view = gltf["bufferViews"][image["bufferView"]]
        start = json_end + 8 + view.get("byteOffset", 0)
        kind = "png" if image["mimeType"] == "image/png" else "jpg"
        path = model.with_name(f"{model.stem}_{image['name']}.{kind}")
        found[path] = data[start : start + view["byteLength"]]
    return found


if __name__ == "__main__":
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    for name in sys.argv[1:]:
        for path, data in pictures(Path(name)).items():
            if path.exists() and path.read_bytes() == data:
                continue
            path.write_bytes(data)
            print("wrote", path)
