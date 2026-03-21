# Go Batch Job Runner (Experimental)

This service introduces a Go runtime for batch orchestration of Julia simulations.

## Features
- HTTP API to submit simulation jobs
- In-memory job state tracking
- Spawns Julia CLI processes in the repository root
- Returns stdout/stderr logs and exit codes
- Input validation for model names, arg count/length, and run-name safety
- Configurable job timeout and output truncation limits

## Endpoints
- `GET /health`
- `POST /jobs`
- `GET /jobs/{id}`
- `GET /jobs`

## Runtime configuration
- `JFP_RUNNER_JOB_TIMEOUT_SECONDS` (default: `900`)
- `JFP_RUNNER_MAX_OUTPUT_BYTES` (default: `200000`)

Example:
```sh
JFP_RUNNER_JOB_TIMEOUT_SECONDS=120 JFP_RUNNER_MAX_OUTPUT_BYTES=80000 go run ./cmd/jfp-runner
```

## Validation rules
- Allowed models: `random_walk`, `gamblers_ruin`, `viral_trend`, `wait_time`, `markov_chain`, `branching_process`, `bayesian_update`, `data_ingest`, `secretary_theorem`, `coupon_collector`
- Maximum args: 32
- Maximum arg length: 128 characters
- `run_name`: up to 64 chars, letters/numbers/underscore/dash/dot only

## Run
```sh
cd experimental/go-runner
go run ./cmd/jfp-runner
```

## Example request
```sh
curl -X POST http://localhost:8088/jobs \
  -H "Content-Type: application/json" \
  -d '{
    "model": "markov_chain",
    "args": ["0.08", "0.20", "0.10", "50", "500", "42"],
    "run_name": "go_runner_sample"
  }'
```

The runner executes:
`julia --project=. src/start.jl <model> <args...> --name <run_name>`

## Notes
- Requires `julia` available on PATH.
- This is a starter scaffold; production should use durable storage and queue backpressure.
- Jobs are stored in-memory only and are lost when the process exits.
