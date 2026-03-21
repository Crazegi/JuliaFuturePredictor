# Julia Future Predictor & Theorem Playground

A modern, beginner-friendly Julia toolkit for probability, queueing, and simulation experiments. Includes interactive CLI tools, fun Monte Carlo demos, and automated file organization for theorem-related projects.

---

## Features

- **Interactive CLI**: Run probability simulations and queueing models with plain-language prompts or command-line arguments.
- **Modular Theorem Library**: Each major theorem/model is in its own folder for clarity and easy extension.
- **Fun Monte Carlo Zone**: Try the Coupon Collector simulation and see real-world stats for collecting all unique items.
- **Automated File Organizer**: Instantly sort theorem-related files into concept folders.
- **Rich Output**: Every run saves charts, CSVs, summaries, and a beautiful HTML dashboard.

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
├── output/                     # All generated charts, CSVs, and reports
├── Project.toml, Manifest.toml  # Julia environment files
```

---

## Quick Start

### 1. Run the Interactive CLI

```
julia --project=. src/start.jl
```
- Choose a simulation: random walk, viral trend (SIR), or queue wait time.
- Follow the prompts for a beginner-friendly experience.

### 2. Run a Simulation Directly

```
julia --project=. src/start.jl random_walk 25 50 0.49 300 400 42
julia --project=. src/start.jl viral_trend 0.45 0.12 0.99 0.01 0.0 120 0.25
julia --project=. src/start.jl wait_time 3.2 4.5 2 30
julia --project=. src/start.jl markov_chain 0.08 0.20 0.10 200 4000 42
julia --project=. src/start.jl branching_process 0.95 10 50 4000 42
julia --project=. src/start.jl bayesian_update 2.0 2.0 37 21 20000 42
julia --project=. src/start.jl data_ingest data/source.json --format auto
```
- Use `--outdir` and `--name` to customize output folder and file base name.

### Data Ingest Handler
- Supported formats: `.json`, `.xml`, `.csv`, `.tsv`, `.txt`
- Normalizes source input into a consistent CSV schema for downstream theorem analysis.
- Saves summary and HTML report artifacts just like theorem runs.

### 3. Try the Coupon Collector & Organizer

```
julia --project=. src/theorems/collection/coupon_collector_and_theorem_organizer.jl
```
- Simulates the classic coupon collector problem.
- Organizes theorem-related files into concept folders.

### 4. Launch the Python GUI

```
python tools/julia_future_predictor_gui.py
```
- Pick your Julia executable (or leave default if `julia` is on PATH).
- Fill in parameters for Random Walk, Viral Trend, Wait Time, Markov Chain, Branching, Bayesian Updating, or Data Ingest.
- Click run and watch live logs in the GUI.
- Use "Open Output" to jump directly to generated files.

#### GUI Highlights
- Improved styled interface with cleaner layout and stronger visual contrast.
- Built-in output viewer tab:
  - Lists generated files in your output folder.
  - Previews text and CSV files inside the app.
  - Previews PNG/GIF images directly in the app.
  - Shows file metadata (size, modified time, path).
- Quick run naming helper with timestamp button.

#### Build a Windows .exe (Optional)
From the project root in PowerShell:

```
powershell -ExecutionPolicy Bypass -File tools/build_gui_exe.ps1 -Clean
```

After build, the executable is expected at:

```
dist/JuliaFuturePredictorGUI/JuliaFuturePredictorGUI.exe
```

#### Build a Linux Deployment Bundle (Optional)
From the project root on Linux:

```bash
bash tools/build_gui_linux.sh --clean
```

This builds the Linux GUI app folder and a tarball for distribution:

```bash
dist/JuliaFuturePredictorGUI/
dist/JuliaFuturePredictorGUI-linux-x86_64.tar.gz
```

To run on Linux after extraction:

```bash
./dist/JuliaFuturePredictorGUI/JuliaFuturePredictorGUI
```

To install a desktop launcher and icon in your user profile:

```bash
bash tools/install_linux_desktop.sh
```

This installer creates:

```bash
~/.local/opt/JuliaFuturePredictorGUI/
~/.local/share/applications/julia-future-predictor-gui.desktop
~/.local/share/icons/hicolor/scalable/apps/julia_future_predictor_gui.svg
```

---

## Output
- Each run saves:
  - PNG and SVG charts
  - CSV data
  - Summary text
  - Rich HTML dashboard (open in your browser!)
  - All files go to the `output/` folder by default

---

## Extending
- Add new theorems or models as new folders/files under `src/theorems/`.
- Use the existing folder structure as a template for new concepts.

---

## Requirements
- Julia 1.10+
- [Plots.jl](https://github.com/JuliaPlots/Plots.jl), [Statistics](https://docs.julialang.org/en/v1/stdlib/Statistics/), [Random](https://docs.julialang.org/en/v1/stdlib/Random/), [DifferentialEquations.jl](https://github.com/SciML/DifferentialEquations.jl) (see Project.toml)

---

## Quality and Automation
- CI workflow: [ .github/workflows/ci.yml ](.github/workflows/ci.yml)
- Release workflow (tag `v*.*.*`): [ .github/workflows/release.yml ](.github/workflows/release.yml)
- Dependabot updates: [ .github/dependabot.yml ](.github/dependabot.yml)
- CodeQL security scan: [ .github/workflows/codeql.yml ](.github/workflows/codeql.yml)
- Snyk security scan: [ .github/workflows/snyk.yml ](.github/workflows/snyk.yml)
- Security policy: [ SECURITY.md ](SECURITY.md)
- Changelog and semantic versioning baseline: [ CHANGELOG.md ](CHANGELOG.md)
- Julia tests: [ test/runtests.jl ](test/runtests.jl)

Run tests locally:

```bash
julia --project=. -e "using Pkg; Pkg.resolve(); Pkg.instantiate(); Pkg.test()"
```

On Windows, if you hit linker/precompile race errors, use:

```powershell
$env:JULIA_NUM_PRECOMPILE_TASKS='1'
julia --project=. --pkgimages=no -e "using Pkg; Pkg.resolve(); Pkg.instantiate(); Pkg.test()"
```

---

## Visibility
- Marketing/visibility action plan: [ docs/marketing_plan.md ](docs/marketing_plan.md)

---

## License
MIT

---

## Credits
- Created by Cayman and contributors.
- Powered by Julia, for science and fun!
