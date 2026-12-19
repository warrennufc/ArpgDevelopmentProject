"""Render Emberfall inspiration packs with a local open-source image model.

Usage:
    python tools/art/inspiration/render.py <pack_dir> [<pack_dir> ...]
    python tools/art/inspiration/render.py --all [--model sdxl] [--force]

Reads <pack_dir>/prompts.json (format in docs/art/inspiration/README.md), writes one
JPEG per prompt next to it (1024 px long side) and records model, seed and licence in
the "rendered" list. Skips prompts already rendered unless --force is given.
"""

import argparse
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[3]
PACKS = ROOT / "docs" / "art" / "inspiration"

MODELS = {
    "flux1-schnell": {
        "repo": "black-forest-labs/FLUX.1-schnell",
        "licence": "Apache-2.0 model; output owned by the studio",
        "steps": 4,
        "guidance": 0.0,
        "negative": False,
    },
    "sdxl": {
        "repo": "stabilityai/stable-diffusion-xl-base-1.0",
        "licence": "CreativeML OpenRAIL++-M model; output owned by the studio",
        "steps": 30,
        "guidance": 6.0,
        "negative": True,
    },
}


def load_pipeline(name):
    import torch
    from diffusers import AutoPipelineForText2Image

    spec = MODELS[name]
    pipe = AutoPipelineForText2Image.from_pretrained(spec["repo"], torch_dtype=torch.bfloat16)
    pipe.enable_model_cpu_offload()  # keeps peak VRAM inside 12 GB
    return pipe


def render_pack(pack_dir, model_arg, force, cache):
    meta_path = pack_dir / "prompts.json"
    meta = json.loads(meta_path.read_text(encoding="utf-8"))
    name = model_arg or meta.get("model", "flux1-schnell")
    spec = MODELS[name]
    done = {r["id"] for r in meta.get("rendered", [])}
    todo = [p for p in meta["prompts"] if force or p["id"] not in done]
    if not todo:
        print(f"{pack_dir.name}: already rendered")
        return
    if name not in cache:
        cache[name] = load_pipeline(name)
    pipe = cache[name]

    import torch

    width, height = meta.get("size", [1024, 1024])
    steps = spec["steps"] if model_arg else meta.get("steps", spec["steps"])
    rendered = [r for r in meta.get("rendered", []) if r["id"] not in {p["id"] for p in todo}]
    for prompt in todo:
        kwargs = {
            "prompt": prompt["text"],
            "width": width,
            "height": height,
            "num_inference_steps": steps,
            "guidance_scale": spec["guidance"],
            "generator": torch.Generator("cpu").manual_seed(prompt["seed"]),
        }
        if spec["negative"]:
            kwargs["negative_prompt"] = meta.get("negative", "")
        image = pipe(**kwargs).images[0]
        image.thumbnail((1024, 1024))
        out = pack_dir / f"{prompt['id']}.jpg"
        image.convert("RGB").save(out, quality=88)
        rendered.append({"id": prompt["id"], "model": name, "seed": prompt["seed"], "licence": spec["licence"]})
        print(f"{pack_dir.name}: wrote {out.name}")
    meta["rendered"] = sorted(rendered, key=lambda r: r["id"])
    meta_path.write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("packs", nargs="*", type=pathlib.Path)
    parser.add_argument("--all", action="store_true", help="render every pack under docs/art/inspiration")
    parser.add_argument("--model", choices=sorted(MODELS), help="override the pack's model")
    parser.add_argument("--force", action="store_true", help="re-render prompts that already have images")
    args = parser.parse_args()
    packs = sorted(p.parent for p in PACKS.glob("*/prompts.json")) if args.all else args.packs
    if not packs:
        parser.print_help()
        return 1
    cache = {}
    for pack in packs:
        render_pack(pack.resolve(), args.model, args.force, cache)
    return 0


if __name__ == "__main__":
    sys.exit(main())
