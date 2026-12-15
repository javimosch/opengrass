# The runner

`rogue.glb` is the **Rogue** from [KayKit: Adventurers Character Pack 1.0](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0)
by Kay Lousberg, **CC0** (public domain). The only change: its bones are renamed to the standard humanoid names (`ossature map`).

`anims.res` holds three in-place loops for it: `idle`, `walk` and `run` (an anime run: leaning in, both arms swept back, feet kicking up).
Each has a meta `speed`: the metres a second it covers at playback 1. `demo/walk.gd` plays it at the speed the character is going,
so the feet do not slide.

## How they were made
The clips are not hand animated. They came from a neural motion model, so the runner is a stand-in for what an agent can make:
- `poses/run_l.pose` and `run_r.pose` (a pose is a few joint angles) were written for this. The walk used two stock stride poses.
- `elan make run_l.pose@3.0:0.6 run_r.pose@6.0:0.6 run_l.pose@9.0:0.6 run_r.pose@12.0:0.6 run_l.pose@15.0:0.6 run_r.pose@18.0:0.6 stand@19.0:0.8 -o run`
  (strides are long on purpose: elan shrinks them for the Rogue's short legs), then `elan plant run`, then `elan retarget run_p rogue.glb`.
- `tools/bake_hero.gd` cuts a loop between two frames where the pose repeats and takes the root's travel out:
  `godot --headless --path . -s tools/bake_hero.gd -- demo/hero/anims.res run=run.glb:34:69 walk=walk.glb:51:85 idle=walk.glb:hold`

The clips come from NVIDIA's MotionBricks SOMA model, used under the NVIDIA Open Model Agreement. Check its terms before reusing the clips elsewhere.
Nothing in the add-on depends on any of this: the demo only needs the two files in this folder.
