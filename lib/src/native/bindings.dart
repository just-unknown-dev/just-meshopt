// Bindings to just_meshopt's C layer (src/jm/jm.h), resolved through the code
// asset the build hook bundles (hook/build.dart, assetName 'just_meshopt').
// ignore_for_file: non_constant_identifier_names
@ffi.DefaultAsset('package:just_meshopt/just_meshopt')
library;

import 'dart:ffi' as ffi;

@ffi.Native<ffi.Int32 Function()>()
external int jm_version();

@ffi.Native<
  ffi.Int32 Function(
    ffi.Pointer<ffi.Uint32>,
    ffi.Uint32,
    ffi.Pointer<ffi.Float>,
    ffi.Uint32,
    ffi.Uint32,
    ffi.Pointer<ffi.Float>,
    ffi.Uint32,
    ffi.Pointer<ffi.Float>,
    ffi.Uint32,
    ffi.Pointer<ffi.Uint8>,
    ffi.Pointer<ffi.Float>,
    ffi.Pointer<ffi.Float>,
    ffi.Int32,
    ffi.Uint32,
    ffi.Pointer<ffi.Uint32>,
    ffi.Pointer<ffi.Uint32>,
    ffi.Pointer<ffi.Float>,
  )
>()
external int jm_simplify_lods(
  ffi.Pointer<ffi.Uint32> indices,
  int indexCount,
  ffi.Pointer<ffi.Float> positions,
  int vertexCount,
  int positionStride,
  ffi.Pointer<ffi.Float> attributes,
  int attributeStride,
  ffi.Pointer<ffi.Float> attributeWeights,
  int attributeCount,
  ffi.Pointer<ffi.Uint8> vertexLock,
  ffi.Pointer<ffi.Float> ratios,
  ffi.Pointer<ffi.Float> maxErrors,
  int levels,
  int options,
  ffi.Pointer<ffi.Uint32> outIndices,
  ffi.Pointer<ffi.Uint32> outCounts,
  ffi.Pointer<ffi.Float> outErrors,
);

@ffi.Native<
  ffi.Void Function(ffi.Pointer<ffi.Uint32>, ffi.Uint32, ffi.Pointer<ffi.Float>, ffi.Uint32, ffi.Uint32, ffi.Float)
>()
external void jm_optimize(
  ffi.Pointer<ffi.Uint32> indices,
  int indexCount,
  ffi.Pointer<ffi.Float> positions,
  int vertexCount,
  int positionStride,
  double overdrawThreshold,
);

@ffi.Native<ffi.Float Function(ffi.Pointer<ffi.Float>, ffi.Uint32, ffi.Uint32)>()
external double jm_scale(ffi.Pointer<ffi.Float> positions, int vertexCount, int positionStride);
