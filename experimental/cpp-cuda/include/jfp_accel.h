#pragma once

#include <cstdint>

namespace jfp {

struct PiEstimateResult {
    double estimate;
    std::uint64_t inside_circle;
    std::uint64_t total_samples;
};

PiEstimateResult estimate_pi_cpu(std::uint64_t samples, std::uint64_t seed);

#ifdef JFP_WITH_CUDA
PiEstimateResult estimate_pi_cuda(std::uint64_t samples, std::uint64_t seed);
#endif

}  // namespace jfp
