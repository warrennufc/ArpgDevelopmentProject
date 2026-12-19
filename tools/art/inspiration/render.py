"""Render Emberfall inspiration packs with the Gemini image API or a local model.

Usage:
    python tools/art/inspiration/render.py <pack_dir> [<pack_dir> ...]
    python tools/art/inspiration/render.py --all [--model gemini|flux1-schnell|sdxl] [--force]

With GEMINI_API_KEY set (cloud sessions), the default model is "gemini" and images are
made in the cloud through generativelanguage.googleapis.com; GEMINI_IMAGE_MODEL picks the
Gemini model (default gemini-2.5-flash-image). Without a key, the pack's own local model
(FLUX.1 schnell or SDXL) runs on a GPU.

Reads <pack_dir>/prompts.json (format in docs/art/inspiration/README.md), writes one
JPEG per prompt next to it (1024 px long side) and records model, seed and licence in
the "rendered" list. Skips prompts already rendered unless --force is given.
"""

import argparse
import base64
import io
import json
import os
import pathlib
import ssl
import sys
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[3]
PACKS = ROOT / "docs" / "art" / "inspiration"

GEMINI_URL = "https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent"

MODELS = {
    "gemini": {
        "repo": None,
        "licence": "Gemini API output; see Google's Gemini API terms",
        "steps": 0,
        "guidance": 0.0,
        "negative": False,
    },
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


class GeminiPipeline:
    """Minimal stand-in for a diffusers pipeline that calls the Gemini image API."""

    def __init__(self):
        self.key = os.environ["GEMINI_API_KEY"]
        self.model = os.environ.get("GEMINI_IMAGE_MODEL", "gemini-2.5-flash-image")
        cafile = os.environ.get("SSL_CERT_FILE") or os.environ.get("REQUESTS_CA_BUNDLE")
        self.ctx = ssl.create_default_context(cafile=cafile)

    def __call__(self, prompt, negative_prompt="", width=1024, height=1024, **_):
        from PIL import Image

        text = prompt
        if negative_prompt:
            text += f". Avoid: {negative_prompt}"
        ratio = "1:1" if width == height else ("16:9" if width > height else "9:16")
        body = {
            "contents": [{"parts": [{"text": text}]}],
            "generationConfig": {"responseModalities": ["IMAGE"], "imageConfig": {"aspectRatio": ratio}},
        }
        req = urllib.request.Request(
            GEMINI_URL.format(model=self.model),
            data=json.dumps(body).encode(),
            headers={"Content-Type": "application/json", "x-goog-api-key": self.key},
        )
        with urllib.request.urlopen(req, context=self.ctx, timeout=180) as resp:
            data = json.loads(resp.read())
        for cand in data.get("candidates", []):
            for part in cand.get("content", {}).get("parts", []):
                blob = part.get("inlineData") or part.get("inline_data")
                if blob:
                    image = Image.open(io.BytesIO(base64.b64decode(blob["data"])))
                    return type("Result", (), {"images": [image]})
        raise RuntimeError(f"Gemini returned no image: {json.dumps(data)[:500]}")


def load_pipeline(name):
    if name == "gemini":
        return GeminiPipeline()
    import torch
    from diffusers import AutoPipelineForText2Image

    spec = MODELS[name]
    pipe = AutoPipelineForText2Image.from_pretrained(spec["repo"], torch_dtype=torch.bfloat16)
    pipe.enable_model_cpu_offload()  # keeps peak VRAM inside 12 GB
    return pipe


def render_pack(pack_dir, model_arg, force, cache):
    meta_path = pack_dir / "prompts.json"
    meta = json.loads(meta_path.read_text(encoding="utf-8"))
    default = "gemini" if os.environ.get("GEMINI_API_KEY") else meta.get("model", "flux1-schnell")
    name = model_arg or default
    spec = MODELS[name]
    done = {r["id"] for r in meta.get("rendered", [])}
    todo = [p for p in meta["prompts"] if force or p["id"] not in done]
    if not todo:
        print(f"{pack_dir.name}: already rendered")
        return
    if name not in cache:
        cache[name] = load_pipeline(name)
    pipe = cache[name]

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
        }
        if name != "gemini":
            import torch

            kwargs["generator"] = torch.Generator("cpu").manual_seed(prompt["seed"])
        if spec["negative"] or name == "gemini":
            kwargs["negative_prompt"] = meta.get("negative", "")
        image = pipe(**kwargs).images[0]
        image.thumbnail((1024, 1024))
        out = pack_dir / f"{prompt['id']}.jpg"
        image.convert("RGB").save(out, quality=88)
        rendered.append({"id": prompt["id"], "model": name, "seed": None if name == "gemini" else prompt["seed"], "licence": spec["licence"]})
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
