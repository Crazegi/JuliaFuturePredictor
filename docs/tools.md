# Tools and Utilities

## GUI
- **tools/future_predictor_modern_gui.py**: Python-based modern GUI for running and visualizing simulations
- **tools/build_gui_exe.ps1**: PowerShell script to build a Windows executable for the GUI
- **tools/build_gui_linux.sh**: Shell script to build a Linux executable for the GUI
- **tools/install_linux_desktop.sh**: Installs Linux desktop integration
- **tools/linux/JuliaFuturePredictorGUI.desktop.in**: Linux desktop entry template

## Output Analysis
- Output files in `output/` can be analyzed with external tools (Excel, Python, R, etc.)

## Experimental Language Upgrades
- `experimental/go-runner/`: Go HTTP service for batch orchestration of Julia runs
- `experimental/cpp-cuda/`: C++ static library with optional CUDA path for acceleration

These modules are intentionally isolated so they can evolve without disrupting the primary Julia + Python workflow.

See [output_files.md](output_files.md) for output file details.