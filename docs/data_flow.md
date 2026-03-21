# Data Flow and File Structure

## Directory Layout
- **src/**: Source code for all models, theorems, and application logic
- **tools/**: Scripts and utilities (GUI, build scripts)
- **output/**: Generated output files (CSV, HTML, TXT)
- **docs/**: Documentation

## Data Flow
1. User configures and runs a simulation (CLI or GUI)
2. Model logic executes (see `src/`)
3. Results are written to `output/` in various formats
4. User analyzes results or visualizes them via GUI or external tools

See [output_files.md](output_files.md) for output details.