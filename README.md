# Julia Future Predictor

[![CI](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/ci.yml/badge.svg)](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/ci.yml)
[![CodeQL](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/codeql.yml/badge.svg)](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/codeql.yml)
[![Snyk](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/snyk.yml/badge.svg)](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/snyk.yml)
[![Release](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/release.yml/badge.svg)](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/release.yml)

Julia Future Predictor is a theorem simulation toolkit with three ways to run models:
- direct CLI commands for single runs,
- a modern Python GUI,
- a declarative YAML scenario language for reproducible multi-run batches.

The scenario language is now a first-class workflow, so users can define experiments without writing Julia or Python code.

## Why this project

- Beginner friendly: interactive mode and plain-language defaults.
- Research ready: batch scenarios with strict validation and reproducible seeds.
- Output rich: each run can generate chart images, CSV data, summary text, and HTML reports.
- Modular internals: theorem engines remain isolated by domain, with shared runtime plumbing.

## What is new: Scenario DSL

The Scenario DSL allows you to define many theorem runs in one YAML file and execute them in a single command.

Key behavior:
- strict schema validation (unknown keys are rejected),
- strict theorem parameter validation (unknown params per theorem are rejected),
- duplicate run id and duplicate output target detection,
- optional continue-on-error mode for long batches,
- aggregate scenario summary and results CSV output.

Primary docs:
- schema quick guide: docs/scenario_schema.md
- complete language reference: docs/scenario_language_reference.md

## Table of contents

- Project layout
- Installation
- Quick start
- Scenario DSL quick start
- CLI commands
- GUI workflow
- Output model
- Theorem catalog
- Performance and scaling
- Testing and local validation
- Documentation map
- Contributing

## Project layout

- src/start.jl: application entrypoint
- src/core/app.jl: command dispatcher and runtime control
- src/core/scenario_dsl.jl: YAML DSL parser, validator, and scenario executor
- src/theorems/: theorem-specific simulation modules
- tools/future_predictor_modern_gui.py: GUI runner
- examples/scenarios/: ready-to-run YAML scenario examples
- docs/: deep dives, architecture notes, and references
- output/: default generated artifacts

## Installation

Prerequisites:
- Julia 1.10+
- Python 3.x (for GUI only)
- Git

Setup:
1. Clone repository.
2. From repository root, instantiate Julia dependencies:
   julia --project=. -e "using Pkg; Pkg.instantiate()"
3. Optional GUI dependency:
   pip install PySide6

## Quick start

### Interactive mode

Run with no arguments:

julia --project=. src/start.jl

### Single theorem run

Example Markov command:

julia --project=. src/start.jl markov_chain 0.08 0.20 0.10 200 4000 42

### Scenario batch run

Use provided example:

julia --project=. src/start.jl scenario examples/scenarios/minimal_batch.yaml --outdir output

With failure-tolerant batch execution:

julia --project=. src/start.jl scenario examples/scenarios/mixed_batch.yaml --outdir output --continue-on-error

## Scenario DSL quick start

Minimal valid file:

scenario:
  name: quick_batch
  runs:
    - id: run_markov
      theorem: markov_chain
      params:
        p01: 0.08
        p10: 0.20
        start_state1_probability: 0.10
        number_of_steps: 100
        number_of_paths: 3000

Run it:

julia --project=. src/start.jl scenario path/to/quick_batch.yaml

Language details:
- docs/scenario_schema.md
- docs/scenario_language_reference.md

## CLI commands

Core commands:
- random_walk (alias gamblers_ruin)
- viral_trend
- wait_time
- markov_chain
- branching_process
- bayesian_update
- data_ingest
- secretary_theorem
- scenario

Global behavior:
- use --help for full command usage,
- use --perf to print timing summary,
- use --threads auto for multi-core execution.

Scenario command:

julia --project=. src/start.jl scenario <scenario_file.yaml> [--outdir <folder>] [--name <prefix>] [--continue-on-error]

Semantics:
- --outdir overrides output.directory for all runs,
- --name supplies prefix fallback when a run omits output.name,
- --continue-on-error keeps executing later runs after failures,
- if any run fails, command exits non-zero after summary files are written.

## GUI workflow

Launch:

python tools/future_predictor_modern_gui.py

GUI supports:
- per-theorem tabs for direct runs,
- Scenario DSL tab for YAML batch execution,
- optional continue-on-error toggle in Scenario DSL tab,
- output file browser with text/image/html preview,
- live run logs.

## Output model

Per theorem run:
- PNG chart
- SVG chart
- summary text file
- CSV data file
- HTML report
- run_history.csv row

Per scenario run:
- <scenario_name>_scenario_summary.txt
- <scenario_name>_scenario_results.csv

See docs/output_files.md for artifact specifics by theorem.

## Theorem catalog

- random_walk: absorbing random walk boundary probability
- viral_trend: SIR dynamic forecast
- wait_time: M/M/c queue metrics
- markov_chain: two-state convergence simulation
- branching_process: Galton-Watson extinction and growth
- bayesian_update: Beta-Binomial posterior diagnostics
- secretary_theorem: finite-N optimal stopping analysis
- data_ingest: normalization of JSON/XML/CSV/TSV/TXT inputs

## Performance and scaling

Recommended high-throughput launch:

julia --threads auto --project=. src/start.jl <command> ...

Optional NUMA pinning:
- set JFP_ENABLE_NUMA=1
- install ThreadPinning.jl

For repeatable benchmark traces, use --perf.

## Testing and local validation

Full test suite:

julia --project=. test/runtests.jl

GUI startup smoke check:

python tools/future_predictor_modern_gui.py --self-test

## Documentation map

Start with:
- docs/README.md
- docs/usage.md
- docs/scenario_schema.md
- docs/scenario_language_reference.md

Deep dives:
- docs/deepdive_architecture.md
- docs/deepdive_code_walkthrough.md
- docs/deepdive_data_structures.md
- docs/data_flow.md

## Contributing

See docs/contributing.md and docs/onboarding.md.

## License

MIT
