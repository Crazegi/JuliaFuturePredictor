#include "jfp_accel.h"

#include <random>

namespace jfp {

PiEstimateResult estimate_pi_cpu(std::uint64_t samples, std::uint64_t seed) {
    std::mt19937_64 rng(seed);
    std::uniform_real_distribution<double> dist(-1.0, 1.0);

    std::uint64_t inside = 0;
    for (std::uint64_t i = 0; i < samples; ++i) {
        const double x = dist(rng);
        const double y = dist(rng);
        if ((x * x + y * y) <= 1.0) {
            ++inside;
        }
    }

    PiEstimateResult out{};
    out.inside_circle = inside;
    out.total_samples = samples;
    out.estimate = samples == 0 ? 0.0 : 4.0 * static_cast<double>(inside) / static_cast<double>(samples);
    return out;
}

}  // namespace jfp
