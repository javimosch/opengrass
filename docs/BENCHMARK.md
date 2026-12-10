# Benchmark

Status: MEASURED 2026-12-10, Radeon RX 6600, i7-2700K, Windows 10, Godot 4.7.2, 1080p window, vsync off. Median frame time of 240 frames.
One run each; two runs a few minutes apart differed by about 10%. Reproduce: `godot --path . -- --bench=out.json --shots=dir`.

## Quality levels (steppe)

| quality | radius | density | Forward+ eye | Forward+ high view | Compatibility eye | Compatibility high view | triangles (eye) |
|---|---|---|---|---|---|---|---|
| off | - | - | 1.35 ms | 1.52 ms | 0.82 ms | 1.0 ms | 0.7 M |
| low | 40 m | x0.30 | 2.38 ms | 1.85 ms | 1.76 ms | 1.39 ms | 0.9 M |
| medium | 65 m | x0.55 | 4.01 ms | 3.33 ms | 3.33 ms | 2.78 ms | 1.8 M |
| high | 90 m | x1.0 | 7.41 ms | 6.94 ms | 6.53 ms | 6.06 ms | 3.7 M |
| ultra | 130 m | x1.4 | 13.33 ms | 14.81 ms | 12.96 ms | 13.89 ms | 7.7 M |

## Grasses (quality high, eye view)

| grass | Forward+ | Compatibility | triangles |
|---|---|---|---|
| steppe | 7.14 ms | 6.26 ms | 3.7 M |
| feather_grass | 6.25 ms | 5.49 ms | 3.1 M |
| prairie | 5.56 ms | 4.76 ms | 2.5 M |
| meadow | 6.25 ms | 5.56 ms | 3.4 M |
| wildflowers | 5.56 ms | 5.0 ms | 3.1 M |
| lawn | 7.58 ms | 7.41 ms | 5.0 M |
| fescue_tussock | 5.0 ms | 4.48 ms | 2.8 M |
| rye | 5.66 ms | 5.0 ms | 2.8 M |
| reeds | 3.96 ms | 3.21 ms | 1.8 M |
| winter_stubble | 4.55 ms | 4.09 ms | 2.7 M |

## Notes
- "high view" is 25 m up, looking down 45 degrees (a strategy game camera).
- Compatibility renders the same scene brighter and more saturated than Forward+.
- Not measured: integrated GPUs, mobile, web.
