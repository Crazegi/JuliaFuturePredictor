# Experimental Runtime Upgrades

This document tracks optional language/runtime expansions beyond the baseline Julia + Python stack.

## 1) Go Batch Orchestrator
Location: `experimental/go-runner/`

Purpose:
- Submit and monitor Julia simulation jobs over HTTP.
- Provide a foundation for queueing, retries, and remote workers.

Current state:
- `GET /health`, `POST /jobs`, `GET /jobs`, `GET /jobs/{id}`
- In-memory job store
- Julia subprocess execution with captured logs and exit codes

## 2) C++/CUDA Acceleration Layer
Location: `experimental/cpp-cuda/`

Purpose:
- Move compute-heavy Monte Carlo loops into native code.
- Enable future GPU acceleration while preserving CPU fallback.

Current state:
- CMake project with optional CUDA switch (`JFP_ENABLE_CUDA`)
- C++ CPU implementation for deterministic Monte Carlo pi estimate
- CUDA entrypoint scaffold (currently delegates to CPU path)

## Recommended next steps
1. Add Julia `ccall` bridge for native library functions.
2. Add CI jobs for Go build and CMake build.
3. Replace CUDA placeholder with a real kernel implementation.
4. Add benchmark harness comparing Julia vs C++ CPU vs CUDA.
