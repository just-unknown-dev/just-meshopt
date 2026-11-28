import 'dart:ffi' as ffi;
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'native/bindings.dart' as n;

/// The native library: whether it is in this build, and its version.
abstract final class MeshOpt {
  static bool _checked = false;
  static String? _reason;

  /// Null when the library is there, otherwise why it is not — most often
  /// that the app did not ask for it to be built.
  static String? check() {
    if (_checked) return _reason;
    _checked = true;
    try {
      n.jm_version();
    } on Object catch (error) {
      _reason =
          'the just_meshopt native library is not in this build. Add `build: '
          'true` under `hooks: user_defines: just_meshopt:` in the app\'s '
          'pubspec.yaml. ($error)';
    }
    return _reason;
  }

  /// Whether the library is there.
  static bool get isAvailable => check() == null;

  /// meshoptimizer's version, `major.minor`; null when it is not available.
  static String? get version {
    if (!isAvailable) return null;
    final v = n.jm_version();
    return '${v ~/ 1000}.${(v % 1000) ~/ 10}';
  }

  /// Builds LODs of [mesh], one for each of [ratios] (fractions of its
  /// triangles, falling: 0.5, 0.25, 0.1). Each level is simplified from the
  /// one before and stops short of its ratio where it would deform the mesh
  /// by more than its [maxErrors] (relative to the mesh's size; 1 when
  /// none). Each level's triangles are reordered for the GPU.
  ///
  /// [lockBorder] keeps open edges in place (a piece of a bigger mesh);
  /// [prune] lets small detached pieces go as levels get coarser (smaller
  /// than the level's error: give [maxErrors] with it, or a whole mesh may
  /// count as small);
  /// [sloppyFallback] makes a level the topology holds far above its target
  /// with the sloppy simplifier (which merges vertices freely: fine for
  /// a level seen a few pixels tall).
  ///
  /// Throws [StateError] without the library ([check] says why).
  static List<MeshLod> buildLods(
    MeshLodInput mesh, {
    required List<double> ratios,
    List<double>? maxErrors,
    bool lockBorder = false,
    bool prune = false,
    bool sloppyFallback = true,
    bool regularize = false,
  }) {
    final reason = check();
    if (reason != null) throw StateError(reason);
    if (ratios.isEmpty) return const [];
    if (maxErrors != null && maxErrors.length != ratios.length) {
      throw ArgumentError.value(maxErrors, 'maxErrors', 'one for each ratio');
    }
    mesh._check();
    final levels = ratios.length;
    final indexCount = mesh.indices.length;
    final vertexCount = mesh.vertexCount;
    return using((arena) {
      final indices = _copyU32(mesh.indices, arena);
      final positions = _copyF32(mesh.positions, arena);
      final attributes = mesh.attributes == null ? ffi.nullptr.cast<ffi.Float>() : _copyF32(mesh.attributes!, arena);
      final weights = mesh.attributeWeights == null
          ? ffi.nullptr.cast<ffi.Float>()
          : _copyF32(mesh.attributeWeights!, arena);
      final lock = mesh.vertexLock == null ? ffi.nullptr.cast<ffi.Uint8>() : _copyU8(mesh.vertexLock!, arena);
      final r = _copyF32(Float32List.fromList(ratios), arena);
      final e = maxErrors == null ? ffi.nullptr.cast<ffi.Float>() : _copyF32(Float32List.fromList(maxErrors), arena);
      final out = arena<ffi.Uint32>(levels * indexCount);
      final counts = arena<ffi.Uint32>(levels);
      final errors = arena<ffi.Float>(levels);
      final options = (lockBorder ? 1 : 0) | (prune ? 2 : 0) | (sloppyFallback ? 4 : 0) | (regularize ? 8 : 0);
      final ok = n.jm_simplify_lods(
        indices,
        indexCount,
        positions,
        vertexCount,
        mesh.positionStride,
        attributes,
        mesh.attributeStride,
        weights,
        mesh.attributeWeights?.length ?? 0,
        lock,
        r,
        e,
        levels,
        options,
        out,
        counts,
        errors,
      );
      if (ok == 0) throw ArgumentError('just_meshopt could not simplify this mesh (its arrays do not agree).');
      final outView = out.asTypedList(levels * indexCount);
      return [
        for (var i = 0; i < levels; i++)
          MeshLod(
            Uint32List.fromList(Uint32List.sublistView(outView, i * indexCount, i * indexCount + counts[i])),
            errors[i],
          ),
      ];
    });
  }

  /// [indices] reordered (a copy) for the GPU's vertex cache, then for less
  /// overdraw, letting the cache get [overdrawThreshold] times worse at most.
  static Uint32List optimize(
    Uint32List indices,
    Float32List positions, {
    int positionStride = 3,
    double overdrawThreshold = 1.05,
  }) {
    final reason = check();
    if (reason != null) throw StateError(reason);
    return using((arena) {
      final i = _copyU32(indices, arena);
      final p = _copyF32(positions, arena);
      n.jm_optimize(i, indices.length, p, positions.length ~/ positionStride, positionStride, overdrawThreshold);
      return Uint32List.fromList(i.asTypedList(indices.length));
    });
  }

  /// The size [positions] span, which relative errors are measured by.
  static double scaleOf(Float32List positions, {int positionStride = 3}) {
    final reason = check();
    if (reason != null) throw StateError(reason);
    return using((arena) {
      final p = _copyF32(positions, arena);
      return n.jm_scale(p, positions.length ~/ positionStride, positionStride);
    });
  }

  static ffi.Pointer<ffi.Float> _copyF32(Float32List data, Arena arena) {
    final p = arena<ffi.Float>(data.isEmpty ? 1 : data.length);
    p.asTypedList(data.length).setAll(0, data);
    return p;
  }

  static ffi.Pointer<ffi.Uint32> _copyU32(Uint32List data, Arena arena) {
    final p = arena<ffi.Uint32>(data.isEmpty ? 1 : data.length);
    p.asTypedList(data.length).setAll(0, data);
    return p;
  }

  static ffi.Pointer<ffi.Uint8> _copyU8(Uint8List data, Arena arena) {
    final p = arena<ffi.Uint8>(data.isEmpty ? 1 : data.length);
    p.asTypedList(data.length).setAll(0, data);
    return p;
  }
}

/// A triangle mesh to build LODs of: plain data, so it can go to another
/// isolate.
class MeshLodInput {
  MeshLodInput({
    required this.positions,
    required this.indices,
    this.positionStride = 3,
    this.attributes,
    this.attributeStride = 0,
    this.attributeWeights,
    this.vertexLock,
  });

  /// xyz of each vertex, [positionStride] floats apart.
  final Float32List positions;
  final int positionStride;

  /// Triangles: three indices each, into the vertices.
  final Uint32List indices;

  /// Values that should hold across the mesh as it gets coarser (normals,
  /// texture coordinates, skin weights): [attributeWeights] floats per
  /// vertex, [attributeStride] floats apart, each weighed by its weight
  /// against the others and against position. At most 32.
  final Float32List? attributes;
  final int attributeStride;
  final Float32List? attributeWeights;

  /// A byte a vertex: [lock] keeps it where it is (a seam with another
  /// mesh), [priority] makes it likelier to stay.
  final Uint8List? vertexLock;

  static const int lock = 1;
  static const int priority = 4;

  int get vertexCount => positions.length ~/ positionStride;

  void _check() {
    if (positionStride < 3 || positions.length % positionStride != 0) {
      throw ArgumentError('positions: $positionStride floats a vertex, at least 3');
    }
    if (indices.length % 3 != 0) throw ArgumentError('indices: three a triangle');
    final n = vertexCount;
    for (final i in indices) {
      if (i >= n) throw RangeError.range(i, 0, n - 1, 'indices');
    }
    final a = attributes;
    if (a != null) {
      final w = attributeWeights;
      if (w == null || w.isEmpty || w.length > 32) throw ArgumentError('attributeWeights: 1 to 32, one an attribute');
      if (attributeStride < w.length || a.length < (n - 1) * attributeStride + w.length) {
        throw ArgumentError('attributes: $attributeStride floats a vertex for $n vertices');
      }
    }
    final l = vertexLock;
    if (l != null && l.length != n) throw ArgumentError('vertexLock: one a vertex');
  }
}

/// One LOD of a mesh: its triangles (indices into the original vertices)
/// and how far it is off the original, relative to the mesh's size.
class MeshLod {
  MeshLod(this.indices, this.error);

  final Uint32List indices;
  final double error;

  int get triangles => indices.length ~/ 3;
}
