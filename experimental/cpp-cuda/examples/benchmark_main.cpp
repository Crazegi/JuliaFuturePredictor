#include "jfp_accel.h"

#include <cstdlib>
#include <iostream>

int main(int argc, char** argv) {
    std::uint64_t samples = 1000000;
    if (argc > 1) {
        samples = static_cast<std::uint64_t>(std::strtoull(argv[1], nullptr, 10));
    }

    const auto cpu = jfp::estimate_pi_cpu(samples, 20260321);
    std::cout << "CPU estimate: " << cpu.estimate << " (inside=" << cpu.inside_circle
              << ", samples=" << cpu.total_samples << ")\n";

#ifdef JFP_WITH_CUDA
    const auto gpu = jfp::estimate_pi_cuda(samples, 20260321);
    std::cout << "CUDA estimate: " << gpu.estimate << " (inside=" << gpu.inside_circle
              << ", samples=" << gpu.total_samples << ")\n";
#endif

    return 0;
}
