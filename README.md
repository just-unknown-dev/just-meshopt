# just_meshopt

[meshoptimizer](https://github.com/zeux/meshoptimizer) 1.3 (MIT, © Arseny Kapoulkine) for Dart, compiled from source by a native build hook: chains of LODs of a triangle mesh in one call, and index buffers reordered for the GPU.

Every level indexes the mesh's original vertices — only the triangles change — so a skinned mesh keeps its skeleton, skin weights, morph targets and clips at every level, and a renderer can draw a level from the same vertex buffer with another index buffer.

```dart
final lods = MeshOpt.buildLods(
  MeshLodInput(positions: positions, indices: indices),
  ratios: const [0.5, 0.25, 0.1],          // of the original triangles
  maxErrors: const [0.005, 0.02, 0.08],    // and no further than this off
);
for (final level in lods) {
  print('${level.triangles} triangles, ${(level.error * 100).toStringAsFixed(2)}% off');
}
```

- `MeshOpt.buildLods`: each level simplified from the one before (quicker, and the levels nest), stopping short of its ratio where it would deform the mesh by more than its error limit (relative to the mesh's size). Attributes (normals, texture coordinates, skin weights) weigh in on what goes first; locked vertices (a seam with another mesh) stay; open edges can be locked; small detached pieces can be pruned; a level the topology holds far above its target can fall back to the sloppy simplifier. Each level's triangles are reordered for the vertex cache and for less overdraw.
- `MeshOpt.optimize`: an index buffer reordered the same way.
- `MeshOpt.scaleOf`: the size relative errors are measured by.

`MeshLodInput` is plain data: build LODs in `Isolate.run`.

## Building

Nothing is compiled unless the app asks for it:

```yaml
hooks:
  user_defines:
    just_meshopt:
      build: true
```

Without it `MeshOpt.isAvailable` is false and `MeshOpt.check()` says why. It builds wherever Dart's native assets do: Windows, macOS, Linux, Android and iOS.

## Licence

BSD 3-clause. meshoptimizer is MIT-licensed: `src/meshoptimizer/LICENSE.md`.
