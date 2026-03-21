import os
import queue
import shutil
import subprocess
import sys
import threading
import tkinter as tk
from pathlib import Path
from tkinter import filedialog, messagebox, ttk


class FuturePredictorGUI:
    def __init__(self, root: tk.Tk) -> None:
        self.root = root
        self.root.title("Julia Future Predictor GUI")
        self.root.geometry("1020x760")
        self.root.minsize(900, 680)

        self.repo_root = Path(__file__).resolve().parent.parent
        self.start_script = self.repo_root / "src" / "start.jl"
        self.log_queue: queue.Queue[str] = queue.Queue()
        self.process: subprocess.Popen[str] | None = None
        self.worker_thread: threading.Thread | None = None

        self.julia_var = tk.StringVar(value=self._detect_julia())
        self.outdir_var = tk.StringVar(value=str(self.repo_root / "output"))
        self.name_var = tk.StringVar(value="")

        self._build_ui()
        self._poll_log_queue()

    def _detect_julia(self) -> str:
        # Prefer system-installed julia, but allow user override in the GUI.
        detected = shutil.which("julia")
        return detected if detected else "julia"

    def _build_ui(self) -> None:
        self.root.columnconfigure(0, weight=1)
        self.root.rowconfigure(2, weight=1)

        header = ttk.Frame(self.root, padding=12)
        header.grid(row=0, column=0, sticky="ew")
        header.columnconfigure(1, weight=1)

        ttk.Label(header, text="Julia executable").grid(row=0, column=0, sticky="w")
        ttk.Entry(header, textvariable=self.julia_var).grid(row=0, column=1, sticky="ew", padx=(8, 8))
        ttk.Button(header, text="Browse", command=self._browse_julia).grid(row=0, column=2, sticky="ew")

        ttk.Label(header, text="Output folder").grid(row=1, column=0, sticky="w", pady=(8, 0))
        ttk.Entry(header, textvariable=self.outdir_var).grid(row=1, column=1, sticky="ew", padx=(8, 8), pady=(8, 0))
        ttk.Button(header, text="Browse", command=self._browse_outdir).grid(row=1, column=2, sticky="ew", pady=(8, 0))

        ttk.Label(header, text="Run name (optional)").grid(row=2, column=0, sticky="w", pady=(8, 0))
        ttk.Entry(header, textvariable=self.name_var).grid(row=2, column=1, sticky="ew", padx=(8, 8), pady=(8, 0))
        ttk.Button(header, text="Open Output", command=self._open_output_folder).grid(row=2, column=2, sticky="ew", pady=(8, 0))

        body = ttk.Notebook(self.root)
        body.grid(row=1, column=0, sticky="nsew", padx=12)

        self.random_walk_vars = {
            "start_level": tk.StringVar(value="25"),
            "target_level": tk.StringVar(value="50"),
            "up_step_probability": tk.StringVar(value="0.49"),
            "number_of_simulations": tk.StringVar(value="300"),
            "max_steps_per_simulation": tk.StringVar(value="400"),
            "random_seed": tk.StringVar(value="20260320"),
        }
        self.viral_vars = {
            "spread_rate": tk.StringVar(value="0.45"),
            "recovery_rate": tk.StringVar(value="0.12"),
            "start_susceptible": tk.StringVar(value="0.99"),
            "start_infected": tk.StringVar(value="0.01"),
            "start_recovered": tk.StringVar(value="0.0"),
            "days_to_simulate": tk.StringVar(value="120"),
            "time_step_days": tk.StringVar(value="0.25"),
        }
        self.wait_vars = {
            "arrivals_per_time_unit": tk.StringVar(value="3.2"),
            "service_per_server_per_time_unit": tk.StringVar(value="4.5"),
            "number_of_servers": tk.StringVar(value="2"),
            "max_people_to_plot": tk.StringVar(value="30"),
        }

        rw_tab = ttk.Frame(body, padding=10)
        vt_tab = ttk.Frame(body, padding=10)
        wt_tab = ttk.Frame(body, padding=10)

        body.add(rw_tab, text="Random Walk")
        body.add(vt_tab, text="Viral Trend")
        body.add(wt_tab, text="Wait Time")

        self._build_form(rw_tab, self.random_walk_vars)
        self._build_form(vt_tab, self.viral_vars)
        self._build_form(wt_tab, self.wait_vars)

        actions = ttk.Frame(self.root, padding=(12, 10))
        actions.grid(row=2, column=0, sticky="ew")
        actions.columnconfigure(0, weight=1)

        self.status_var = tk.StringVar(value="Ready.")
        ttk.Label(actions, textvariable=self.status_var).grid(row=0, column=0, sticky="w")

        btns = ttk.Frame(actions)
        btns.grid(row=0, column=1, sticky="e")

        self.run_rw_btn = ttk.Button(btns, text="Run Random Walk", command=self._run_random_walk)
        self.run_vt_btn = ttk.Button(btns, text="Run Viral Trend", command=self._run_viral_trend)
        self.run_wt_btn = ttk.Button(btns, text="Run Wait Time", command=self._run_wait_time)
        self.stop_btn = ttk.Button(btns, text="Stop", command=self._stop_run)

        self.run_rw_btn.grid(row=0, column=0, padx=(0, 6))
        self.run_vt_btn.grid(row=0, column=1, padx=(0, 6))
        self.run_wt_btn.grid(row=0, column=2, padx=(0, 6))
        self.stop_btn.grid(row=0, column=3)

        log_frame = ttk.LabelFrame(self.root, text="Run Log", padding=10)
        log_frame.grid(row=3, column=0, sticky="nsew", padx=12, pady=(0, 12))
        self.root.rowconfigure(3, weight=1)
        log_frame.columnconfigure(0, weight=1)
        log_frame.rowconfigure(0, weight=1)

        self.log_text = tk.Text(log_frame, wrap="word", height=18)
        log_scroll = ttk.Scrollbar(log_frame, orient="vertical", command=self.log_text.yview)
        self.log_text.configure(yscrollcommand=log_scroll.set)

        self.log_text.grid(row=0, column=0, sticky="nsew")
        log_scroll.grid(row=0, column=1, sticky="ns")

    def _build_form(self, parent: ttk.Frame, fields: dict[str, tk.StringVar]) -> None:
        parent.columnconfigure(1, weight=1)
        for idx, (label, var) in enumerate(fields.items()):
            ttk.Label(parent, text=label).grid(row=idx, column=0, sticky="w", pady=4)
            ttk.Entry(parent, textvariable=var).grid(row=idx, column=1, sticky="ew", pady=4, padx=(8, 0))

    def _browse_julia(self) -> None:
        selected = filedialog.askopenfilename(title="Select Julia Executable")
        if selected:
            self.julia_var.set(selected)

    def _browse_outdir(self) -> None:
        selected = filedialog.askdirectory(title="Select Output Folder")
        if selected:
            self.outdir_var.set(selected)

    def _open_output_folder(self) -> None:
        outdir = Path(self.outdir_var.get()).expanduser()
        outdir.mkdir(parents=True, exist_ok=True)
        if sys.platform.startswith("win"):
            os.startfile(outdir)  # type: ignore[attr-defined]
            return
        if sys.platform == "darwin":
            subprocess.Popen(["open", str(outdir)])
            return
        subprocess.Popen(["xdg-open", str(outdir)])

    def _append_log(self, text: str) -> None:
        self.log_text.insert("end", text)
        self.log_text.see("end")

    def _poll_log_queue(self) -> None:
        try:
            while True:
                line = self.log_queue.get_nowait()
                self._append_log(line)
        except queue.Empty:
            pass
        self.root.after(100, self._poll_log_queue)

    def _build_base_command(self) -> list[str]:
        julia_cmd = self.julia_var.get().strip()
        if not julia_cmd:
            raise ValueError("Julia executable is required.")

        if not self.start_script.exists():
            raise FileNotFoundError(f"Missing script: {self.start_script}")

        command = [
            julia_cmd,
            "--project=.",
            str(self.start_script),
        ]
        return command

    def _output_flags(self) -> list[str]:
        flags: list[str] = []
        outdir = self.outdir_var.get().strip()
        run_name = self.name_var.get().strip()

        if outdir:
            flags.extend(["--outdir", outdir])
        if run_name:
            flags.extend(["--name", run_name])
        return flags

    def _run_random_walk(self) -> None:
        args = [
            "random_walk",
            self.random_walk_vars["start_level"].get().strip(),
            self.random_walk_vars["target_level"].get().strip(),
            self.random_walk_vars["up_step_probability"].get().strip(),
            self.random_walk_vars["number_of_simulations"].get().strip(),
            self.random_walk_vars["max_steps_per_simulation"].get().strip(),
            self.random_walk_vars["random_seed"].get().strip(),
        ]
        self._start_run(args + self._output_flags(), "random_walk")

    def _run_viral_trend(self) -> None:
        args = [
            "viral_trend",
            self.viral_vars["spread_rate"].get().strip(),
            self.viral_vars["recovery_rate"].get().strip(),
            self.viral_vars["start_susceptible"].get().strip(),
            self.viral_vars["start_infected"].get().strip(),
            self.viral_vars["start_recovered"].get().strip(),
            self.viral_vars["days_to_simulate"].get().strip(),
            self.viral_vars["time_step_days"].get().strip(),
        ]
        self._start_run(args + self._output_flags(), "viral_trend")

    def _run_wait_time(self) -> None:
        args = [
            "wait_time",
            self.wait_vars["arrivals_per_time_unit"].get().strip(),
            self.wait_vars["service_per_server_per_time_unit"].get().strip(),
            self.wait_vars["number_of_servers"].get().strip(),
            self.wait_vars["max_people_to_plot"].get().strip(),
        ]
        self._start_run(args + self._output_flags(), "wait_time")

    def _set_running_state(self, running: bool) -> None:
        state = "disabled" if running else "normal"
        self.run_rw_btn.configure(state=state)
        self.run_vt_btn.configure(state=state)
        self.run_wt_btn.configure(state=state)
        self.stop_btn.configure(state="normal" if running else "disabled")

    def _start_run(self, sim_args: list[str], label: str) -> None:
        if self.process is not None:
            messagebox.showwarning("Run in Progress", "A simulation is already running. Stop it first.")
            return

        if any(arg == "" for arg in sim_args):
            messagebox.showerror("Missing Input", "Please fill all simulation fields before running.")
            return

        try:
            command = self._build_base_command() + sim_args
        except Exception as exc:  # noqa: BLE001
            messagebox.showerror("Configuration Error", str(exc))
            return

        self.status_var.set(f"Running {label}...")
        self._append_log(f"\n$ {' '.join(command)}\n")
        self._set_running_state(True)

        self.worker_thread = threading.Thread(target=self._run_process, args=(command, label), daemon=True)
        self.worker_thread.start()

    def _run_process(self, command: list[str], label: str) -> None:
        try:
            self.process = subprocess.Popen(
                command,
                cwd=str(self.repo_root),
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                text=True,
                bufsize=1,
            )

            assert self.process.stdout is not None
            for line in self.process.stdout:
                self.log_queue.put(line)

            exit_code = self.process.wait()
            if exit_code == 0:
                self.log_queue.put(f"\n{label} finished successfully.\n")
                self.root.after(0, lambda: self.status_var.set(f"{label} finished successfully."))
            else:
                self.log_queue.put(f"\n{label} failed with exit code {exit_code}.\n")
                self.root.after(0, lambda: self.status_var.set(f"{label} failed."))

        except FileNotFoundError:
            self.log_queue.put("\nCould not launch Julia. Check your Julia executable path.\n")
            self.root.after(0, lambda: self.status_var.set("Julia executable not found."))
        except Exception as exc:  # noqa: BLE001
            self.log_queue.put(f"\nUnexpected error: {exc}\n")
            self.root.after(0, lambda: self.status_var.set("Run failed due to unexpected error."))
        finally:
            self.process = None
            self.root.after(0, lambda: self._set_running_state(False))

    def _stop_run(self) -> None:
        if self.process is None:
            return
        self.process.terminate()
        self.log_queue.put("\nRequested stop. Waiting for process to exit...\n")
        self.status_var.set("Stopping current run...")


def main() -> None:
    root = tk.Tk()
    try:
        style = ttk.Style(root)
        if "vista" in style.theme_names():
            style.theme_use("vista")
    except Exception:
        pass

    app = FuturePredictorGUI(root)
    app._set_running_state(False)
    root.mainloop()


if __name__ == "__main__":
    main()
