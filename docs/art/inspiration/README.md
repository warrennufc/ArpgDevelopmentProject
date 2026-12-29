# Inspiration packs

Concept art and storyboard frames for the Art team, drawn daily by the Inspiration agent (see [docs/departments/inspiration.md](../../departments/inspiration.md)). Claude writes a prompt-style brief, then draws the image itself in code; no image service is used. Packs are reference only and never ship in the game. They are standalone illustrations, deliberately kept apart from the game: free camera angles, no isometric game view, no HUD, no Godot or game-pipeline renders. Briefs draw on the [reference library](reference/README.md) of real Ireland 1300-1600.

## Folder per pack

```
docs/art/inspiration/2026-12-19-drowned-strand-dunes/
  notes.md                 the brief for each image, what it is for, art-direction checks
  01_strand_in_rain.svg     the drawing (SVG or HTML canvas)
  01_strand_in_rain.jpg     the render, made by render.cjs
```

## notes.md

```markdown
# <Subject>

For: <issue, story beat or department it serves>

## 01 <title>
Brief: <the image described as a prompt: subject, angle, light, palette, mood, period phrasing from the reference library>
References: <reference-library terms and source links used>
Checks: orange only on ember/fire; hostile green only on Sluagh eyes; reads at a glance.
```

## Making the images

- **Blender + Cycles (default, lifelike)**: `pip install bpy`, write a scene script in the pack (see `2026-12-19-irish-beach-rain/02_beach_photoreal.py`: ocean modifier for real waves, displaced terrain, instanced reeds, volumetric mist, overcast world), render 1600x900 at about 40 samples with denoising (about 2-3 minutes on 4 CPU cores), then `python tools/art/inspiration/blender/post.py in.png out.jpg` for rain, grade and grain. Gotcha: a volume box needs a Transparent BSDF on its surface or it renders black; keep fog in a box, not the world, or the sky goes black.

- **SVG** for most frames: shapes with gradients, `feTurbulence` + `feDisplacementMap` for brushy edges, noise layers for fog and grain, radial gradients for the ember's warm light circle. See `2026-12-19-drowned-strand-dunes/` for a working example (HTML canvas).
- **HTML canvas** when a frame needs many repeated strokes (rain, grass, particle VFX).

## Rendering

```
node tools/art/inspiration/render.cjs docs/art/inspiration/2026-12-19-drowned-strand-dunes
node tools/art/inspiration/render.cjs --all
```

Uses the pre-installed Chromium through Playwright. Each `.svg` or `.html` becomes a `.jpg` of the same name (the SVG's viewBox size, at most 1600 px wide).

## Packs with open picture flaws

Eleven packs drawn between 19 and 21 December 2026 carry a PLACEHOLDER line at the top of their `notes.md`. Their research and briefs passed review, but parts of the pictures did not reach the photoreal bar, and they were kept as reference instead of being redrawn. Issue #349 lists the open flaws for each pack.
