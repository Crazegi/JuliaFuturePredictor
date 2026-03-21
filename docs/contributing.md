# Contributing Guide

## Development Onboarding
1. Clone the repository and enter it.
2. Install Julia dependencies with `julia --project=. -e "using Pkg; Pkg.instantiate()"`.
3. (Optional GUI work) Install Python dependencies with `python -m pip install --upgrade pip PySide6`.
4. Run a quick sanity check:
	- `julia --project=. src/start.jl --help`
	- `python tools/future_predictor_modern_gui.py --self-test`

## How to Contribute
1. Create a feature branch from `main`.
2. Make focused changes (feature, fix, docs, or tests).
3. Run local checks before opening a pull request.
4. Open a pull request with a clear summary and test evidence.

## Local Validation Checklist
- Run Julia tests: `julia --project=. -e "using Pkg; Pkg.test()"`
- Run CLI smoke check: `julia --project=. src/start.jl --help`
- Run GUI smoke check: `python tools/future_predictor_modern_gui.py --self-test`
- Verify generated outputs still appear under `output/` for at least one model run

## Coding Standards
- Keep changes minimal and focused.
- Follow existing Julia/Python style used in the project.
- Add concise comments only where logic is not obvious.
- Update docs when behavior, commands, or dependencies change.

## Pull Request Checklist
- What changed and why is clear in the PR description.
- Tests or smoke checks are included in the PR notes.
- Related docs were updated.
- No unrelated formatting or refactor-only noise.

## Reporting Issues
- Use GitHub issues.
- Include platform, command run, and full error output.
- For GUI issues, include whether `--self-test` passes.

Thank you for contributing.