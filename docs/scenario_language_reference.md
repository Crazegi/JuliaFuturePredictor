# Scenario Language Reference

This document is the complete syntax and semantics reference for the Julia Future Predictor Scenario DSL.

Version: v1

Quick links:
- fast summary: docs/scenario_cheatsheet.md
- ready example: examples/scenarios/cheatsheet_example.yaml
- matrix growth example: examples/scenarios/growth_matrix.yaml

## Purpose

The Scenario DSL defines reproducible theorem batch runs using YAML.

A scenario file can include:
- optional metadata,
- one or more runs,
- theorem-specific parameter objects,
- optional output routing per run.

## Canonical command

julia --project=. src/start.jl scenario <scenario_file.yaml> [--outdir <folder>] [--name <prefix>] [--continue-on-error] [--only-tag <tag>] [--tag-mode <any|all>] [--dry-run]

## Grammar (informal EBNF style)

Document          := ScenarioWrapper | ScenarioObject
ScenarioWrapper   := scenario: ScenarioObject
ScenarioObject    := { name?, description?, defaults?, templates?, runs }
templates         := { template_name: TemplateObject, ... }
runs              := [ RunObject, RunObject, ... ]
TemplateObject    := { use?, theorem?, params?, output?, enabled?, tags?, matrix? }
RunObject         := { id?, use?, theorem?, params?, output?, enabled?, tags?, matrix? }
RunObject         := { id?, use?, theorem?, params?, output?, enabled?, tags?, matrix?, when?, let? }
output            := { directory?, name? }
defaults          := { output?, behavior? }
matrix            := { param_name: [value1, value2, ...], ... }
multiverse        := { universes?, strategy?, seed?, jitter? }
microcode         := { word_bits?, registers?, program, exports? }
let               := { assign_target: expr_or_literal, ... }

name              := string
description       := string
id                := string

## Strict schema rules

Top-level rules:
- Allowed keys when using wrapper: scenario
- Allowed keys in scenario object: name, description, defaults, templates, runs
- runs is required and must contain at least one run

Template rules:
- templates is optional and must be an object/map when present
- each template key is a template name
- allowed template keys: use, theorem, params, output, enabled, tags, matrix
- template use supports inheritance from another template
- template inheritance cycles are rejected

Run object rules:
- Allowed keys: id, use, theorem, params, output, enabled, tags, matrix
- Allowed keys: id, use, theorem, params, output, enabled, tags, matrix, multiverse, microcode, when, let
- use is optional and references a template by name
- theorem is required after template resolution
- params is required after template resolution and must be a mapping
- id defaults to run_<index> if omitted
- ids must be unique across runs

Output object rules:
- Allowed keys: directory, name
- Unknown keys are rejected
- Each scenario run target (directory + name) must be unique

Defaults object rules:
- Allowed keys in defaults: output, behavior
- Allowed keys in defaults.output: directory, name_prefix
- Allowed keys in defaults.behavior: continue_on_error, tag_mode, dry_run

Matrix rules:
- matrix is optional and must be an object/map
- each matrix entry value must be a non-empty list
- run expands into Cartesian product of all matrix key lists
- expanded runs receive generated id suffixes derived from matrix values
- matrix values are merged into params for each expanded run

Multiverse rules:
- multiverse is optional and must be an object/map
- allowed keys: universes, strategy, seed, jitter
- universes defaults to 3 and must be >= 1
- strategy currently supports: halton
- seed defaults to 17 and offsets deterministic universe points
- jitter is optional map of param_key -> amplitude
- each jitter key must exist in params
- each universe perturbs jittered params using centered Halton samples in [-amp, +amp]
- expanded run ids receive suffix __u1, __u2, ...

Microcode rules:
- microcode is optional and must be an object/map
- allowed keys: word_bits, registers, program, exports, max_steps
- word_bits defaults to 16 and must be in [1, 63]
- max_steps defaults to a safe bound and prevents infinite loops
- registers is optional map of register name to integer literal/value
- program is required when microcode exists and must be non-empty
- exports is optional map of target -> register name
- export targets support vars.<name>, params.<key>, or direct param key
- microcode executes before when/let evaluation in each run
- labels are supported using LABEL: syntax

Supported microcode opcodes:
- MOV dst src
- AND dst a b
- OR dst a b
- XOR dst a b
- NAND dst a b
- NOR dst a b
- XNOR dst a b
- NOT dst a
- BUF dst a
- SHL dst a shift
- SHR dst a shift
- ROL dst a shift
- ROR dst a shift
- ADD dst a b
- SUB dst a b
- POPCNT dst a
- CLZ dst a
- CTZ dst a
- JMP label
- JZ value label
- JNZ value label
- DJNZ reg label
- MUL dst a b
- DIV dst a b
- MOD dst a b
- MIN dst a b
- MAX dst a b
- SATADD dst a b
- SATSUB dst a b
- BITSET dst a bit_index
- BITCLR dst a bit_index
- BITTGL dst a bit_index
- BITTEST dst a bit_index
- BSWAP dst a
- REVBIT dst a
- LFSR dst state tap_mask rounds
- CMOVNZ dst cond src

Expression rules:
- when is optional and must evaluate to a boolean
- let is optional and must be an object/map
- let targets support:
  - params.<key> for parameter assignment
  - vars.<name> for scenario variable assignment
  - direct key names as shorthand for params.<key>
- expression strings use = prefix (example: "=runs_succeeded() > 0")
- non-expression let values are treated as literals
- expressions are evaluated at runtime per run in sequence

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

With --tag-mode:
- any (default): run executes if it has at least one requested tag
- all: run executes only if it has all requested tags

With --dry-run:
- validates and plans runs without executing simulations
- writes planned statuses to scenario results files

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
- planned

## Global scenario options and precedence

CLI over file precedence:
- --outdir overrides every run output.directory
- --name becomes fallback prefix for output names when run output.name is not provided
- --continue-on-error overrides defaults.behavior.continue_on_error
- --tag-mode overrides defaults.behavior.tag_mode
- --dry-run enables planning mode regardless of defaults.behavior.dry_run

Name fallback order per run:
1. run.output.name
2. --name prefix + _ + run_id
3. defaults.output.name_prefix + _ + run_id
4. auto default based on theorem timestamp format

Run selection order:
1. enabled=false runs are skipped
2. if --only-tag is set, non-matching runs are skipped
3. if when exists and evaluates false, run is skipped
4. let assignments are evaluated and applied
5. remaining runs execute
6. in dry-run mode, remaining runs are marked planned instead of executed

Expansion order:
1. template resolution and merge
2. matrix expansion
3. multiverse expansion
4. microcode execution
5. runtime when/let evaluation

Template merge order:
1. Resolve template inheritance recursively (template.use)
2. Apply resolved template fields as base values
3. Apply run fields as overrides
4. params/output/matrix maps are merged by key (run values override matching keys)

## Expression runtime (bleeding edge feature)

The DSL supports runtime expressions that go beyond static YAML data.

This enables adaptive orchestration based on previous run outcomes.

Combined with multiverse, the language supports deterministic exploration of uncertain parameter regions and adaptive continuation logic.

Combined with microcode, the language can perform hardware-style bit-logic preprocessing before theorem execution.

Supported helper functions:
- status(run_id)
New high-level helper functions:
- clamp(x, lo, hi)
- tri_state(x, low_cut, high_cut) -> low|middle|high
- tri_is_low(x, low_cut, high_cut)
- tri_is_middle(x, low_cut, high_cut)
- tri_is_high(x, low_cut, high_cut)
- tri_to_int(state) and int_to_tri(code)
- tri_blend_max(a, b) and tri_blend_min(a, b)
Example:

scenario:
  name: adaptive_batch
  runs:
    - TRICMP dst value low_cut high_cut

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

## Massive growth feature: matrix expansion

Matrix expansion is the largest language growth feature in v1.x.

It allows one run definition to generate many concrete runs.

Example:

scenario:
  name: matrix_demo
  runs:
    - id: markov_grid
      theorem: markov
      matrix:
        p01: [0.06, 0.08, 0.10]
        p10: [0.18, 0.20]
      params:
        start_p1: 0.10
        n_steps: 60
        n_paths: 1200

This produces 3 x 2 = 6 expanded runs with generated ids.

## Related docs

- docs/scenario_schema.md
- docs/usage.md
- docs/output_files.md
