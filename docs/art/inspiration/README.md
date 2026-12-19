# Inspiration packs

Concept art and storyboard frames for the Art team, drawn daily by the Inspiration agent (see [docs/departments/inspiration.md](../../departments/inspiration.md)). Claude writes a prompt-style brief, then draws the image itself in code; no image service is used. Packs are reference only and never ship in the game.

## Folder per pack

```
docs/art/inspiration/2026-12-19-washed-ashore/
  notes.md                 the brief for each image, what it is for, art-direction checks
  01_washed_ashore.svg     the drawing (SVG or HTML canvas)
  01_washed_ashore.jpg     the render, made by render.cjs
```

## notes.md

```markdown
# <Subject>

For: <issue, story beat or department it serves>

## 01 <title>
Brief: <the image described as a prompt: subject, camera, light, palette, mood>
Checks: orange only on ember/fire; hostile green only on Sluagh eyes; reads at a glance.
```

## Drawing

- **SVG** for most frames: shapes with gradients, `feTurbulence` + `feDisplacementMap` for brushy edges, noise layers for fog and grain, radial gradients for the ember's warm light circle. See `2026-12-19-washed-ashore/` for a working example.
- **HTML canvas** when a frame needs many repeated strokes (rain, grass, particle VFX).
- **Blender or the three.js rig** (`docs/art/blender/`, `docs/art/rig/`) to pose and render our existing 3D models in a scene.

## Rendering

```
node tools/art/inspiration/render.cjs docs/art/inspiration/2026-12-19-washed-ashore
node tools/art/inspiration/render.cjs --all
```

Uses the pre-installed Chromium through Playwright. Each `.svg` or `.html` becomes a `.jpg` of the same name (the SVG's viewBox size, at most 1600 px wide).
