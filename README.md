# Julia Future Predictor

[![CI](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/ci.yml/badge.svg)](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/ci.yml)
[![CodeQL](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/codeql.yml/badge.svg)](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/codeql.yml)
[![Snyk](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/snyk.yml/badge.svg)](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/snyk.yml)
[![Release](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/release.yml/badge.svg)](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/release.yml)

Julia Future Predictor is a theorem simulation toolkit with three ways to run models:

- Direct CLI commands for single runs.
- A modern Python GUI.
- A declarative YAML scenario language for reproducible multi-run batches.

The Scenario DSL is now a first-class workflow, so you can define and orchestrate experiments without writing Julia or Python code.

## Why This Project

- Beginner-friendly interactive mode and plain-language defaults.
- Research-ready batch scenarios with strict validation and reproducible seeds.
- Rich outputs: chart images, CSV data, summary text, and HTML reports.
- Modular internals: theorem engines stay isolated by domain while sharing runtime plumbing.

## What Is New: Scenario DSL

The Scenario DSL lets you define many theorem runs in one YAML file and execute them in a single command.

### Key Upgrades

- Strict schema and parameter validation.
- Template inheritance with per-run overrides.
- Matrix expansion for Cartesian parameter sweeps.
- Deterministic multiverse expansion via Halton jitter.
- Runtime expressions with adaptive `when` and `let` orchestration.
- Microcode preprocessor with branching, bit-logic, and exotic ops.
- Tri-state semantics (`low`, `middle`, `high`) in expressions and microcode.
- Dry-run planning, tag filtering, and continue-on-error controls.
- Aggregate scenario summary and results CSV output.

### Why These Upgrades Matter

- Faster iteration: define experiment families once, then expand with matrix and multiverse.
- Better reproducibility: deterministic seeds, strict validation, and explicit output routing.
- Safer automation: dry-run plus strict checks catch mistakes before expensive runs.
- Adaptive workflows: `when` and `let` let later runs react to earlier outcomes.
- Advanced preprocessing: microcode computes derived parameters before theorem execution.
- Richer state modeling: tri-state logic supports non-binary decision paths.

### Upgrade Workflow

1. Start from a reusable template.
2. Expand runs with `matrix` and/or `multiverse`.
3. Add microcode to compute derived vars/params.
4. Gate execution with `when` and update values with `let`.
5. Validate with `--dry-run`, then execute the full batch.

```bash
# 1) Validate and plan only
julia --project=. src/start.jl scenario examples/scenarios/tri_state_system.yaml --outdir output --dry-run

# 2) Execute full batch
julia --project=. src/start.jl scenario examples/scenarios/tri_state_system.yaml --outdir output

# 3) Filter by tags if needed
julia --project=. src/start.jl scenario examples/scenarios/expression_orchestration.yaml --only-tag smoke --tag-mode any
```

High-value examples:

- examples/scenarios/template_inheritance.yaml
- examples/scenarios/growth_matrix.yaml
- examples/scenarios/expression_orchestration.yaml
- examples/scenarios/multiverse_halton.yaml
- examples/scenarios/microcode_logic_gates.yaml
- examples/scenarios/microcode_15_exotic.yaml
- examples/scenarios/tri_state_system.yaml

Primary docs:

- Schema quick guide: docs/scenario_schema.md
- Complete language reference: docs/scenario_language_reference.md

## Table of Contents

- [Project Layout](#project-layout)
- [Installation](#installation)
- [Quick Start](#quick-start)
- [Scenario DSL Quick Start](#scenario-dsl-quick-start)
- [Scenario DSL Upgrade Map](#scenario-dsl-upgrade-map)
- [CLI Commands](#cli-commands)
- [GUI Workflow](#gui-workflow)
- [Output Model](#output-model)
- [Theorem Catalog](#theorem-catalog)
- [Performance and Scaling](#performance-and-scaling)
- [Testing and Local Validation](#testing-and-local-validation)
- [Documentation Map](#documentation-map)
- [Contributing](#contributing)
- [License](#license)

## Project Layout

- src/start.jl: Application entrypoint.
- src/core/app.jl: Command dispatcher and runtime control.
- src/core/scenario_dsl.jl: YAML DSL parser, validator, and scenario executor.
- src/theorems/: Theorem-specific simulation modules.
- tools/future_predictor_modern_gui.py: GUI runner.
- examples/scenarios/: Ready-to-run YAML scenario examples.
- docs/: Deep dives, architecture notes, and references.
- output/: Default generated artifacts.

## Installation

Prerequisites:

- Julia 1.10+
- Python 3.x (GUI only)
- Git

Setup:

1. Clone the repository.
2. From the repository root, instantiate Julia dependencies:

```bash
julia --project=. -e "using Pkg; Pkg.instantiate()"
```

3. Optional GUI dependency:

```bash
pip install PySide6
```

## Quick Start

### Interactive Mode

Run with no arguments:

```bash
julia --project=. src/start.jl
```

### Single Theorem Run

Example Markov command:

```bash
julia --project=. src/start.jl markov_chain 0.08 0.20 0.10 200 4000 42
```

### Scenario Batch Run

Use the provided example:

```bash
julia --project=. src/start.jl scenario examples/scenarios/minimal_batch.yaml --outdir output
```

Failure-tolerant batch execution:

```bash
julia --project=. src/start.jl scenario examples/scenarios/mixed_batch.yaml --outdir output --continue-on-error
```

## Scenario DSL Quick Start

Minimal valid file:

```yaml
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
```

Run it:

```bash
julia --project=. src/start.jl scenario path/to/quick_batch.yaml
```

Language details:

- docs/scenario_schema.md
- docs/scenario_language_reference.md

## Scenario DSL Upgrade Map

Use this as a practical map from problem type to DSL feature.

- Need reusable run defaults: templates plus `use` inheritance.
- Need broad parameter sweeps: `matrix`.
- Need uncertainty envelopes with deterministic spread: `multiverse`.
- Need conditional orchestration from prior outcomes: `when`.
- Need runtime assignments to params/vars: `let`.
- Need low-level precompute and bit operations: `microcode`.
- Need non-binary decision state: tri-state helpers plus `TRICMP`.
- Need safe preflight checks: `--dry-run`.
- Need long batch resiliency: `--continue-on-error`.

### Real-World Mini Examples (Each New DSL Feature)

- `templates` + `use`
  - Real-life example: A hospital uses one standard patient intake form, then each department adds small custom fields.
  - Useful when: Most runs share 80 to 90 percent of parameters and you only need small per-run overrides.

- `matrix`
  - Real-life example: A bakery tests every combination of oven temperature and bake time to find the best loaf.
  - Useful when: You want systematic parameter sweeps across multiple variables.

- `multiverse` (Halton jitter)
  - Real-life example: An engineer stress-tests a bridge model with many slightly different wind conditions.
  - Useful when: You need deterministic uncertainty exploration around baseline parameters.

- `when`
  - Real-life example: A warehouse triggers overtime staffing only if morning orders exceed a threshold.
  - Useful when: Later runs should execute only if earlier results match a condition.

- `let`
  - Real-life example: A route planner updates the next stop's departure time based on actual traffic delay.
  - Useful when: You need to compute and carry forward derived values at runtime.

- `microcode`
  - Real-life example: A factory PLC applies low-level control logic before the main production cycle starts.
  - Useful when: You need compact preprocessing logic, bit operations, or register-style transformations before theorem execution.

- Tri-state helpers + `TRICMP`
  - Real-life example: A credit policy classifies applicants into low, medium, or high risk bands.
  - Useful when: Binary branching is too coarse and you need three-way routing logic.

- `--dry-run`
  - Real-life example: A pilot performs a preflight checklist before takeoff.
  - Useful when: You want to validate schema, expansion, and orchestration without running expensive simulations.

- `--continue-on-error`
  - Real-life example: A nightly ETL pipeline skips one bad source but still processes the remaining feeds.
  - Useful when: Large batches should finish as completely as possible even if some runs fail.

Tri-state in one minute:

- `TRICMP` classifies a numeric value into `low`/`middle`/`high` using two cutoffs.
- It stores an integer code in a register: `0 = low`, `1 = middle`, `2 = high`.
- Export that code to vars and route runs using simple `when` checks.

Example tri-state orchestration pattern:

```yaml
scenario:
  name: tri_state_pipeline
  runs:
    - id: classify_signal
      theorem: markov_chain
      params:
        p01: 0.08
        p10: 0.20
        start_state1_probability: 0.10
        number_of_steps: 80
        number_of_paths: 1200
      microcode:
        program:
          - "TRICMP S0 15 10 20"
        exports:
          vars.signal_code: S0

    - id: middle_path
      theorem: wait_time
      when: '=var("signal_code", 1) == 1'
      params:
        arrival_rate: 3.0
        service_rate: 4.2

    - id: high_path
      theorem: wait_time
      when: '=var("signal_code", 1) == 2'
      params:
        arrival_rate: 3.8
        service_rate: 4.0
```

## CLI Commands

Core commands:

- random_walk (alias `gamblers_ruin`)
- viral_trend
- wait_time
- markov_chain
- branching_process
- bayesian_update
- data_ingest
- secretary_theorem
- scenario

Global behavior:

- Use `--help` for full command usage.
- Use `--perf` to print timing summary.
- Use `--threads auto` for multi-core execution.

Scenario command:

```bash
julia --project=. src/start.jl scenario <scenario_file.yaml> [--outdir <folder>] [--name <prefix>] [--continue-on-error] [--only-tag <tag>] [--tag-mode <any|all>] [--dry-run]
```

Semantics:

- `--outdir` overrides `output.directory` for all runs.
- `--name` supplies a prefix fallback when a run omits `output.name`.
- `--continue-on-error` keeps executing later runs after failures.
- `--only-tag` with `--tag-mode` filters runs by tags.
- `--dry-run` validates and plans execution without running simulations.
- If any run fails, the command exits non-zero after summary files are written.

## GUI Workflow

Launch:

```bash
python tools/future_predictor_modern_gui.py
```

GUI supports:

- Per-theorem tabs for direct runs.
- Scenario DSL tab for YAML batch execution.
- Optional continue-on-error toggle in Scenario DSL tab.
- Output file browser with text/image/HTML preview.
- Live run logs.

## Output Model

Per theorem run:

- PNG chart
- SVG chart
- Summary text file
- CSV data file
- HTML report
- run_history.csv row

Per scenario run:

- `<scenario_name>_scenario_summary.txt`
- `<scenario_name>_scenario_results.csv`

See docs/output_files.md for artifact specifics by theorem.

## Theorem Catalog

- random_walk: Absorbing random walk boundary probability
- viral_trend: SIR dynamic forecast
- wait_time: M/M/c queue metrics
- markov_chain: Two-state convergence simulation
- branching_process: Galton-Watson extinction and growth
- bayesian_update: Beta-Binomial posterior diagnostics
- secretary_theorem: Finite-N optimal stopping analysis
- data_ingest: Normalization of JSON/XML/CSV/TSV/TXT inputs

## Performance and Scaling

Recommended high-throughput launch:

```bash
julia --threads auto --project=. src/start.jl <command> ...
```

Optional NUMA pinning:

- Set `JFP_ENABLE_NUMA=1`.
- Install `ThreadPinning.jl`.

For repeatable benchmark traces, use `--perf`.

## Testing and Local Validation

Full test suite:

```bash
julia --project=. test/runtests.jl
```

GUI startup smoke check:

```bash
python tools/future_predictor_modern_gui.py --self-test
```

## Documentation Map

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
