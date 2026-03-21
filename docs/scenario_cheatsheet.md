# Scenario DSL Cheatsheet

Use this page when you want the fastest path from idea to runnable scenario file.

## 1) Run command

julia --project=. src/start.jl scenario <file.yaml> [--outdir <folder>] [--name <prefix>] [--continue-on-error] [--only-tag <tag>] [--tag-mode <any|all>] [--dry-run]

## 2) Minimal valid skeleton

scenario:
  name: my_batch
  description: Optional note
  defaults:
    output:
      directory: output
      name_prefix: demo
    behavior:
      continue_on_error: false
      tag_mode: any
      dry_run: false
  templates:
    markov_base:
      theorem: markov
      tags: [smoke]
      params:
        p01: 0.08
        p10: 0.20
        start_p1: 0.10
        n_steps: 120
        n_paths: 2000
  runs:
    - id: run_1
      use: markov_base
      enabled: true
      tags: [smoke, baseline]
      matrix:
        p01: [0.06, 0.08]
        p10: [0.18, 0.20]
      params:
        p01: 0.08
        p10: 0.20
        start_state1_probability: 0.10
        number_of_steps: 200
        number_of_paths: 4000
      output:
        directory: output
        name: markov_run

## 3) Required keys by level

Top level:
- scenario (optional wrapper)
- name (optional)
- description (optional)
- templates (optional reusable run blocks)
- runs (required)

Run level:
- id (optional)
- use (optional template name)
- theorem (required)
- params (required)
- output (optional)
- enabled (optional, default true)
- tags (optional list of strings)
- matrix (optional parameter grid expansion)
- multiverse (optional low-discrepancy universe expansion)
- microcode (optional register-machine preprocessor)
- when (optional expression returning boolean)
- let (optional expression assignments)

Output level:
- directory (optional)
- name (optional)

Defaults level:
- output.directory (optional)
- output.name_prefix (optional)
- behavior.continue_on_error (optional)
- behavior.tag_mode (optional, any or all)
- behavior.dry_run (optional)

## 4) Strict validation reminders

- Unknown keys are rejected.
- Unknown theorem params are rejected.
- Run ids must be unique.
- Output target pair (directory + name) must be unique per scenario.
- Theorem aliases are accepted (examples: markov, queue, sir, secretary, gamblers_ruin).
- matrix expands one run into many by Cartesian product of matrix values.
- multiverse expands one run into deterministic universes via Halton jitter.
- microcode executes assembly-like logic gates and exports values to vars/params.
- microcode now supports labels and jumps (JMP/JZ/JNZ/DJNZ) plus POPCNT/CLZ/CTZ.
- microcode now also supports 15 exotic ops: MUL DIV MOD MIN MAX SATADD SATSUB BITSET BITCLR BITTGL BITTEST BSWAP REVBIT LFSR CMOVNZ.
- templates can inherit from each other via template.use.
- run.use applies template defaults and allows per-run overrides.
- when evaluates runtime expression against previous run statuses and vars.
- let computes params/vars using expression strings (prefix expression with =).

## 5) Theorem keys and shortest param forms

random_walk:
- initial_level or start_level
- target_level or goal_level
- up_step_probability or p_win
- number_of_simulations or n_paths
- max_steps_per_simulation or max_steps
- random_seed optional

viral_trend:
- spread_rate or beta
- recovery_rate or gamma
- start_susceptible or s0
- start_infected or i0
- start_recovered or r0
- days_to_simulate or tmax
- time_step_days optional

wait_time:
- arrivals_per_time_unit or arrival_rate or lambda
- service_per_server_per_time_unit or service_rate or mu
- number_of_servers optional
- max_people_to_plot optional

markov_chain:
- p01
- p10
- start_state1_probability or start_p1
- number_of_steps or n_steps
- number_of_paths or n_paths
- random_seed optional

branching_process:
- offspring_mean
- start_population
- number_of_generations or n_generations
- number_of_lineages or n_lineages
- random_seed optional

bayesian_update:
- prior_alpha
- prior_beta
- observed_successes
- observed_failures
- posterior_samples optional
- random_seed optional

secretary_theorem:
- number_of_candidates or n_candidates
- number_of_trials optional
- random_seed optional

## 6) Failure behavior

Default:
- first failed run stops the scenario

With --continue-on-error:
- failed run is recorded
- later runs continue
- command still exits non-zero if any failed

With --only-tag:
- only runs that include that tag are executed
- non-matching runs are marked skipped

With --tag-mode all:
- run must contain all provided --only-tag values

With --dry-run:
- validates and plans runs
- writes scenario summary/results as planned items
- does not execute theorem simulations

## 7) Ready-to-run example file

Use this file directly:
- examples/scenarios/cheatsheet_example.yaml
- examples/scenarios/growth_matrix.yaml
- examples/scenarios/template_inheritance.yaml
- examples/scenarios/expression_orchestration.yaml
- examples/scenarios/multiverse_halton.yaml
- examples/scenarios/microcode_logic_gates.yaml
- examples/scenarios/microcode_15_exotic.yaml

Expression examples:
- when: "=success(\"bootstrap\") && var(\"batch_size\", 0) > 500"
- let:
  - params.n_paths: "=max(200, var(\"batch_size\", 0))"
  - vars.next_factor: "=runs_succeeded() + 1"

High-level helper examples:
- let: params.n_paths: "=clamp(sumv(var(\"a\", 0), 50), 100, 500)"
- when: "=all_ok(\"prep\") && none_failed(\"prep\") && between(ok_rate(), 0.0, 1.0)"
- let: vars.pick: "=coalesce(var(\"missing\", nothing), 7)"

Tri-state examples:
- let: vars.temp_state: "=tri_state(15, 10, 20)"      # low/middle/high
- when: "=tri_is_middle(var(\"temperature\", 0), 10, 20)"
- let: vars.temp_code: "=tri_to_int(var(\"temp_state\", \"middle\"))"

Multiverse example:
- multiverse:
  - universes: 6
  - strategy: halton
  - seed: 17
  - jitter:
    - p01: 0.02
    - p10: 0.03

Microcode logic-gate example:
- microcode:
  - word_bits: 12
  - registers:
    - R0: "0b101010101010"
    - R1: "0x3F"
  - program:
    - "NAND R2 R0 R1"
    - "NOR R3 R0 R1"
    - "XNOR R4 R2 R3"
    - "XOR R5 R2 R4"
    - "LOOP:"
    - "DJNZ R11 LOOP"
    - "POPCNT R6 R0"
    - "JNZ R6 HOT"
    - "HOT:"
    - "ROL R6 R5 2"
  - exports:
    - vars.logic_word: R6
    - params.n_paths: R6

Run it:

julia --project=. src/start.jl scenario examples/scenarios/growth_matrix.yaml --outdir output --only-tag smoke --tag-mode any
