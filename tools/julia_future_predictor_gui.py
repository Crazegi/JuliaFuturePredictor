import os
import queue
import shutil
import subprocess
import sys
import threading
import tkinter as tk
from datetime import datetime
from pathlib import Path
from tkinter import filedialog, messagebox, ttk


class ToolTip:
    def __init__(self, widget: tk.Widget, text: str) -> None:
        self.widget = widget
        self.text = text
        self.tip_window: tk.Toplevel | None = None
        self.widget.bind("<Enter>", self._show)
        self.widget.bind("<Leave>", self._hide)

    def _show(self, _event: tk.Event[tk.Misc]) -> None:
        if self.tip_window is not None:
            return
        x = self.widget.winfo_rootx() + 16
        y = self.widget.winfo_rooty() + self.widget.winfo_height() + 6

        self.tip_window = tk.Toplevel(self.widget)
        self.tip_window.wm_overrideredirect(True)
        self.tip_window.wm_geometry(f"+{x}+{y}")

        label = tk.Label(
            self.tip_window,
            text=self.text,
            justify="left",
            bg="#1f2937",
            fg="#f8fafc",
            relief="solid",
            borderwidth=1,
            font=("Calibri", 9),
            padx=8,
            pady=6,
        )
        label.pack()

    def _hide(self, _event: tk.Event[tk.Misc]) -> None:
        if self.tip_window is not None:
            self.tip_window.destroy()
            self.tip_window = None


class FuturePredictorGUI:
    def __init__(self, root: tk.Tk) -> None:
        self.root = root
        self.root.title("Julia Future Predictor GUI")
        self.root.geometry("1120x800")
        self.root.minsize(900, 680)
        self.root.configure(bg="#f5f6f8")

        self.repo_root = Path(__file__).resolve().parent.parent
        self.start_script = self.repo_root / "src" / "start.jl"
        self.log_queue: queue.Queue[str] = queue.Queue()
        self.process: subprocess.Popen[str] | None = None
        self.worker_thread: threading.Thread | None = None
        self.preview_image: tk.PhotoImage | None = None
        self.output_files: list[Path] = []

        self.julia_var = tk.StringVar(value=self._detect_julia())
        self.outdir_var = tk.StringVar(value=str(self.repo_root / "output"))
        self.name_var = tk.StringVar(value="")
        self.output_selected_var = tk.StringVar(value="No file selected.")
        self.status_var = tk.StringVar(value="Ready.")

        self._configure_style()
        self._build_ui()
        self._poll_log_queue()
        self._refresh_output_files()

    def _configure_style(self) -> None:
        style = ttk.Style(self.root)
        if "clam" in style.theme_names():
            style.theme_use("clam")

        style.configure("App.TFrame", background="#f5f6f8")
        style.configure("Card.TFrame", background="#ffffff")
        style.configure("Header.TLabel", background="#f5f6f8", foreground="#1d2a44", font=("Calibri", 20, "bold"))
        style.configure("Hint.TLabel", background="#f5f6f8", foreground="#5d6572", font=("Calibri", 11))
        style.configure("Field.TLabel", background="#ffffff", foreground="#1f2937", font=("Calibri", 11, "bold"))
        style.configure("Status.TLabel", background="#f5f6f8", foreground="#334155", font=("Calibri", 11, "bold"))
        style.configure("Valid.TLabel", background="#ffffff", foreground="#166534", font=("Calibri", 10, "bold"))
        style.configure("Error.TLabel", background="#ffffff", foreground="#b91c1c", font=("Calibri", 10, "bold"))
        style.configure("Accent.TButton", foreground="#ffffff", background="#0f766e", font=("Calibri", 10, "bold"), padding=8)
        style.map("Accent.TButton", background=[("active", "#0b615b"), ("disabled", "#9ca3af")])
        style.configure("Warn.TButton", foreground="#ffffff", background="#b42318", font=("Calibri", 10, "bold"), padding=8)
        style.map("Warn.TButton", background=[("active", "#8f1b13"), ("disabled", "#9ca3af")])
        style.configure("TNotebook", background="#f5f6f8", borderwidth=0)
        style.configure("TNotebook.Tab", font=("Calibri", 10, "bold"), padding=(12, 8))
        style.configure("TLabelframe", background="#ffffff")
        style.configure("TLabelframe.Label", background="#ffffff", foreground="#1f2937", font=("Calibri", 10, "bold"))

    def _detect_julia(self) -> str:
        detected = shutil.which("julia")
        return detected if detected else "julia"

    def _build_ui(self) -> None:
        self.root.columnconfigure(0, weight=1)
        self.root.rowconfigure(4, weight=1)

        header = ttk.Frame(self.root, padding=(14, 12, 14, 0), style="App.TFrame")
        header.grid(row=0, column=0, sticky="ew")
        ttk.Label(header, text="Julia Future Predictor", style="Header.TLabel").grid(row=0, column=0, sticky="w")
        ttk.Label(
            header,
            text="Python control center for random walk, viral trend, and queue experiments",
            style="Hint.TLabel",
        ).grid(row=1, column=0, sticky="w", pady=(2, 0))

        controls = ttk.Frame(self.root, padding=12, style="Card.TFrame")
        controls.grid(row=1, column=0, sticky="ew", padx=12, pady=(8, 10))
        controls.columnconfigure(1, weight=1)

        ttk.Label(controls, text="Julia executable", style="Field.TLabel").grid(row=0, column=0, sticky="w")
        ttk.Entry(controls, textvariable=self.julia_var).grid(row=0, column=1, sticky="ew", padx=(8, 8))
        ttk.Button(controls, text="Browse", command=self._browse_julia).grid(row=0, column=2, sticky="ew")

        ttk.Label(controls, text="Output folder", style="Field.TLabel").grid(row=1, column=0, sticky="w", pady=(8, 0))
        ttk.Entry(controls, textvariable=self.outdir_var).grid(row=1, column=1, sticky="ew", padx=(8, 8), pady=(8, 0))
        ttk.Button(controls, text="Browse", command=self._browse_outdir).grid(row=1, column=2, sticky="ew", pady=(8, 0))

        ttk.Label(controls, text="Run name (optional)", style="Field.TLabel").grid(row=2, column=0, sticky="w", pady=(8, 0))
        ttk.Entry(controls, textvariable=self.name_var).grid(row=2, column=1, sticky="ew", padx=(8, 8), pady=(8, 0))
        quick = ttk.Frame(controls, style="Card.TFrame")
        quick.grid(row=2, column=2, sticky="ew", pady=(8, 0))
        ttk.Button(quick, text="Use Timestamp", command=self._set_timestamp_name).grid(row=0, column=0, padx=(0, 6))
        ttk.Button(quick, text="Open Output", command=self._open_output_folder).grid(row=0, column=1)

        model_tabs = ttk.Notebook(self.root)
        model_tabs.grid(row=2, column=0, sticky="ew", padx=12)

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
        self.markov_vars = {
            "p01": tk.StringVar(value="0.08"),
            "p10": tk.StringVar(value="0.20"),
            "start_state1_probability": tk.StringVar(value="0.10"),
            "number_of_steps": tk.StringVar(value="200"),
            "number_of_paths": tk.StringVar(value="4000"),
            "random_seed": tk.StringVar(value="20260320"),
        }
        self.branching_vars = {
            "offspring_mean": tk.StringVar(value="0.95"),
            "start_population": tk.StringVar(value="10"),
            "number_of_generations": tk.StringVar(value="50"),
            "number_of_lineages": tk.StringVar(value="4000"),
            "random_seed": tk.StringVar(value="20260320"),
        }
        self.bayesian_vars = {
            "prior_alpha": tk.StringVar(value="2.0"),
            "prior_beta": tk.StringVar(value="2.0"),
            "observed_successes": tk.StringVar(value="37"),
            "observed_failures": tk.StringVar(value="21"),
            "posterior_samples": tk.StringVar(value="20000"),
            "random_seed": tk.StringVar(value="20260320"),
        }
        self.data_vars = {
            "input_file_path": tk.StringVar(value=""),
            "format": tk.StringVar(value="auto"),
        }
        self.secretary_vars = {
            "number_of_candidates": tk.StringVar(value="100"),
            "number_of_trials": tk.StringVar(value="30000"),
            "random_seed": tk.StringVar(value="20260320"),
        }
        self.markov_validation_var = tk.StringVar(value="")
        self.markov_validation_style = tk.StringVar(value="Valid.TLabel")
        self.markov_tooltips: list[ToolTip] = []

        rw_tab = ttk.Frame(model_tabs, padding=10)
        vt_tab = ttk.Frame(model_tabs, padding=10)
        wt_tab = ttk.Frame(model_tabs, padding=10)
        mk_tab = ttk.Frame(model_tabs, padding=10)
        bp_tab = ttk.Frame(model_tabs, padding=10)
        bu_tab = ttk.Frame(model_tabs, padding=10)
        di_tab = ttk.Frame(model_tabs, padding=10)
        st_tab = ttk.Frame(model_tabs, padding=10)
        model_tabs.add(rw_tab, text="Random Walk")
        model_tabs.add(vt_tab, text="Viral Trend")
        model_tabs.add(wt_tab, text="Wait Time")
        model_tabs.add(mk_tab, text="Markov Chain")
        model_tabs.add(bp_tab, text="Branching")
        model_tabs.add(bu_tab, text="Bayesian")
        model_tabs.add(di_tab, text="Data Ingest")
        model_tabs.add(st_tab, text="Secretary")

        self._build_form(rw_tab, self.random_walk_vars)
        self._build_form(vt_tab, self.viral_vars)
        self._build_form(wt_tab, self.wait_vars)
        self._build_markov_form(mk_tab)
        self._build_form(bp_tab, self.branching_vars)
        self._build_form(bu_tab, self.bayesian_vars)
        self._build_data_ingest_form(di_tab)
        self._build_form(st_tab, self.secretary_vars)

        actions = ttk.Frame(self.root, padding=(12, 10), style="App.TFrame")
        actions.grid(row=3, column=0, sticky="ew")
        actions.columnconfigure(0, weight=1)
        ttk.Label(actions, textvariable=self.status_var, style="Status.TLabel").grid(row=0, column=0, sticky="w")

        btns = ttk.Frame(actions, style="App.TFrame")
        btns.grid(row=0, column=1, sticky="e")
        self.run_rw_btn = ttk.Button(btns, text="Run Random Walk", command=self._run_random_walk, style="Accent.TButton")
        self.run_vt_btn = ttk.Button(btns, text="Run Viral Trend", command=self._run_viral_trend, style="Accent.TButton")
        self.run_wt_btn = ttk.Button(btns, text="Run Wait Time", command=self._run_wait_time, style="Accent.TButton")
        self.run_mk_btn = ttk.Button(btns, text="Run Markov Chain", command=self._run_markov_chain, style="Accent.TButton")
        self.run_bp_btn = ttk.Button(btns, text="Run Branching", command=self._run_branching_process, style="Accent.TButton")
        self.run_bu_btn = ttk.Button(btns, text="Run Bayesian", command=self._run_bayesian_update, style="Accent.TButton")
        self.run_di_btn = ttk.Button(btns, text="Run Data Ingest", command=self._run_data_ingest, style="Accent.TButton")
        self.run_st_btn = ttk.Button(btns, text="Run Secretary", command=self._run_secretary_theorem, style="Accent.TButton")
        self.stop_btn = ttk.Button(btns, text="Stop", command=self._stop_run, style="Warn.TButton")
        self.run_rw_btn.grid(row=0, column=0, padx=(0, 6))
        self.run_vt_btn.grid(row=0, column=1, padx=(0, 6))
        self.run_wt_btn.grid(row=0, column=2, padx=(0, 6))
        self.run_mk_btn.grid(row=0, column=3, padx=(0, 6))
        self.run_bp_btn.grid(row=0, column=4, padx=(0, 6))
        self.run_bu_btn.grid(row=0, column=5, padx=(0, 6))
        self.run_di_btn.grid(row=0, column=6, padx=(0, 6))
        self.run_st_btn.grid(row=0, column=7, padx=(0, 6))
        self.stop_btn.grid(row=0, column=8)

        lower_tabs = ttk.Notebook(self.root)
        lower_tabs.grid(row=4, column=0, sticky="nsew", padx=12, pady=(0, 12))

        log_tab = ttk.Frame(lower_tabs, padding=8, style="Card.TFrame")
        out_tab = ttk.Frame(lower_tabs, padding=8, style="Card.TFrame")
        lower_tabs.add(log_tab, text="Run Log")
        lower_tabs.add(out_tab, text="Output Viewer")
        self._build_log_tab(log_tab)
        self._build_output_tab(out_tab)

    def _build_form(self, parent: ttk.Frame, fields: dict[str, tk.StringVar]) -> None:
        parent.columnconfigure(1, weight=1)
        for idx, (label, var) in enumerate(fields.items()):
            pretty = label.replace("_", " ").capitalize()
            ttk.Label(parent, text=pretty).grid(row=idx, column=0, sticky="w", pady=4)
            ttk.Entry(parent, textvariable=var).grid(row=idx, column=1, sticky="ew", pady=4, padx=(8, 0))

    def _build_markov_form(self, parent: ttk.Frame) -> None:
        parent.columnconfigure(1, weight=1)
        tips = {
            "p01": "Probability of transition from state 0 to state 1 per step. Must be in [0,1].",
            "p10": "Probability of transition from state 1 to state 0 per step. Must be in [0,1].",
            "start_state1_probability": "Initial probability of being in state 1. Must be in [0,1].",
            "number_of_steps": "Number of Markov time steps to simulate. Must be > 0.",
            "number_of_paths": "Independent Monte Carlo paths used for empirical convergence. Must be > 0.",
            "random_seed": "Deterministic random seed for reproducibility.",
        }

        for idx, (label, var) in enumerate(self.markov_vars.items()):
            pretty = label.replace("_", " ").capitalize()
            lab = ttk.Label(parent, text=pretty)
            lab.grid(row=idx, column=0, sticky="w", pady=4)
            entry = ttk.Entry(parent, textvariable=var)
            entry.grid(row=idx, column=1, sticky="ew", pady=4, padx=(8, 0))
            entry.bind("<KeyRelease>", self._validate_markov_inputs)
            entry.bind("<FocusOut>", self._validate_markov_inputs)

            self.markov_tooltips.append(ToolTip(lab, tips[label]))
            self.markov_tooltips.append(ToolTip(entry, tips[label]))

        self.markov_validation_label = ttk.Label(
            parent,
            textvariable=self.markov_validation_var,
            style="Valid.TLabel",
        )
        self.markov_validation_label.grid(row=len(self.markov_vars), column=0, columnspan=2, sticky="w", pady=(8, 2))
        self._validate_markov_inputs()

    def _build_data_ingest_form(self, parent: ttk.Frame) -> None:
        parent.columnconfigure(1, weight=1)

        ttk.Label(parent, text="Input file path").grid(row=0, column=0, sticky="w", pady=4)
        ttk.Entry(parent, textvariable=self.data_vars["input_file_path"]).grid(row=0, column=1, sticky="ew", pady=4, padx=(8, 8))
        ttk.Button(parent, text="Browse", command=self._browse_data_file).grid(row=0, column=2, sticky="ew", pady=4)

        ttk.Label(parent, text="Format").grid(row=1, column=0, sticky="w", pady=4)
        format_combo = ttk.Combobox(
            parent,
            textvariable=self.data_vars["format"],
            values=["auto", "json", "xml", "csv", "tsv", "txt"],
            state="readonly",
        )
        format_combo.grid(row=1, column=1, sticky="w", pady=4, padx=(8, 0))

        ttk.Label(
            parent,
            text="Use auto to infer from extension. Output becomes normalized CSV + report.",
            style="Hint.TLabel",
        ).grid(row=2, column=0, columnspan=3, sticky="w", pady=(8, 0))

    def _as_float(self, text: str, field: str) -> float:
        try:
            return float(text)
        except ValueError as exc:
            raise ValueError(f"{field} must be a decimal number") from exc

    def _as_int(self, text: str, field: str) -> int:
        try:
            return int(text)
        except ValueError as exc:
            raise ValueError(f"{field} must be an integer") from exc

    def _markov_values_valid(self) -> tuple[bool, str]:
        try:
            p01 = self._as_float(self.markov_vars["p01"].get().strip(), "p01")
            p10 = self._as_float(self.markov_vars["p10"].get().strip(), "p10")
            start_p1 = self._as_float(self.markov_vars["start_state1_probability"].get().strip(), "start_state1_probability")
            n_steps = self._as_int(self.markov_vars["number_of_steps"].get().strip(), "number_of_steps")
            n_paths = self._as_int(self.markov_vars["number_of_paths"].get().strip(), "number_of_paths")
            _ = self._as_int(self.markov_vars["random_seed"].get().strip(), "random_seed")

            if not (0.0 <= p01 <= 1.0):
                return False, "p01 must be in [0, 1]."
            if not (0.0 <= p10 <= 1.0):
                return False, "p10 must be in [0, 1]."
            if (p01 + p10) <= 0.0:
                return False, "p01 + p10 must be > 0."
            if not (0.0 <= start_p1 <= 1.0):
                return False, "start_state1_probability must be in [0, 1]."
            if n_steps <= 0:
                return False, "number_of_steps must be > 0."
            if n_paths <= 0:
                return False, "number_of_paths must be > 0."
            return True, "Markov parameters are valid."
        except ValueError as exc:
            return False, str(exc)

    def _validate_markov_inputs(self, _event: object | None = None) -> None:
        is_valid, message = self._markov_values_valid()
        self.markov_validation_var.set(message)
        if is_valid:
            self.markov_validation_label.configure(style="Valid.TLabel")
            if self.process is None and hasattr(self, "run_mk_btn"):
                self.run_mk_btn.configure(state="normal")
        else:
            self.markov_validation_label.configure(style="Error.TLabel")
            if self.process is None and hasattr(self, "run_mk_btn"):
                self.run_mk_btn.configure(state="disabled")

    def _build_log_tab(self, parent: ttk.Frame) -> None:
        parent.columnconfigure(0, weight=1)
        parent.rowconfigure(0, weight=1)
        self.log_text = tk.Text(
            parent,
            wrap="word",
            height=18,
            bg="#0b1220",
            fg="#dce6ff",
            insertbackground="#dce6ff",
            font=("Consolas", 10),
            relief="flat",
            padx=10,
            pady=10,
        )
        scroll = ttk.Scrollbar(parent, orient="vertical", command=self.log_text.yview)
        self.log_text.configure(yscrollcommand=scroll.set)
        self.log_text.grid(row=0, column=0, sticky="nsew")
        scroll.grid(row=0, column=1, sticky="ns")

    def _build_output_tab(self, parent: ttk.Frame) -> None:
        parent.columnconfigure(1, weight=1)
        parent.rowconfigure(0, weight=1)

        left = ttk.Frame(parent, style="Card.TFrame")
        left.grid(row=0, column=0, sticky="nsw", padx=(0, 10))
        left.columnconfigure(0, weight=1)
        left.rowconfigure(1, weight=1)

        ttk.Label(left, text="Output Files", style="Field.TLabel").grid(row=0, column=0, sticky="w", pady=(0, 6))
        self.file_list = tk.Listbox(left, width=38, height=24, activestyle="dotbox")
        self.file_list.grid(row=1, column=0, sticky="nsew")
        self.file_list.bind("<<ListboxSelect>>", self._on_file_selected)
        self.file_list.bind("<Double-Button-1>", self._open_selected_file)

        actions = ttk.Frame(left, style="Card.TFrame")
        actions.grid(row=2, column=0, sticky="ew", pady=(8, 0))
        ttk.Button(actions, text="Refresh", command=self._refresh_output_files).grid(row=0, column=0, padx=(0, 6))
        ttk.Button(actions, text="Open File", command=self._open_selected_file).grid(row=0, column=1, padx=(0, 6))
        ttk.Button(actions, text="Open Folder", command=self._open_output_folder).grid(row=0, column=2)

        right = ttk.Frame(parent, style="Card.TFrame")
        right.grid(row=0, column=1, sticky="nsew")
        right.columnconfigure(0, weight=1)
        right.rowconfigure(1, weight=1)

        ttk.Label(right, textvariable=self.output_selected_var, style="Hint.TLabel").grid(row=0, column=0, sticky="w", pady=(0, 8))

        preview_tabs = ttk.Notebook(right)
        preview_tabs.grid(row=1, column=0, sticky="nsew")

        info_tab = ttk.Frame(preview_tabs, padding=8, style="Card.TFrame")
        view_tab = ttk.Frame(preview_tabs, padding=8, style="Card.TFrame")
        preview_tabs.add(info_tab, text="Info")
        preview_tabs.add(view_tab, text="Preview")

        info_tab.columnconfigure(0, weight=1)
        info_tab.rowconfigure(0, weight=1)
        self.info_text = tk.Text(info_tab, wrap="word", font=("Consolas", 10), bg="#f8fafc")
        self.info_text.grid(row=0, column=0, sticky="nsew")

        view_tab.columnconfigure(0, weight=1)
        view_tab.rowconfigure(0, weight=1)
        self.preview_text = tk.Text(view_tab, wrap="word", font=("Consolas", 10), bg="#ffffff")
        self.preview_label = ttk.Label(view_tab, text="Select a file to preview.", anchor="center")
        self.preview_text.grid(row=0, column=0, sticky="nsew")

    def _set_timestamp_name(self) -> None:
        self.name_var.set(datetime.now().strftime("gui_run_%Y%m%d_%H%M%S"))

    def _browse_julia(self) -> None:
        selected = filedialog.askopenfilename(title="Select Julia Executable")
        if selected:
            self.julia_var.set(selected)

    def _browse_outdir(self) -> None:
        selected = filedialog.askdirectory(title="Select Output Folder")
        if selected:
            self.outdir_var.set(selected)
            self._refresh_output_files()

    def _browse_data_file(self) -> None:
        selected = filedialog.askopenfilename(
            title="Select Data File",
            filetypes=[
                ("Data files", "*.json *.xml *.csv *.tsv *.txt"),
                ("All files", "*.*"),
            ],
        )
        if selected:
            self.data_vars["input_file_path"].set(selected)

    def _open_output_folder(self) -> None:
        outdir = Path(self.outdir_var.get()).expanduser()
        outdir.mkdir(parents=True, exist_ok=True)
        self._open_path(outdir)

    def _open_path(self, target: Path) -> None:
        if sys.platform.startswith("win"):
            os.startfile(target)  # type: ignore[attr-defined]
            return
        if sys.platform == "darwin":
            subprocess.Popen(["open", str(target)])
            return
        subprocess.Popen(["xdg-open", str(target)])

    def _append_log(self, text: str) -> None:
        self.log_text.insert("end", text)
        self.log_text.see("end")

    def _poll_log_queue(self) -> None:
        try:
            while True:
                self._append_log(self.log_queue.get_nowait())
        except queue.Empty:
            pass
        self.root.after(100, self._poll_log_queue)

    def _list_output_files(self) -> list[Path]:
        outdir = Path(self.outdir_var.get()).expanduser()
        if not outdir.exists():
            return []
        files = [item for item in outdir.iterdir() if item.is_file()]
        files.sort(key=lambda item: item.stat().st_mtime, reverse=True)
        return files

    def _refresh_output_files(self) -> None:
        self.output_files = self._list_output_files()
        self.file_list.delete(0, "end")
        for path in self.output_files:
            self.file_list.insert("end", path.name)

        if self.output_files:
            self.file_list.selection_set(0)
            self._on_file_selected()
        else:
            self.output_selected_var.set("No output files found in selected folder.")
            self._set_info_text("No file metadata available.")
            self._set_preview_text("No files to preview yet. Run a simulation or choose another output folder.")

    def _selected_output_path(self) -> Path | None:
        selected = self.file_list.curselection()
        if not selected:
            return None
        idx = selected[0]
        if idx < 0 or idx >= len(self.output_files):
            return None
        return self.output_files[idx]

    def _set_info_text(self, text: str) -> None:
        self.info_text.delete("1.0", "end")
        self.info_text.insert("1.0", text)

    def _set_preview_text(self, text: str) -> None:
        if self.preview_label.winfo_ismapped():
            self.preview_label.grid_remove()
        if not self.preview_text.winfo_ismapped():
            self.preview_text.grid(row=0, column=0, sticky="nsew")
        self.preview_text.delete("1.0", "end")
        self.preview_text.insert("1.0", text)

    def _set_preview_image(self, image_path: Path) -> None:
        if self.preview_text.winfo_ismapped():
            self.preview_text.grid_remove()
        if not self.preview_label.winfo_ismapped():
            self.preview_label.grid(row=0, column=0, sticky="nsew")
        try:
            self.preview_image = tk.PhotoImage(file=str(image_path))
            self.preview_label.configure(image=self.preview_image, text="")
        except Exception as exc:  # noqa: BLE001
            self.preview_label.configure(image="", text=f"Image preview not available: {exc}")

    def _on_file_selected(self, _event: object | None = None) -> None:
        path = self._selected_output_path()
        if path is None:
            return

        stat = path.stat()
        info = (
            f"Name: {path.name}\n"
            f"Path: {path}\n"
            f"Size: {stat.st_size} bytes\n"
            f"Modified: {datetime.fromtimestamp(stat.st_mtime):%Y-%m-%d %H:%M:%S}\n"
        )
        self.output_selected_var.set(f"Selected: {path.name}")
        self._set_info_text(info)

        ext = path.suffix.lower()
        if ext in {".txt", ".csv", ".log", ".md", ".jl"}:
            try:
                with path.open("r", encoding="utf-8", errors="replace") as handle:
                    preview = "".join(handle.readlines()[:500])
                self._set_preview_text(preview if preview else "File is empty.")
            except Exception as exc:  # noqa: BLE001
                self._set_preview_text(f"Cannot preview file: {exc}")
            return

        if ext in {".png", ".gif", ".ppm", ".pgm"}:
            self._set_preview_image(path)
            return

        if ext in {".html", ".htm"}:
            self._set_preview_text("HTML preview is external. Click Open File to open in your browser.")
            return

        self._set_preview_text("No built-in preview for this file type. Use Open File to view it.")

    def _open_selected_file(self, _event: object | None = None) -> None:
        path = self._selected_output_path()
        if path is None:
            messagebox.showinfo("No Selection", "Select an output file first.")
            return
        self._open_path(path)

    def _build_base_command(self) -> list[str]:
        julia_cmd = self.julia_var.get().strip()
        if not julia_cmd:
            raise ValueError("Julia executable is required.")
        if not self.start_script.exists():
            raise FileNotFoundError(f"Missing script: {self.start_script}")
        return [julia_cmd, "--project=.", str(self.start_script)]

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

    def _run_markov_chain(self) -> None:
        is_valid, message = self._markov_values_valid()
        if not is_valid:
            messagebox.showerror("Invalid Markov Parameters", message)
            self._validate_markov_inputs()
            return

        args = [
            "markov_chain",
            self.markov_vars["p01"].get().strip(),
            self.markov_vars["p10"].get().strip(),
            self.markov_vars["start_state1_probability"].get().strip(),
            self.markov_vars["number_of_steps"].get().strip(),
            self.markov_vars["number_of_paths"].get().strip(),
            self.markov_vars["random_seed"].get().strip(),
        ]
        self._start_run(args + self._output_flags(), "markov_chain")

    def _run_branching_process(self) -> None:
        args = [
            "branching_process",
            self.branching_vars["offspring_mean"].get().strip(),
            self.branching_vars["start_population"].get().strip(),
            self.branching_vars["number_of_generations"].get().strip(),
            self.branching_vars["number_of_lineages"].get().strip(),
            self.branching_vars["random_seed"].get().strip(),
        ]
        self._start_run(args + self._output_flags(), "branching_process")

    def _run_bayesian_update(self) -> None:
        args = [
            "bayesian_update",
            self.bayesian_vars["prior_alpha"].get().strip(),
            self.bayesian_vars["prior_beta"].get().strip(),
            self.bayesian_vars["observed_successes"].get().strip(),
            self.bayesian_vars["observed_failures"].get().strip(),
            self.bayesian_vars["posterior_samples"].get().strip(),
            self.bayesian_vars["random_seed"].get().strip(),
        ]
        self._start_run(args + self._output_flags(), "bayesian_update")

    def _run_data_ingest(self) -> None:
        input_path = self.data_vars["input_file_path"].get().strip()
        selected_format = self.data_vars["format"].get().strip() or "auto"
        args = [
            "data_ingest",
            input_path,
            "--format",
            selected_format,
        ]
        self._start_run(args + self._output_flags(), "data_ingest")

    def _run_secretary_theorem(self) -> None:
        args = [
            "secretary_theorem",
            self.secretary_vars["number_of_candidates"].get().strip(),
            self.secretary_vars["number_of_trials"].get().strip(),
            self.secretary_vars["random_seed"].get().strip(),
        ]
        self._start_run(args + self._output_flags(), "secretary_theorem")

    def _set_running_state(self, running: bool) -> None:
        state = "disabled" if running else "normal"
        self.run_rw_btn.configure(state=state)
        self.run_vt_btn.configure(state=state)
        self.run_wt_btn.configure(state=state)
        self.run_bp_btn.configure(state=state)
        self.run_bu_btn.configure(state=state)
        self.run_di_btn.configure(state=state)
        self.run_st_btn.configure(state=state)
        if running:
            self.run_mk_btn.configure(state="disabled")
        else:
            self._validate_markov_inputs()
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
                self.root.after(0, self._refresh_output_files)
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
    app = FuturePredictorGUI(root)
    app._set_running_state(False)
    root.mainloop()


if __name__ == "__main__":
    main()
