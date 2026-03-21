# Scenario YAML Schema (v1)

## Top-level
```yaml
scenario:
  name: my_batch                 # optional string
  description: optional text     # optional string
  runs:                          # required list, at least one run
    - id: run_1                  # optional; defaults to run_<index>
      theorem: markov_chain      # required
      params:                    # required; theorem-specific keys
        ...
      output:                    # optional
        directory: output
        name: custom_run_name
```

If you omit the `scenario:` wrapper, the file can also start directly with `name`, `description`, and `runs`.

## Strict Validation Rules
- Unknown keys in `scenario`, each run object, each `output` object, or theorem `params` are rejected.
- Run ids must be unique.
- Output targets (`directory` + `name`) must be unique within the scenario.
- Theorem parameter values are then validated by each theorem module's existing `validate(...)` logic.

## CLI
```sh
julia --project=. src/start.jl scenario <scenario_file.yaml> [--outdir <folder>] [--name <prefix>] [--continue-on-error]
```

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
