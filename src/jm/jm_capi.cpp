// just_meshopt's C layer (jm.h) over meshoptimizer (src/meshoptimizer/).
#ifndef JM_BUILD
#define JM_BUILD
#endif
#include "jm.h"

#include <meshoptimizer.h>

#include <algorithm>
#include <vector>

extern "C" {

JM_API int32_t jm_version(void) { return MESHOPTIMIZER_VERSION; }

JM_API int32_t jm_simplify_lods(const uint32_t* indices, uint32_t index_count, const float* positions,
                                uint32_t vertex_count, uint32_t position_stride, const float* attributes,
                                uint32_t attribute_stride, const float* attribute_weights, uint32_t attribute_count,
                                const uint8_t* vertex_lock, const float* ratios, const float* max_errors,
                                int32_t levels, uint32_t options, uint32_t* out_indices, uint32_t* out_counts,
                                float* out_errors) {
  if (!indices || !positions || !ratios || !out_indices || !out_counts || levels <= 0 || index_count % 3 != 0 ||
      position_stride < 3 || (attributes && (attribute_count == 0 || attribute_count > 32 || !attribute_weights)))
    return 0;
  const size_t stride = (size_t)position_stride * sizeof(float);
  unsigned int simplifyOptions = 0;
  if (options & JM_LOCK_BORDER) simplifyOptions |= meshopt_SimplifyLockBorder;
  if (options & JM_PRUNE) simplifyOptions |= meshopt_SimplifyPrune;
  if (options & JM_REGULARIZE) simplifyOptions |= meshopt_SimplifyRegularizeLight;

  // Each level from the one before: quicker, and the levels nest.
  std::vector<uint32_t> source(indices, indices + index_count);
  std::vector<uint32_t> scratch(index_count);
  float totalError = 0;
  for (int32_t level = 0; level < levels; ++level) {
    uint32_t* out = out_indices + (size_t)level * index_count;
    const size_t target = ((size_t)(index_count * ratios[level]) / 3) * 3;
    const float limit = max_errors ? max_errors[level] : 1.0f;
    float error = 0;
    size_t count;
    if (target >= source.size()) {
      count = source.size();
      std::copy(source.begin(), source.end(), scratch.begin());
    } else if (attributes) {
      count = meshopt_simplifyWithAttributes(scratch.data(), source.data(), source.size(), positions, vertex_count,
                                             stride, attributes, (size_t)attribute_stride * sizeof(float),
                                             attribute_weights, attribute_count, vertex_lock, target, limit,
                                             simplifyOptions, &error);
    } else if (vertex_lock) {
      count = meshopt_simplifyWithAttributes(scratch.data(), source.data(), source.size(), positions, vertex_count,
                                             stride, nullptr, 0, nullptr, 0, vertex_lock, target, limit,
                                             simplifyOptions, &error);
    } else {
      count = meshopt_simplify(scratch.data(), source.data(), source.size(), positions, vertex_count, stride, target,
                               limit, simplifyOptions, &error);
    }
    // Topology held it far above its target: merge vertices freely instead
    // (fine far away, where it is a few pixels).
    if ((options & JM_SLOPPY_FALLBACK) && target > 0 && count > target * 3 / 2 && target < source.size()) {
      float sloppyError = 0;
      std::vector<uint32_t> sloppy(source.size());
      const size_t n = meshopt_simplifySloppy(sloppy.data(), source.data(), source.size(), positions, vertex_count,
                                              stride, vertex_lock, target, limit, &sloppyError);
      if (n > 0 && n < count) {
        std::copy(sloppy.begin(), sloppy.begin() + n, scratch.begin());
        count = n;
        error = sloppyError;
      }
    }
    if (count == 0 && !source.empty()) {
      // nothing left within the limit: keep the level before
      count = source.size();
      std::copy(source.begin(), source.end(), scratch.begin());
    }
    meshopt_optimizeVertexCache(scratch.data(), scratch.data(), count, vertex_count);
    meshopt_optimizeOverdraw(scratch.data(), scratch.data(), count, positions, vertex_count, stride, 1.05f);
    std::copy(scratch.begin(), scratch.begin() + count, out);
    out_counts[level] = (uint32_t)count;
    // errors add up along the chain (each measured from the level before)
    totalError += error;
    if (out_errors) out_errors[level] = totalError;
    source.assign(out, out + count);
  }
  return 1;
}

JM_API void jm_optimize(uint32_t* indices, uint32_t index_count, const float* positions, uint32_t vertex_count,
                        uint32_t position_stride, float overdraw_threshold) {
  if (!indices || !positions || index_count % 3 != 0) return;
  meshopt_optimizeVertexCache(indices, indices, index_count, vertex_count);
  meshopt_optimizeOverdraw(indices, indices, index_count, positions, vertex_count,
                           (size_t)position_stride * sizeof(float), overdraw_threshold);
}

JM_API float jm_scale(const float* positions, uint32_t vertex_count, uint32_t position_stride) {
  if (!positions || vertex_count == 0) return 0;
  return meshopt_simplifyScale(positions, vertex_count, (size_t)position_stride * sizeof(float));
}

}  // extern "C"
