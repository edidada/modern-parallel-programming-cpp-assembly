//-------------------------------------------------------------------------------
// host_isa_probe.cpp
//
// Configure-time probe used by cmake/DetectHostIsa.cmake.  The exit code is the
// highest instruction set that both the CPU and the operating system support:
//
//   0 = SSE2 (x64 baseline)   1 = AVX   2 = AVX2   3 = AVX-512 (F/DQ/BW/VL)
//
// The same numbering is used by cmake/ExampleProject.cmake.  A result is only
// reported when the corresponding XCR0 state (YMM or ZMM registers) is enabled
// by the operating system, because using the registers without that state
// would fault.
//-------------------------------------------------------------------------------

#include <cstdio>
#include <intrin.h>     // __cpuid, __cpuidex
#include <immintrin.h>  // _xgetbv

namespace {

const unsigned long long Xcr0Avx = 0x6;      // XMM + YMM state
const unsigned long long Xcr0Avx512 = 0xE6;  // XMM + YMM + opmask + ZMM state

bool Xcr0Enabled(unsigned long long required) {
    return (_xgetbv(0) & required) == required;
}

void Report(const char* name, int level) {
    std::printf("cpu=%s level=%d\n", name, level);
}

} // namespace

int main() {
    int leaf1[4] = {0, 0, 0, 0};
    __cpuid(leaf1, 0);
    const int max_leaf = leaf1[0];
    if (max_leaf < 1) {
        Report("sse2", 0);
        return 0;
    }

    __cpuid(leaf1, 1);
    const bool osxsave = (leaf1[2] & (1u << 27)) != 0;
    const bool avx = (leaf1[2] & (1u << 28)) != 0;
    if (!osxsave || !avx || !Xcr0Enabled(Xcr0Avx)) {
        Report("sse2", 0);
        return 0;
    }

    if (max_leaf < 7) {
        Report("avx", 1);
        return 1;
    }

    int leaf7[4] = {0, 0, 0, 0};
    __cpuidex(leaf7, 7, 0);
    const bool avx2 = (leaf7[1] & (1u << 5)) != 0;
    if (!avx2) {
        Report("avx", 1);
        return 1;
    }

    const bool avx512f = (leaf7[1] & (1u << 16)) != 0;
    const bool avx512dq = (leaf7[1] & (1u << 17)) != 0;
    const bool avx512bw = (leaf7[1] & (1u << 30)) != 0;
    const bool avx512vl = (leaf7[1] & (1u << 31)) != 0;
    std::printf("avx512f=%d avx512dq=%d avx512bw=%d avx512vl=%d xcr0=0x%llx\n",
                avx512f ? 1 : 0, avx512dq ? 1 : 0, avx512bw ? 1 : 0, avx512vl ? 1 : 0,
                _xgetbv(0));
    if (avx512f && avx512dq && avx512bw && avx512vl && Xcr0Enabled(Xcr0Avx512)) {
        Report("avx512", 3);
        return 3;
    }

    Report("avx2", 2);
    return 2;
}