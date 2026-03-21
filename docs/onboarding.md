# Developer Onboarding

This guide gets a new contributor from clone to first successful run quickly.

## 1) Clone and enter the repository
```sh
git clone https://github.com/Crazegi/JuliaFuturePredictor.git
cd JuliaFuturePredictor
```

## 2) Install Julia dependencies
```sh
julia --project=. -e "using Pkg; Pkg.instantiate()"
```

## 3) Optional GUI environment
```sh
python -m pip install --upgrade pip PySide6
```

## 4) First-run checks
Run these in order to verify local setup:

```sh
julia --project=. src/start.jl --help
julia --project=. -e "using Pkg; Pkg.test()"
python tools/future_predictor_modern_gui.py --self-test
```

Expected result:
- CLI help prints usage
- Julia tests pass
- GUI self-test exits successfully

## 5) Typical development loop
1. Create a branch.
2. Implement a focused change.
3. Run local validation checks.
4. Update docs if behavior changed.
5. Open a PR with test evidence.

## 6) CI expectations
CI validates:
- GUI startup smoke test on Windows, Linux, and macOS
- Julia package tests on Linux and Windows
- CLI smoke invocation

If CI fails, reproduce locally using the same command shown in the failed step.

## 7) Common troubleshooting
- Python GUI fails to import Qt modules:
  - Reinstall with `python -m pip install --upgrade PySide6`
- Julia dependency errors:
  - Run `julia --project=. -e "using Pkg; Pkg.instantiate(); Pkg.precompile()"`
- GUI startup issues:
  - Run `python tools/future_predictor_modern_gui.py --self-test` first to isolate startup problems
