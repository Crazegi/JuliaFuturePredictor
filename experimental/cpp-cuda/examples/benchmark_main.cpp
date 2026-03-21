#include "jfp_accel.h"

#include <chrono>
#include <cstdlib>
#include <iomanip>
#include <iostream>

int main(int argc, char** argv) {
    std::uint64_t samples = 1000000;
    if (argc > 1) {
        samples = static_cast<std::uint64_t>(std::strtoull(argv[1], nullptr, 10));
    }

    const auto cpu_start = std::chrono::steady_clock::now();
    const auto cpu = jfp::estimate_pi_cpu(samples, 20260321);
    const auto cpu_end = std::chrono::steady_clock::now();
    const auto cpu_ms = std::chrono::duration_cast<std::chrono::milliseconds>(cpu_end - cpu_start).count();

    std::cout << std::fixed << std::setprecision(8);
    std::cout << "CPU estimate: " << cpu.estimate << " (inside=" << cpu.inside_circle
              << ", samples=" << cpu.total_samples << ", ms=" << cpu_ms << ")\n";

#ifdef JFP_WITH_CUDA
    const auto gpu_start = std::chrono::steady_clock::now();
    const auto gpu = jfp::estimate_pi_cuda(samples, 20260321);
    const auto gpu_end = std::chrono::steady_clock::now();
    const auto gpu_ms = std::chrono::duration_cast<std::chrono::milliseconds>(gpu_end - gpu_start).count();

    std::cout << "CUDA estimate: " << gpu.estimate << " (inside=" << gpu.inside_circle
              << ", samples=" << gpu.total_samples << ", ms=" << gpu_ms << ")\n";

    if (gpu_ms > 0) {
        const double speedup = static_cast<double>(cpu_ms) / static_cast<double>(gpu_ms);
        std::cout << "Speedup (CPU/CUDA): " << speedup << "x\n";
    }
#endif

    return 0;
}
