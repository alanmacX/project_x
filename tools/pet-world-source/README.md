# Offline asset inputs

All three inputs come from Poly Haven under CC0. They are bundled as build inputs, not fetched by the app.

| Local input | Source | Use |
| --- | --- | --- |
| `sand.jpg` | [Coast Sand 01](https://polyhaven.com/a/coast_sand_01), Rob Tuytel | Grayscale surface detail mixed into the authored sand and garden terrain |
| `paving.jpg` | [Pavement 01](https://polyhaven.com/a/pavement_01), Rob Tuytel | Fine wear and grain mixed into the greenhouse path |
| `coastal_boulder.npz` | [Boulder 01](https://polyhaven.com/a/boulder_01), Rico Cilliers | Reduced geometry, palette-adjusted and instanced three times on the distant shoreline |

To regenerate the reduced mesh, obtain the 1K glTF and its binary from the Boulder 01 download, then run `python3 tools/compact-pet-world-boulder.py /path/to/boulder_01_1k.gltf`. Run `python3 tools/build-pet-worlds.py` to regenerate the app assets using the checked-in reduced model and textures.
