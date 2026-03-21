# Usage Guide

## Command-Line Interface (CLI)
- Run simulations using Julia scripts in the `src/` directory.
- Example:
  ```sh
  julia src/start.jl
  ```
- Configure parameters in the relevant source files or via command-line arguments (if supported).

### Scenario DSL (YAML batch runs)
- Run one YAML file that defines multiple theorem runs:
  ```sh
  julia --project=. src/start.jl scenario examples/scenarios/minimal_batch.yaml
  ```
- Optional overrides:
  - `--outdir <folder>` sets output directory for all runs in the scenario.
  - `--name <prefix>` prefixes run filenames when a run does not define `output.name`.
  - `--continue-on-error` continues running later entries even if one run fails; command still exits non-zero if any run failed.
- Scenario examples are in `examples/scenarios/`.
- Supported theorem keys in YAML: `random_walk`, `viral_trend`, `wait_time`, `markov_chain`, `branching_process`, `bayesian_update`, `secretary_theorem`.
- Validation is strict: unknown keys in `scenario`, `runs`, `output`, or theorem `params` fail validation.
- Full field reference: `docs/scenario_schema.md`.

### Performance: Multi-Core and NUMA
- For best throughput, start Julia with all available threads:
  ```sh
  julia --threads auto --project=. src/start.jl <command> <args...>
  ```
- Add `--perf` to print wall-time and thread context for a run:
  ```sh
  julia --threads auto --project=. src/start.jl markov_chain 0.08 0.20 0.10 200 4000 42 --perf
  ```
- The simulation-heavy theorem modules use thread-parallel Monte Carlo loops.
- Optional NUMA pinning on server hardware:
  - Install `ThreadPinning.jl`
  - Set environment variable `JFP_ENABLE_NUMA=1`
  - Then launch the same command with `--threads auto`

## Graphical User Interface (GUI)
- Launch the GUI (requires Python and PySide6):
  ```sh
  python tools/future_predictor_modern_gui.py
  ```
- Use the GUI to select models, set parameters, and visualize results.

## Output
- Results are saved in the `output/` directory in various formats (CSV, HTML, TXT).

See [output_files.md](output_files.md) for details on output formats.