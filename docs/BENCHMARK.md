# Benchmark

Status: MEASURED 2026-12-10, Radeon RX 6600, i7-2700K, Windows 10, Godot 4.7.2, 1080p window, vsync off. Median frame time of 240 frames.
Density mask and trails on.
One run each; two runs a few minutes apart differed by about 10%. Reproduce: `godot --path . -- --bench=out.json --shots=dir`.

## Quality levels (steppe)

| quality | radius | density | Forward+ eye | Forward+ high view | Compatibility eye | Compatibility high view | triangles (eye) |
|---|---|---|---|---|---|---|---|
| off | - | - | 1.35 ms | 1.44 ms | 0.71 ms | 0.85 ms | 0.7 M |
| low | 40 m | x0.30 | 2.38 ms | 1.87 ms | 1.67 ms | 1.3 ms | 0.9 M |
| medium | 65 m | x0.55 | 3.91 ms | 3.45 ms | 3.1 ms | 2.77 ms | 1.8 M |
| high | 90 m | x1.0 | 7.41 ms | 7.41 ms | 6.63 ms | 6.25 ms | 3.7 M |
| ultra | 130 m | x1.4 | 13.64 ms | 15.59 ms | 13.33 ms | 14.58 ms | 7.7 M |

The low and medium rows were measured with the 0.3.0 presets. Since 0.3.1 both are lighter (low: 35 m, x0.22; medium: 55 m, x0.45) and have not been re-measured on this card.

## Integrated GPU (0.3.1)

Status: MEASURED 2026-12-23, Intel Xe (TGL GT2), Linux, Godot 4.7.2, Compatibility, 720p, steppe, demo scene, one camera view, 4 interleaved rounds, on a busy laptop. GPU time per frame; with no grass the scene costs 3.9 ms.

| quality | 0.3.0 | 0.3.1 |
|---|---|---|
| low | 11.6 ms | 7.5 ms |
| medium | 23.6 ms | 14.4 ms |

High and ultra were not tuned. Forward+ was not measured on this GPU.

## Trails (steppe, high, eye view)

| | Forward+ | Compatibility |
|---|---|---|
| trails off | 7.14 ms | 6.26 ms |
| trails on | 7.41 ms | 6.73 ms |

## Grasses (quality high, eye view)

| grass | Forward+ | Compatibility | triangles |
|---|---|---|---|
| steppe | 7.41 ms | 6.67 ms | 3.7 M |
| feather_grass | 6.25 ms | 5.56 ms | 3.1 M |
| prairie | 5.56 ms | 4.83 ms | 2.5 M |
| meadow | 6.39 ms | 5.99 ms | 3.4 M |
| wildflowers | 5.7 ms | 5.26 ms | 3.1 M |
| lawn | 8.33 ms | 8.02 ms | 5.0 M |
| fescue_tussock | 5.0 ms | 4.76 ms | 2.8 M |
| rye | 6.06 ms | 5.34 ms | 2.8 M |
| reeds | 4.06 ms | 3.31 ms | 1.8 M |
| winter_stubble | 4.76 ms | 4.24 ms | 2.7 M |

## Notes
- "high view" is 25 m up, looking down 45 degrees (a strategy game camera).
- Compatibility renders the same scene brighter and more saturated than Forward+.
- Not measured: mobile, web.
