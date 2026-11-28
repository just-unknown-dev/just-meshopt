import 'dart:math' as math;
import 'dart:typed_data';

import 'package:just_meshopt/just_meshopt.dart';
import 'package:test/test.dart';

/// A UV sphere of radius 1: [rings] × [segments] quads, with normals as
/// attributes (3 floats after each position: stride 6).
MeshLodInput sphere(int rings, int segments) {
  final p = <double>[];
  for (var r = 0; r <= rings; r++) {
    final v = r / rings * math.pi;
    for (var s = 0; s <= segments; s++) {
      final u = s / segments * 2 * math.pi;
      final x = math.sin(v) * math.cos(u), y = math.cos(v), z = math.sin(v) * math.sin(u);
      p.addAll([x, y, z, x, y, z]);
    }
  }
  final i = <int>[];
  for (var r = 0; r < rings; r++) {
    for (var s = 0; s < segments; s++) {
      final a = r * (segments + 1) + s, b = a + segments + 1;
      i.addAll([a, b, a + 1, a + 1, b, b + 1]);
    }
  }
  final data = Float32List.fromList(p);
  return MeshLodInput(
    positions: data,
    positionStride: 6,
    indices: Uint32List.fromList(i),
    attributes: Float32List.sublistView(data, 3),
    attributeStride: 6,
    attributeWeights: Float32List.fromList([0.5, 0.5, 0.5]),
  );
}

void main() {
  test('the library is there', () {
    expect(MeshOpt.check(), isNull);
    expect(MeshOpt.version, '1.3');
  });

  test('a chain of LODs falls by its ratios, close to the shape', () {
    final mesh = sphere(64, 128);
    final original = mesh.indices.length ~/ 3;
    final lods = MeshOpt.buildLods(mesh, ratios: const [0.5, 0.25, 0.1, 0.03]);
    expect(lods, hasLength(4));
    var last = original;
    for (final (i, lod) in lods.indexed) {
      expect(lod.triangles, lessThan(last), reason: 'level $i is smaller');
      last = lod.triangles;
      for (final v in lod.indices) {
        expect(v, lessThan(mesh.vertexCount));
      }
    }
    expect(lods[0].triangles, closeTo(original * 0.5, original * 0.05));
    expect(lods[3].triangles, lessThan(original * 0.06));
    expect(lods[0].error, lessThan(0.01), reason: 'half the triangles of a fine sphere is still round');
    expect(lods[3].error, greaterThanOrEqualTo(lods[0].error));
  });

  test('an error limit holds a level above its ratio', () {
    final mesh = sphere(16, 32);
    final free = MeshOpt.buildLods(mesh, ratios: const [0.05], sloppyFallback: false);
    final held = MeshOpt.buildLods(mesh, ratios: const [0.05], maxErrors: const [0.001], sloppyFallback: false);
    expect(held.single.triangles, greaterThan(free.single.triangles));
    expect(held.single.error, lessThanOrEqualTo(0.0011));
  });

  test('locked vertices stay in every level', () {
    final mesh = sphere(24, 48);
    final lock = Uint8List(mesh.vertexCount);
    // the equator stays (a seam with another mesh, say)
    for (var s = 0; s <= 48; s++) {
      lock[12 * 49 + s] = MeshLodInput.lock;
    }
    final locked = MeshLodInput(
      positions: mesh.positions,
      positionStride: 6,
      indices: mesh.indices,
      vertexLock: lock,
    );
    final lods = MeshOpt.buildLods(locked, ratios: const [0.3], sloppyFallback: false);
    final used = lods.single.indices.toSet();
    for (var s = 0; s < 48; s++) {
      expect(used, contains(12 * 49 + s), reason: 'equator vertex $s');
    }
  });

  test('optimize keeps the triangles, reordered', () {
    final mesh = sphere(8, 16);
    final out = MeshOpt.optimize(mesh.indices, mesh.positions, positionStride: 6);
    expect(out.length, mesh.indices.length);
    Set<String> tris(Uint32List i) => {
      for (var t = 0; t < i.length; t += 3) ([i[t], i[t + 1], i[t + 2]]..sort()).join(','),
    };
    expect(tris(out), tris(mesh.indices));
    expect(MeshOpt.scaleOf(mesh.positions, positionStride: 6), closeTo(2, 0.01));
  });
}
