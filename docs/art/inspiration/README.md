# Inspiration packs

AI-generated concept art for the Art team, made daily by the Inspiration agent (see [docs/departments/inspiration.md](../../departments/inspiration.md)). Packs are reference only: Art repaints them, feeds the clean ones to TRELLIS for 3D bases, and nothing here ships in the game.

## Folder per pack

```
docs/art/inspiration/2026-12-20-sluagh-wretch/
  prompts.json   what to render (below)
  notes.md       what it is for, which issue or brief it serves, how it follows the art direction
  01_front.jpg   rendered images, named after each prompt's id (added when rendered)
```

## prompts.json

```json
{
  "subject": "Sluagh wretch",
  "for": "TRELLIS base for the Act 1 swarm enemy (dept:art issue #n)",
  "model": "flux1-schnell",
  "size": [1024, 1024],
  "steps": 4,
  "negative": "text, watermark, signature, frame, photo, photorealistic, blurry, cropped, extra limbs, orange, red",
  "prompts": [
    {"id": "01_front", "seed": 1001, "use": "trellis",
     "text": "full body concept art of a gaunt drowned ghoul, upright rest pose, ... stylised painterly game art, front view, plain light grey background, flat even lighting, no shadow"},
    {"id": "05_mood", "seed": 1005, "use": "mood",
     "text": "a pack of gaunt drowned ghouls crawling out of grey surf at dusk, seen from high above at an angle, ..."}
  ],
  "rendered": [
    {"id": "01_front", "model": "flux1-schnell", "seed": 1001, "licence": "Apache-2.0 model; output owned by the studio"}
  ]
}
```

`use` is `trellis` (a clean sheet meant for 3D generation) or `mood` (a scene or lighting reference). `rendered` is filled in by the render script.

## House rules for `trellis` sheets

These make TRELLIS output clean and riggable: one subject, centred, whole subject in frame, plain light-grey background, flat even light, no cast shadow, no text. Front view for creatures and characters, front three-quarter for props. Creatures and characters stand in a rest pose (upright, arms 30-45 degrees down, legs apart, hands open) because the auto-rig needs an upright body. Colours from the art bible; hostile green only on Sluagh eyes; no orange or red.

## Rendering

On M's PC (Windows, RTX 3080 Ti, 12 GB), in the same Python environment as the TRELLIS install:

```
pip install diffusers transformers accelerate sentencepiece pillow
python tools/art/inspiration/render.py docs/art/inspiration/2026-12-20-sluagh-wretch
python tools/art/inspiration/render.py --all          # every pack not yet rendered
```

FLUX.1 schnell is the default (Apache 2.0, 4 steps, fits 12 GB with CPU offload); pass `--model sdxl` for SDXL. The script writes JPEGs next to `prompts.json` and fills in `rendered`. Commit the result on the open inspiration PR's branch.
