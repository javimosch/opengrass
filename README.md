# OpenGrass

Free (MIT) interactive 3D grass for Godot 4, from the makers of [Open Ground](https://openground.intrane.fr/).

![M0 demo, Compatibility renderer](docs/m0.png)

**Status: M0 spike.** The API will change.

## Use

Copy `addons/open_grass/` into your project, enable the plugin, add an **OpenGrass3D** node. Add an **OpenGrassBody3D** under anything that
should part the grass. For hills, give it a heightmap (red channel), the world rectangle it covers and a height scale.

## What M0 does

- Blades that follow the camera in world-snapped tiles, thinned with distance (blades widen as they thin)
- Wind with rolling gusts and bands of light and shade, tussocks, dry patches
- Arching blades, seed-head stalks, sun shining through blades
- Up to 16 bodies parting the grass
- Heightmap terrain
- A plain shader, no compute: rendered so far on Godot 4.7.2, Compatibility renderer, Linux

Demo: open the project and run it. WASD / QE to fly, right mouse to look, Shift for speed.
