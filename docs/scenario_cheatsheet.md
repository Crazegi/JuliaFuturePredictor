# Scenario DSL Cheatsheet

Use this page when you want the fastest path from idea to runnable scenario file.

## 1) Run command

julia --project=. src/start.jl scenario <file.yaml> [--outdir <folder>] [--name <prefix>] [--continue-on-error] [--only-tag <tag>]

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
  runs:
    - id: run_1
      theorem: markov_chain
      enabled: true
      tags: [smoke, baseline]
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
- runs (required)

Run level:
- id (optional)
- theorem (required)
- params (required)
- output (optional)
- enabled (optional, default true)
- tags (optional list of strings)

Output level:
- directory (optional)
- name (optional)

Defaults level:
- output.directory (optional)
- output.name_prefix (optional)
- behavior.continue_on_error (optional)

## 4) Strict validation reminders

- Unknown keys are rejected.
- Unknown theorem params are rejected.
- Run ids must be unique.
- Output target pair (directory + name) must be unique per scenario.
- Theorem aliases are accepted (examples: markov, queue, sir, secretary, gamblers_ruin).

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

## 7) Ready-to-run example file

Use this file directly:
- examples/scenarios/cheatsheet_example.yaml

Run it:

julia --project=. src/start.jl scenario examples/scenarios/cheatsheet_example.yaml --outdir output --only-tag smoke
