# Horizon culling

Status: MEASURED 2026-12-15, Intel Xe iGPU (TGL GT2), Mesa, Godot 4.7.2, Compatibility renderer, 1280x720 window. One run per mode, 60 samples
after a 130-frame warmup; runs vary by about 10%. Not measured: a discrete GPU (the RX 6600 of BENCHMARK.md), Forward+, other engines.

Grass hidden behind hills of the heightmap is not drawn. Same idea as Grassworks' horizon culling, built for what Godot allows.

## What it does

- `OpenGrassHorizon` (`open_grass_horizon.gd`, plain arrays, no Godot scene types) holds a table: for 128 directions round the camera and
  48 distance bins, the steepest slope `(height - camera height) / distance` of the ground up to that distance. It is built from the heightmap
  in slices of 16 directions per frame, from the camera's position, and rebuilt after 1.5 m of walking. A new table replaces the old one only when complete.
- `hides(square, top)` says whether a world square (x, z) whose tallest blade reaches `top` is entirely under the horizon of the ground nearer to the camera.
  It looks at every direction the square covers, plus one bin each side.
- `OpenGrass3D` tests each tile with it and sets `visible = false`. `culled_tile_count()` says how many. `blade_count()` skips them.
- It errs toward drawing: a slope margin (0.03), 3 m of slack for a camera that has moved since the table was built (a table is not trusted beyond that),
  a tile's top taken as its highest heightmap pixel plus 1.5 m round it plus 3 blade heights, and a tile drawn until its top is known.

## What it measured

Demo terrain with `--relief=40` (metres of height over the noise; the demo's own is 9), `high` quality steppe, eye view:

| mode | frame ms | GPU ms | triangles | tiles hidden |
|---|---|---|---|---|
| off | 31.5 | 30.0 | 3.90 M | 0 of 481 |
| tiles | 28.3 | 27.4 | 3.31 M | 221 of 481 |
| tiles + blades | 33.3 | 31.3 | 3.32 M | 221 of 481 |

Tiles hidden by relief (headless count, 4 camera spots, `high` quality):

| relief | eye view (3.5 m up) | strategy view (25 m up) |
|---|---|---|
| 9 m | 0 | 0 |
| 20 m | 5 to 62 | 0 |
| 40 m | 93 to 221 | 0 |
| 80 m | 175 to 300 | 31 to 70 |

- Flat or gently rolling ground gains nothing. A camera high above the ground sees almost nothing culled.
- Hidden tiles are mostly far ones, which are already thinned by LOD, so triangles fall less (15%) than tiles hidden (46%).

## The per-blade shader test does not pay in Godot

`blade_horizon_culling` (off by default, experimental) collapses a blade in `grass.gdshader` when its tip is under the horizon. A MultiMesh cannot skip an
instance on the GPU, so every blade still costs its vertex work: the triangle count did not fall and the frame got 6% slower than no culling at all,
18% slower than tile culling. Do not turn it on. It is kept as a reference for an engine that can skip instances on the GPU.

## For a game that is not tile-based, or another engine

- The saving is a blade that is never submitted. Collapsing it in a shader does not do that. Do the test where the instance data is built or compacted:
  on the CPU when the instance buffer is filled (machin's `DrawMeshInstanced` takes a CPU-built matrix array), or in a compute pass with an indirect draw.
- Testing every blade on the CPU every frame is too much (the demo has 1.7 M). Chunk the field anyway: classify each chunk as fully hidden, fully visible,
  or straddling the horizon, and run the per-blade test only on the straddling ones. Untested: how many chunks straddle in a real scene.
- Portable parts: the table build (`build`) and the test (`hides`) are arithmetic on arrays. The shader in `grass.gdshader` (search `use_horizon`) shows the per-blade test.
- The horizon only knows the ground. Buildings and props do not hide grass. Grassworks tried full occlusion and dropped it for the same reason.

## For agents integrating OpenGrass

- Give a correct `heightmap`, `terrain_rect`, `height_scale`. No heightmap, no culling.
- Editing the heightmap texture's pixels at run time is not noticed. Re-assign `heightmap` to rebuild the table and the tile tops.
- Visibility is per node, not per camera: a second camera or SubViewport looking at the same grass sees culled tiles missing.
- Check the culling is doing something with `culled_tile_count()`. 0 on your terrain means the hills are too gentle for the camera height.
- Tests: `godot --headless --path . -s tests/test_horizon.gd` (the table and the test), `tests/test_horizon_node.gd` (the node, with a wall of ground).
  Run `godot --headless --path . --import` once first, so `class_name`s are registered.
- Benchmark: `godot --path . -- --bench=out.json --only=horizon --warmup=130 --samples=60 --relief=40` (a short run: the full one is minutes and hot on a laptop).
