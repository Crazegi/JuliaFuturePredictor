#include "jfp_accel.h"

#include <cuda_runtime.h>

#include <algorithm>

namespace {

__device__ __forceinline__ unsigned long long splitmix64(unsigned long long x) {
    x += 0x9e3779b97f4a7c15ULL;
    x = (x ^ (x >> 30U)) * 0xbf58476d1ce4e5b9ULL;
    x = (x ^ (x >> 27U)) * 0x94d049bb133111ebULL;
    return x ^ (x >> 31U);
}

__device__ __forceinline__ double unit_from_u64(unsigned long long v) {
    const unsigned long long top53 = v >> 11U;
    return static_cast<double>(top53) * (1.0 / 9007199254740992.0);
}

__global__ void pi_kernel(unsigned long long samples, unsigned long long seed, unsigned long long* global_inside) {
    const unsigned long long tid = static_cast<unsigned long long>(blockIdx.x) * blockDim.x + threadIdx.x;
    const unsigned long long stride = static_cast<unsigned long long>(blockDim.x) * gridDim.x;

    unsigned long long local_inside = 0;
    for (unsigned long long i = tid; i < samples; i += stride) {
        const unsigned long long r1 = splitmix64(seed ^ (i * 2ULL + 0ULL));
        const unsigned long long r2 = splitmix64(seed ^ (i * 2ULL + 1ULL));

        const double x = 2.0 * unit_from_u64(r1) - 1.0;
        const double y = 2.0 * unit_from_u64(r2) - 1.0;
        if ((x * x + y * y) <= 1.0) {
            ++local_inside;
        }
    }

    if (local_inside > 0ULL) {
        atomicAdd(global_inside, local_inside);
    }
}

}  // namespace

namespace jfp {

PiEstimateResult estimate_pi_cuda(std::uint64_t samples, std::uint64_t seed) {
    PiEstimateResult out{};
    out.total_samples = samples;

    if (samples == 0) {
        out.estimate = 0.0;
        out.inside_circle = 0;
        return out;
    }

    unsigned long long* d_inside = nullptr;
    if (cudaMalloc(&d_inside, sizeof(unsigned long long)) != cudaSuccess) {
        return estimate_pi_cpu(samples, seed);
    }

    if (cudaMemset(d_inside, 0, sizeof(unsigned long long)) != cudaSuccess) {
        cudaFree(d_inside);
        return estimate_pi_cpu(samples, seed);
    }

    const int threads = 256;
    const unsigned long long raw_blocks = (samples + static_cast<unsigned long long>(threads) - 1ULL) /
                                          static_cast<unsigned long long>(threads);
    const int blocks = static_cast<int>(std::min<unsigned long long>(raw_blocks, 65535ULL));

    pi_kernel<<<blocks, threads>>>(samples, seed, d_inside);
    if (cudaGetLastError() != cudaSuccess) {
        cudaFree(d_inside);
        return estimate_pi_cpu(samples, seed);
    }

    if (cudaDeviceSynchronize() != cudaSuccess) {
        cudaFree(d_inside);
        return estimate_pi_cpu(samples, seed);
    }

    unsigned long long inside = 0;
    if (cudaMemcpy(&inside, d_inside, sizeof(unsigned long long), cudaMemcpyDeviceToHost) != cudaSuccess) {
        cudaFree(d_inside);
        return estimate_pi_cpu(samples, seed);
    }
    cudaFree(d_inside);

    out.inside_circle = static_cast<std::uint64_t>(inside);
    out.estimate = 4.0 * static_cast<double>(inside) / static_cast<double>(samples);
    return out;
}

}  // namespace jfp
