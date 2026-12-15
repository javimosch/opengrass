# Notes for coding agents

OpenGrass is a Godot 4 grass add-on (`addons/open_grass/`). Only the add-on goes into the asset library ZIP (see `.gitattributes`).

- **Integrating OpenGrass, or touching horizon culling** (hiding grass behind hills): read [docs/HORIZON.md](docs/HORIZON.md) first. It has what was measured,
  what does not pay (the per-blade shader test), the limits (heightmap only, per node not per camera), and how to port the idea to a game that is not tile-based.
- **Benchmarks:** [docs/BENCHMARK.md](docs/BENCHMARK.md). Run short ones (`--only`, `--warmup`, `--samples`): the full run is minutes and hot on a laptop.
- **The runner demo** (`demo/walk.tscn`, `demo/walk.gd`): a character controller over the main demo. Its character and clips are in `demo/hero/` (see its README for where they came from and how to rebake).
- **Tests:** run `godot --headless --path . --import` once, then `godot --headless --path . -s tests/<name>.gd` for each file in `tests/`.
