# Go Batch Job Runner (Experimental)

This service introduces a Go runtime for batch orchestration of Julia simulations.

## Features
- HTTP API to submit simulation jobs
- In-memory job state tracking
- Spawns Julia CLI processes in the repository root
- Returns stdout/stderr logs and exit codes

## Endpoints
- `GET /health`
- `POST /jobs`
- `GET /jobs/{id}`
- `GET /jobs`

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
