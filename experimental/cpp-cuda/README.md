# C++/CUDA Acceleration Module (Experimental)

This module introduces a native acceleration layer for compute-heavy simulations.

## What is included
- A C++ static library (`jfp_accel`) with a deterministic CPU Monte Carlo example
- Optional CUDA build path (`JFP_ENABLE_CUDA=ON`)
- Demo executable (`jfp_accel_demo`) to validate build and API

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
- Current CUDA entrypoint is a placeholder delegating to CPU logic.
- This scaffold is intended to establish build/runtime boundaries before kernel optimization work.
