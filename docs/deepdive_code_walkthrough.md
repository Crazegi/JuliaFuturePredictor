# Detailed Module and Code Walkthroughs

## 1. Entry Point: start.jl
- Initializes the simulation environment
- Parses user input or configuration
- Calls into the core application logic

## 2. Core Application: app.jl
- Handles orchestration of simulation runs
- Loads the selected model/theorem module
- Manages input parameters and output destinations
- Collects and formats results

## 3. Theorem Modules
- Each file in `src/core/theorems/` implements a specific model (e.g., Markov chains, random walks)
- Modules expose functions for running simulations and returning results
- Designed for easy extension and independent testing

## 4. Tools and Utilities
- Scripts in `tools/` provide GUI, build, and deployment support
- GUI script (`future_predictor_modern_gui.py`) interfaces with Julia backend

## Example Flow
1. User runs `julia src/start.jl`
2. `start.jl` sets up the environment and calls `app.jl`
3. `app.jl` selects and runs the appropriate theorem module
4. Results are saved to `output/` and/or displayed in the GUI

See [data_flow.md](data_flow.md) for a visual overview.