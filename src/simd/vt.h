#if defined(BOO_SIMD_VT_H_) == defined(HWY_TARGET_TOGGLE)
#ifdef BOO_SIMD_VT_H_
#undef BOO_SIMD_VT_H_
#else
#define BOO_SIMD_VT_H_
#endif

#include <hwy/highway.h>

HWY_BEFORE_NAMESPACE();
namespace boo {
namespace HWY_NAMESPACE {

namespace hn = hwy::HWY_NAMESPACE;

}  // namespace HWY_NAMESPACE
}  // namespace boo
HWY_AFTER_NAMESPACE();

#if HWY_ONCE

namespace boo {

typedef void (*PrintFunc)(const char32_t* chars, size_t count);

}  // namespace boo

#endif  // HWY_ONCE

#endif  // BOO_SIMD_VT_H_
