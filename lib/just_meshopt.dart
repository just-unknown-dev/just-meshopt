/// meshoptimizer v1.3 for Dart: chains of LODs of a triangle mesh, each
/// level indexing the original vertices (so a skinned mesh keeps its
/// skeleton, weights and morphs at every level), and index buffers
/// reordered for the GPU's vertex cache and for less overdraw.
///
/// ```dart
/// final lods = MeshOpt.buildLods(
///   MeshLodInput(positions: positions, indices: indices),
///   ratios: const [0.5, 0.25, 0.1],
/// );
/// for (final level in lods) print('${level.triangles} triangles, ${level.error}');
/// ```
library;

export 'src/meshopt.dart';
