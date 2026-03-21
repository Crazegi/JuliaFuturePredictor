
# Julia Future Predictor & Theorem Playground

[![CI](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/ci.yml/badge.svg)](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/ci.yml)
[![CodeQL](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/codeql.yml/badge.svg)](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/codeql.yml)
[![Snyk](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/snyk.yml/badge.svg)](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/snyk.yml)
[![Release](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/release.yml/badge.svg)](https://github.com/Crazegi/JuliaFuturePredictor/actions/workflows/release.yml)

A modern, beginner-friendly Julia toolkit for probability, queueing, and simulation experiments. Includes interactive CLI tools, a Python GUI, Monte Carlo demos, and automated file organization for theorem-related projects.

---

## Features

- **Interactive CLI**: Run probability simulations and queueing models with plain-language prompts or command-line arguments.
- **Python GUI**: User-friendly interface for running, visualizing, and managing simulations.
- **Modular Theorem Library**: Each major theorem/model is in its own folder for clarity and easy extension.
- **Monte Carlo Playground**: Try the Coupon Collector, Markov Chain, Random Walk, and more.
- **Automated File Organizer**: Instantly sort theorem-related files into concept folders.
- **Rich Output**: Every run saves charts, CSVs, summaries, and a beautiful HTML dashboard.
- **Extensible**: Add new models or theorems with minimal boilerplate.

---

## Table of Contents

- [Project Structure](#project-structure)
- [Installation](#installation)
- [Quick Start](#quick-start)
- [Usage](#usage)
- [Simulation Modules](#simulation-modules)
- [Python GUI](#python-gui)
- [Output Files](#output-files)
- [Extending](#extending)
- [Requirements](#requirements)
- [Quality and Automation](#quality-and-automation)
- [Troubleshooting](#troubleshooting)
- [FAQ](#faq)
- [License](#license)
- [Credits](#credits)

---

## Project Structure

```
JuliaFuturePredictor/
├── src/
│   ├── start.jl                # Main entrypoint (run this!)
│   ├── core/
│   │   └── app.jl              # CLI logic and simulation dispatcher
│   ├── theorems/
│   │   ├── random_walk/
│   │   │   ├── RandomWalkBoundary.jl
│   │   │   └── GamblersRuin.jl
│   │   ├── epidemic/
│   │   │   └── ViralTrend.jl
│   │   ├── queueing/
│   │   │   └── WaitTimeOracle.jl
│   │   └── collection/
│   │       └── coupon_collector_and_theorem_organizer.jl
│   ├── Coupon_Collector/
│   │   └── temp_validate_coupon.jl
│   └── tools/
├── tools/
│   ├── future_predictor_modern_gui.py # Python GUI
│   ├── build_gui_exe.ps1              # Windows GUI builder
│   ├── build_gui_linux.sh             # Linux GUI builder
│   ├── install_linux_desktop.sh       # Linux desktop integration
│   └── linux/
├── output/                     # All generated charts, CSVs, and reports
├── Project.toml, Manifest.toml  # Julia environment files
├── README.md
└── docs/                       # Documentation (deep dives, guides, etc.)
```

---

## Installation

### Prerequisites
- Julia (1.8+ recommended)
- (Optional) Python 3.x for GUI
- Git

### Steps
1. Clone the repository:
  ```sh
  git clone https://github.com/Crazegi/JuliaFuturePredictor.git
  cd JuliaFuturePredictor
  ```
2. Install Julia dependencies:
  ```julia
  import Pkg; Pkg.instantiate()
  ```
3. (Optional) Set up Python GUI:
  ```sh
  pip install PySide6
  ```

---

## Quick Start

### 1. Run the Interactive CLI
```sh
julia src/start.jl
```
- Follow the prompts to select a simulation and enter parameters.

### 2. Run a Simulation Directly
```sh
julia --project=. src/start.jl markov_chain 0.08 0.20 0.10 200 4000 42
```
- See `src/core/app.jl` for all available commands and options.
- For maximum CPU usage, run with `--threads auto`.

```sh
julia --threads auto --project=. src/start.jl markov_chain 0.08 0.20 0.10 200 4000 42
```

```sh
julia --threads auto --project=. src/start.jl markov_chain 0.08 0.20 0.10 200 4000 42 --perf
```

### 3. Try the Coupon Collector & Organizer
```sh
julia --project=. src/start.jl coupon_collector 50 1000 42
```

### 4. Launch the Python GUI
```sh
python tools/future_predictor_modern_gui.py
```
- Pick your Julia executable (or leave default if `julia` is on PATH).
- Fill in parameters for Random Walk, Viral Trend, Wait Time, Markov Chain, Branching, Bayesian Updating, or Data Ingest.
- Fill in parameters for Random Walk, Viral Trend, Wait Time, Markov Chain, Branching, Bayesian Updating, Data Ingest, or Secretary Theorem.
- Click run and watch live logs in the GUI.
- Use "Open Output" to jump directly to generated files.

#### GUI Highlights
- Clean, styled interface with output viewer tab
- Previews text, CSV, PNG, GIF files
- Quick run naming helper with timestamp

#### Build a Windows .exe (Optional)
```sh
powershell -ExecutionPolicy Bypass -File tools/build_gui_exe.ps1 -Clean
```

#### Build a Linux Deployment Bundle (Optional)
```sh
bash tools/build_gui_linux.sh --clean
```

---

## Usage

- Use the CLI or GUI to run simulations.
- Output files are saved in `output/` (CSV, HTML, TXT, PNG, SVG).
- See [docs/usage.md](docs/usage.md) for advanced usage and automation.

---

## Simulation Modules

- **Random Walk**: Simulates stepwise movement with boundaries.
- **Markov Chain**: 2-state chain, tracks convergence to stationary probabilities.
- **Branching Process**: Galton-Watson extinction/growth.
- **Viral Trend**: SIR model for trend spread/fade.
- **Queueing**: Wait time and queue length models.
- **Coupon Collector**: Monte Carlo for collecting all unique items.
- **Bayesian Update**: Beta-Binomial updating with diagnostics.
- **Data Ingest**: Normalize external data (JSON/XML/CSV/TSV/TXT) to CSV/report.
- **Secretary Theorem**: Optimal stopping with finite-N exact curve and 37% rule validation.

See [docs/modules.md](docs/modules.md) for file locations and details.

---

## Python GUI

- Located at `tools/future_predictor_modern_gui.py`
- Requires Python 3.x and PySide6
- Supports all major simulation modules
- Output viewer tab for quick access to results
- Build scripts for Windows and Linux deployment

---

## Output Files

- Each run saves:
  - PNG and SVG charts
  - CSV data
  - Summary text
  - Rich HTML dashboard (open in your browser!)
  - All files go to the `output/` folder by default

See [docs/output_files.md](docs/output_files.md) for details.

---

## Extending

- Add new theorems or models as new folders/files under `src/theorems/`.
- Use the existing folder structure as a template for new concepts.
- Register new modules in `src/core/app.jl`.

### Experimental Runtime Upgrades

- Go batch runner: `experimental/go-runner/`
- C++/CUDA acceleration scaffold: `experimental/cpp-cuda/`

These are optional tracks for teams that want orchestration in Go and native acceleration with C++/CUDA.

---

## Requirements

- Julia 1.10+
- [Plots.jl](https://github.com/JuliaPlots/Plots.jl), [Statistics](https://docs.julialang.org/en/v1/stdlib/Statistics/), [Random](https://docs.julialang.org/en/v1/stdlib/Random/), [DifferentialEquations.jl](https://github.com/SciML/DifferentialEquations.jl) (see Project.toml)
- Python 3.x and PySide6 (for GUI)

---

## Quality and Automation

- Automated file organization for outputs and theorem modules
- Modular codebase with clear separation of concerns
- Well-documented with deep-dive docs in `docs/`
- CI validates Julia tests plus modern GUI startup self-test
- New contributor quick-start in `docs/onboarding.md`
- [CHANGELOG.md](CHANGELOG.md) and [Project.toml](Project.toml) for versioning

---

## Troubleshooting

- If you encounter issues, check the [FAQ](docs/faq.md) and [docs/installation.md](docs/installation.md)
- For GUI issues, ensure Python and PySide6 are installed and the correct Julia executable is selected
- For simulation errors, check input parameters and see CLI/GUI logs

---

## FAQ

See [docs/faq.md](docs/faq.md) for common questions and answers.

---

## License

MIT

---

## Credits

- Created by Cayman and contributors.
- Powered by Julia, for science and fun!

---

## Badges

![Julia](https://img.shields.io/badge/Julia-1.10%2B-blueviolet)
![Python](https://img.shields.io/badge/Python-3.x-blue)
![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)

---

## Advanced Usage & Deep Dives

- See `docs/` for architecture, code walkthroughs, data structures, onboarding, and runtime experiments.
- [docs/deepdive_architecture.md](docs/deepdive_architecture.md)
- [docs/deepdive_code_walkthrough.md](docs/deepdive_code_walkthrough.md)
- [docs/deepdive_data_structures.md](docs/deepdive_data_structures.md)
- [docs/onboarding.md](docs/onboarding.md)
- [docs/experimental_runtimes.md](docs/experimental_runtimes.md)

---

## Local Validation

```sh
julia --project=. -e "using Pkg; Pkg.instantiate(); Pkg.test()"
python tools/future_predictor_modern_gui.py --self-test
```

On Windows, if you hit linker or precompile race issues:

```powershell
$env:JULIA_NUM_PRECOMPILE_TASKS='1'
julia --project=. --pkgimages=no -e "using Pkg; Pkg.instantiate(); Pkg.test()"
```

---

## Visibility
- Marketing/visibility action plan: [docs/marketing_plan.md](docs/marketing_plan.md)
