#include "jfp_accel.h"

namespace jfp {

PiEstimateResult estimate_pi_cuda(std::uint64_t samples, std::uint64_t seed) {
    // Placeholder implementation until CUDA kernel integration is added.
    // Keeps API stable while allowing immediate CPU fallback behavior.
    return estimate_pi_cpu(samples, seed);
}

}  // namespace jfp
