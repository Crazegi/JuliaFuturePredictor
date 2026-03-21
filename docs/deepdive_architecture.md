# Core Architecture and Design Patterns

## Overview
JuliaFuturePredictor is structured for modularity, extensibility, and clarity. The architecture separates core logic, theorem implementations, utilities, and user interfaces (CLI/GUI).

## Main Components
- **src/start.jl**: Entry point for running simulations.
- **src/core/app.jl**: Orchestrates simulation setup, execution, and result handling.
- **src/core/theorems/**: Contains submodules for each mathematical model or theorem.
- **tools/**: Scripts for GUI, building, and deployment.

## Design Patterns Used
- **Modularization**: Each theorem/model is a separate module, enabling easy extension.
- **Separation of Concerns**: UI, core logic, and utilities are kept distinct.
- **Factory Pattern**: Used for instantiating models based on user input.
- **Strategy Pattern**: Different simulation strategies can be swapped in/out.

## Extensibility
- New models can be added by creating a new module in `src/core/theorems/` and registering it in the main app logic.

See [modules.md](modules.md) for more details on each component.