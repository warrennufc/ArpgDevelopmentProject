# Performance checks

- `first_draw_check.gd`: fails when something in a fight is built by the renderer the first time it is seen (#422). Needs a screen, or `xvfb-run` in front: `godot --path . --rendering-driver vulkan --resolution 320x180 -s tools/perf/first_draw_check.gd`. Add `-- --zone=act1/drowned_strand` for a zone, `-- --without` to see what the warm-up saves. Headless it can't count and exits with 2, so CI doesn't run it yet.
