# The runner

`rogue.glb` is the **Rogue** from [KayKit: Adventurers Character Pack 1.0](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0)
by Kay Lousberg, **CC0** (public domain). The only change: its bones are renamed to the standard humanoid names (`ossature map`).

`anims.res` holds three in-place loops for it: `idle`, `walk` and `run`. Each has a meta `speed`: the metres a second it covers at playback 1.
`demo/walk.gd` plays a clip at the speed the character is going, so the feet do not slide.

## How they were made
- **run** is an anime run written as maths, not generated: `tools/make_run.gd` aims each limb segment in model space (arms swept straight back,
  a lean, high knees, a bounce while both feet are off the ground). It works on any rig with straight limbs at rest, and it takes the
  speed that plants the stance foot from the leg geometry. Constants at the top of the file change the look.
  `godot --headless --path . -s tools/make_run.gd -- demo/hero/rogue.glb demo/hero/anims.res`
  (A neural motion model was tried first and did not follow the poses: arms went overhead and the strides turned into leaps.)
- **walk** and **idle** come from a neural motion model (elan). `elan make stride_l@1.2:0.6 stride_r@2.4:0.6 ...` (strides are long on purpose:
  elan shrinks them for the Rogue's short legs), `elan plant`, `elan retarget`, then `tools/bake_hero.gd` cuts a loop between two frames where
  the pose repeats and takes the root's travel out:
  `godot --headless --path . -s tools/bake_hero.gd -- demo/hero/anims.res walk=walk.glb:51:85 idle=walk.glb:hold`
  (that call writes a new library: run `make_run.gd` after it).

The walk and idle clips come from NVIDIA's MotionBricks SOMA model, used under the NVIDIA Open Model Agreement. Check its terms before reusing them elsewhere.
Nothing in the add-on depends on any of this: the demo only needs the two files in this folder.
