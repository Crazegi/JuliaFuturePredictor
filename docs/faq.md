# Frequently Asked Questions (FAQ)

**Q: What is JuliaFuturePredictor?**
A: A modular toolkit for simulating and analyzing stochastic processes and related theorems.

**Q: How do I add a new model?**
A: Create a new module in `src/core/theorems/` and update the main application logic.

**Q: Can I use the GUI without Python?**
A: No, the GUI requires Python and PySide6.

**Q: Where are results saved?**
A: In the `output/` directory.

**Q: Can I run multiple theorem jobs without writing Julia code?**
A: Yes. Use the YAML scenario DSL command: `julia --project=. src/start.jl scenario <scenario_file.yaml>`. Add `--continue-on-error` if you want the batch to keep running after a failed run. Example files are in `examples/scenarios/`.

**Q: How do I contribute?**
A: See [contributing.md](contributing.md).