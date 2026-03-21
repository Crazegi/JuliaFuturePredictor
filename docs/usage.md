# Usage Guide

## Command-Line Interface (CLI)
- Run simulations using Julia scripts in the `src/` directory.
- Example:
  ```sh
  julia src/start.jl
  ```
- Configure parameters in the relevant source files or via command-line arguments (if supported).

## Graphical User Interface (GUI)
- Launch the GUI (requires Python and PySide6):
  ```sh
  python tools/future_predictor_modern_gui.py
  ```
- Use the GUI to select models, set parameters, and visualize results.

## Output
- Results are saved in the `output/` directory in various formats (CSV, HTML, TXT).

See [output_files.md](output_files.md) for details on output formats.