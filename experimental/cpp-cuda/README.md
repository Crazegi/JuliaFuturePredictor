# C++/CUDA Acceleration Module (Experimental)

This module introduces a native acceleration layer for compute-heavy simulations.

## What is included
- A C++ static library (`jfp_accel`) with a deterministic CPU Monte Carlo example
- Optional CUDA build path (`JFP_ENABLE_CUDA=ON`)
- CUDA Monte Carlo kernel implementation with CPU fallback on runtime errors
- Demo executable (`jfp_accel_demo`) to compare CPU vs CUDA estimates and timing

## Build (CPU only)
```sh
cd experimental/cpp-cuda
cmake -S . -B build
cmake --build build --config Release
./build/jfp_accel_demo 1000000
```

## Build (CUDA enabled)
```sh
cd experimental/cpp-cuda
cmake -S . -B build-cuda -DJFP_ENABLE_CUDA=ON
cmake --build build-cuda --config Release
./build-cuda/jfp_accel_demo 1000000
```

## Integration direction
- Expose functions to Julia via `ccall`
- Route heavy Monte Carlo loops to native layer when available
- Keep CPU fallback path for portability

## Notes
- The CUDA implementation uses a deterministic splitmix64-based sampler per sample index.
- If CUDA allocation/launch/synchronization fails, the API safely falls back to CPU.
