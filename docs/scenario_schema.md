# Scenario YAML Schema (v1)

## Top-level
```yaml
scenario:
  name: my_batch                 # optional string
  description: optional text     # optional string
  templates:                     # optional named reusable run fragments
    markov_base:
      theorem: markov
      params:
        p01: 0.08
        p10: 0.20
        start_p1: 0.10
        n_steps: 120
        n_paths: 2000
    markov_fast:
      use: markov_base
      params:
        n_steps: 60
  runs:                          # required list, at least one run
    - id: run_1                  # optional; defaults to run_<index>
      use: markov_fast           # optional template usage
      theorem: markov_chain      # required unless inherited from template
      params:                    # required unless inherited from template
        ...                      # theorem-specific keys
      when: "=success(\"run_0\")"   # optional runtime expression
      let:                       # optional computed assignments
        params.n_paths: "=max(200, runs_succeeded() * 100)"
        vars.scale: "=2"
      multiverse:                # optional deterministic universe expansion
        universes: 6
        strategy: halton
        seed: 17
        jitter:
          p01: 0.02
          p10: 0.03
      microcode:                 # optional assembly-style preprocessor
        word_bits: 12
        registers:
          R0: "0b101010101010"
          R1: "0x3F"
        program:
          - "NAND R2 R0 R1"
          - "NOR R3 R0 R1"
          - "XNOR R4 R2 R3"
          - "XOR R5 R2 R4"
          - "ROL R6 R5 2"
        exports:
          vars.logic_word: R6
          params.n_paths: R6
      output:                    # optional
        directory: output
        name: custom_run_name
      matrix:                    # optional cartesian expansion
        p01: [0.06, 0.08]
        p10: [0.18, 0.20]
```

If you omit the `scenario:` wrapper, the file can also start directly with `name`, `description`, and `runs`.

## Strict Validation Rules
- Unknown keys in `scenario`, each template object, each run object, each `output` object, or theorem `params` are rejected.
- Run ids must be unique.
- Output targets (`directory` + `name`) must be unique within the scenario.
- `use` references must point to existing templates.
- Template inheritance cycles are rejected.
- Matrix lists must be non-empty.
- Multiverse universes must be >= 1.
- Multiverse jitter keys must already exist in params.
- Microcode program cannot be empty and supports register ops (logic/bitwise/arithmetic).
- Microcode exports must reference existing registers.
- Extra exotic microcode ops: MUL DIV MOD MIN MAX SATADD SATSUB BITSET BITCLR BITTGL BITTEST BSWAP REVBIT LFSR CMOVNZ.
- `when` expression must evaluate to boolean.
- `let` expression targets must be `params.<key>`, `vars.<name>`, or a direct param key.
- Theorem parameter values are then validated by each theorem module's existing `validate(...)` logic.

## CLI
```sh
julia --project=. src/start.jl scenario <scenario_file.yaml> [--outdir <folder>] [--name <prefix>] [--continue-on-error] [--only-tag <tag>] [--tag-mode <any|all>] [--dry-run]
```

Behavior options:
- `--continue-on-error`: continue batch after a failed run (still exits non-zero if any failed)
- `--only-tag`: filter runs by tag (can be passed multiple times)
- `--tag-mode all`: require every provided tag; default is `any`
- `--dry-run`: validate + plan runs without executing simulations

Expression runtime helpers:
- `status(run_id)`, `success(run_id)`, `failed(run_id)`, `skipped(run_id)`, `planned(run_id)`
- `runs_succeeded()`, `runs_failed()`, `runs_skipped()`, `runs_planned()`
- `var(name, default)` and `current_run()`
- `clamp(x, lo, hi)`, `between(x, lo, hi)`
- `sumv(values...)`, `avg(values...)`
- `any_ok(run_ids...)`, `all_ok(run_ids...)`, `none_failed(run_ids...)`
- `ok_rate()`, `has_var(name)`, `coalesce(values...)`
- `tri_state(x, low_cut, high_cut)`, `tri_is_low`, `tri_is_middle`, `tri_is_high`
- `tri_to_int(state)`, `int_to_tri(code)`, `tri_blend_max(a, b)`, `tri_blend_min(a, b)`

## Supported Theorems and Params

### random_walk
- `initial_level` or `start_level`
- `target_level` or `goal_level`
- `up_step_probability` or `p_win`
- `number_of_simulations` or `n_paths`
- `max_steps_per_simulation` or `max_steps`
- optional `random_seed` or `rng_seed` or `seed`

### viral_trend
- `spread_rate` or `beta`
- `recovery_rate` or `gamma`
- `start_susceptible` or `s0`
- `start_infected` or `i0`
- `start_recovered` or `r0`
- `days_to_simulate` or `tmax`
- optional `time_step_days` or `dt`

### wait_time
- `arrivals_per_time_unit` or `arrival_rate` or `lambda`
- `service_per_server_per_time_unit` or `service_rate` or `mu`
- optional `number_of_servers` or `servers`
- optional `max_people_to_plot` or `max_n`

### markov_chain
- `p01`
- `p10`
- `start_state1_probability` or `start_p1`
- `number_of_steps` or `n_steps`
- `number_of_paths` or `n_paths`
- optional `random_seed` or `rng_seed` or `seed`

### branching_process
- `offspring_mean`
- `start_population`
- `number_of_generations` or `n_generations`
- `number_of_lineages` or `n_lineages`
- optional `random_seed` or `rng_seed` or `seed`

### bayesian_update
- `prior_alpha`
- `prior_beta`
- `observed_successes`
- `observed_failures`
- optional `posterior_samples`
- optional `random_seed` or `rng_seed` or `seed`

### secretary_theorem
- `number_of_candidates` or `n_candidates`
- optional `number_of_trials` or `n_trials`
- optional `random_seed` or `rng_seed` or `seed`
