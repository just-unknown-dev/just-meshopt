/* just_meshopt's C layer over meshoptimizer: a whole chain of LODs of one
 * indexed triangle mesh in one call, each level simplified from the one
 * before it and its triangles reordered for the GPU's vertex cache and for
 * less overdraw. Every level indexes the original vertices: nothing about
 * the vertices (skin weights, morphs, colours) changes. */
#ifndef JM_H
#define JM_H

#include <stddef.h>
#include <stdint.h>

#if defined(_WIN32)
#if defined(JM_BUILD)
#define JM_API __declspec(dllexport)
#else
#define JM_API __declspec(dllimport)
#endif
#else
#define JM_API __attribute__((visibility("default")))
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* meshoptimizer's version, e.g. 1030 for 1.3. */
JM_API int32_t jm_version(void);

/* Options for jm_simplify_lods. */
enum {
  /* Keep the mesh's open edges where they are (a piece of a bigger mesh). */
  JM_LOCK_BORDER = 1 << 0,
  /* Let small disconnected pieces go as the mesh gets coarser. */
  JM_PRUNE = 1 << 1,
  /* When a level cannot get near its target keeping the topology, make it
   * with the sloppy simplifier instead (which merges vertices freely). */
  JM_SLOPPY_FALLBACK = 1 << 2,
  /* More even triangles, at some cost to accuracy. */
  JM_REGULARIZE = 1 << 3,
};

/* Builds `levels` LODs of a mesh.
 *
 * indices: index_count indices (triangles) into vertex_count vertices.
 * positions: xyz floats, position_stride floats apart.
 * attributes: optional (NULL), attribute_count floats per vertex,
 *   attribute_stride floats apart, weighed by attribute_weights (normals,
 *   texture coordinates, skin weights...).
 * vertex_lock: optional (NULL), a byte per vertex: 1 keeps it in place (a
 *   seam with another mesh), 4 makes it likelier to stay.
 * ratios: levels fractions of the original triangles, falling (0.5, 0.25...).
 * max_errors: levels limits on each level's error, relative to the mesh's
 *   size (0.01 = 1%); a level stops short of its ratio there. NULL: none.
 *
 * out_indices: levels * index_count indices: level i's at i * index_count.
 * out_counts: each level's index count (a level that cannot get smaller
 *   than the one before repeats it).
 * out_errors: each level's error, relative to the mesh's size.
 *
 * Returns 1, or 0 when the arguments make no sense. */
JM_API int32_t jm_simplify_lods(const uint32_t* indices, uint32_t index_count, const float* positions,
                                uint32_t vertex_count, uint32_t position_stride, const float* attributes,
                                uint32_t attribute_stride, const float* attribute_weights, uint32_t attribute_count,
                                const uint8_t* vertex_lock, const float* ratios, const float* max_errors,
                                int32_t levels, uint32_t options, uint32_t* out_indices, uint32_t* out_counts,
                                float* out_errors);

/* Reorders index_count indices in place for the vertex cache, then for
 * less overdraw (threshold: how much worse the cache may get, 1.05). */
JM_API void jm_optimize(uint32_t* indices, uint32_t index_count, const float* positions, uint32_t vertex_count,
                        uint32_t position_stride, float overdraw_threshold);

/* The mesh's size, by which relative errors are measured (its extent). */
JM_API float jm_scale(const float* positions, uint32_t vertex_count, uint32_t position_stride);

#ifdef __cplusplus
}
#endif

#endif
