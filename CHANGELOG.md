## 0.1.0

### Added

* meshoptimizer 1.3 (MIT, in `src/meshoptimizer/`) compiled from source by the build hook, with a C layer of our own (`src/jm/`): nothing is built unless the app sets `build: true` under `hooks: user_defines: just_meshopt:`.
* `MeshOpt.buildLods`: a chain of LODs of a triangle mesh in one call, every level indexing the original vertices; ratios and error limits per level, attribute weights, locked vertices, locked borders, pruning, a sloppy fallback; each level reordered for the vertex cache and overdraw.
* `MeshOpt.optimize` and `MeshOpt.scaleOf`.
