# Scenario Language Reference

This document is the complete syntax and semantics reference for the Julia Future Predictor Scenario DSL.

Version: v1

Quick links:
- fast summary: docs/scenario_cheatsheet.md
- ready example: examples/scenarios/cheatsheet_example.yaml

## Purpose

The Scenario DSL defines reproducible theorem batch runs using YAML.

A scenario file can include:
- optional metadata,
- one or more runs,
- theorem-specific parameter objects,
- optional output routing per run.

## Canonical command

julia --project=. src/start.jl scenario <scenario_file.yaml> [--outdir <folder>] [--name <prefix>] [--continue-on-error] [--only-tag <tag>]

## Grammar (informal EBNF style)

Document          := ScenarioWrapper | ScenarioObject
ScenarioWrapper   := scenario: ScenarioObject
ScenarioObject    := { name?, description?, defaults?, runs }
runs              := [ RunObject, RunObject, ... ]
RunObject         := { id?, theorem, params, output?, enabled?, tags? }
output            := { directory?, name? }
defaults          := { output?, behavior? }

name              := string
description       := string
id                := string

## Strict schema rules

Top-level rules:
- Allowed keys when using wrapper: scenario
- Allowed keys in scenario object: name, description, defaults, runs
- runs is required and must contain at least one run

Run object rules:
- Allowed keys: id, theorem, params, output, enabled, tags
- theorem is required
- params is required and must be a mapping
- id defaults to run_<index> if omitted
- ids must be unique across runs

Output object rules:
- Allowed keys: directory, name
- Unknown keys are rejected
- Each scenario run target (directory + name) must be unique

Defaults object rules:
- Allowed keys in defaults: output, behavior
- Allowed keys in defaults.output: directory, name_prefix
- Allowed keys in defaults.behavior: continue_on_error

Parameter object rules:
- Unknown parameter keys are rejected per theorem
- Alias keys are accepted where defined below
- Types are coerced where possible and then validated
- Theorem module validation remains authoritative after DSL parsing

## Value coercion

Integer fields accept:
- integer values
- numeric strings containing whole numbers
- floating values only if exactly whole (for example 10.0)

Float fields accept:
- floating values
- integer values
- numeric strings parseable as float

String fields accept:
- YAML string scalars

## Run failure semantics

Default behavior:
- First failed run stops scenario execution immediately
- Command exits non-zero

With --continue-on-error:
- Failed run is recorded
- Later runs continue
- Summary and CSV are always written
- Command still exits non-zero if one or more runs failed

With --only-tag:
- only runs containing matching tags execute
- non-matching runs are marked skipped

## Aggregate outputs

Scenario execution creates:
- <scenario_name>_scenario_summary.txt
- <scenario_name>_scenario_results.csv

Results CSV columns:
- run_id
- theorem
- status
- base_filename
- error_message

Status values:
- success
- failed
- skipped

## Global scenario options and precedence

CLI over file precedence:
- --outdir overrides every run output.directory
- --name becomes fallback prefix for output names when run output.name is not provided
- --continue-on-error overrides defaults.behavior.continue_on_error

Name fallback order per run:
1. run.output.name
2. --name prefix + _ + run_id
3. defaults.output.name_prefix + _ + run_id
4. auto default based on theorem timestamp format

Run selection order:
1. enabled=false runs are skipped
2. if --only-tag is set, non-matching runs are skipped
3. remaining runs execute

## Entire theorem syntax

Below, Required means required in params. Optional means optional in params.

### random_walk

theorem value:
- random_walk

Required canonical params:
- initial_level
- target_level
- up_step_probability
- number_of_simulations
- max_steps_per_simulation

Optional canonical params:
- random_seed

Aliases:
- initial_level: start_level
- target_level: goal_level
- up_step_probability: p_win
- number_of_simulations: n_paths
- max_steps_per_simulation: max_steps
- random_seed: rng_seed, seed

### viral_trend

theorem value:
- viral_trend

Required canonical params:
- spread_rate
- recovery_rate
- start_susceptible
- start_infected
- start_recovered
- days_to_simulate

Optional canonical params:
- time_step_days

Aliases:
- spread_rate: beta
- recovery_rate: gamma
- start_susceptible: s0
- start_infected: i0
- start_recovered: r0
- days_to_simulate: tmax
- time_step_days: dt

### wait_time

theorem value:
- wait_time

Required canonical params:
- arrivals_per_time_unit
- service_per_server_per_time_unit

Optional canonical params:
- number_of_servers
- max_people_to_plot

Aliases:
- arrivals_per_time_unit: arrival_rate, lambda
- service_per_server_per_time_unit: service_rate, mu
- number_of_servers: servers
- max_people_to_plot: max_n

### markov_chain

theorem value:
- markov_chain

Required canonical params:
- p01
- p10
- start_state1_probability
- number_of_steps
- number_of_paths

Optional canonical params:
- random_seed

Aliases:
- start_state1_probability: start_p1
- number_of_steps: n_steps
- number_of_paths: n_paths
- random_seed: rng_seed, seed

### branching_process

theorem value:
- branching_process

Required canonical params:
- offspring_mean
- start_population
- number_of_generations
- number_of_lineages

Optional canonical params:
- random_seed

Aliases:
- number_of_generations: n_generations
- number_of_lineages: n_lineages
- random_seed: rng_seed, seed

### bayesian_update

theorem value:
- bayesian_update

Required canonical params:
- prior_alpha
- prior_beta
- observed_successes
- observed_failures

Optional canonical params:
- posterior_samples
- random_seed

Aliases:
- random_seed: rng_seed, seed

### secretary_theorem

theorem value:
- secretary_theorem

Required canonical params:
- number_of_candidates

Optional canonical params:
- number_of_trials
- random_seed

Aliases:
- number_of_candidates: n_candidates
- number_of_trials: n_trials
- random_seed: rng_seed, seed

## Full example

scenario:
  name: production_batch
  description: Mixed theorem run with strict schema
  runs:
    - id: markov_baseline
      theorem: markov_chain
      params:
        p01: 0.08
        p10: 0.20
        start_state1_probability: 0.10
        number_of_steps: 200
        number_of_paths: 4000
        random_seed: 20260320
      output:
        directory: output
        name: markov_prod

    - id: queue_baseline
      theorem: wait_time
      params:
        arrival_rate: 3.2
        service_rate: 4.5
        servers: 2
        max_n: 30
      output:
        directory: output
        name: queue_prod

## Validation errors you can expect

Examples:
- unknown scenario key
- unknown run key
- unknown output key
- unknown theorem parameter key
- duplicate run id
- duplicate output target
- missing required theorem parameter
- type coercion failure for numeric field
- theorem-specific validation failure in module validate function

## Compatibility notes

- JSON is not supported in v1 for scenario files.
- Parallel execution mode is not part of v1 syntax.
- The scenario command executes runs sequentially.

## Related docs

- docs/scenario_schema.md
- docs/usage.md
- docs/output_files.md
