import os
import json
import shutil
import subprocess
import sys
from pathlib import Path

from PySide6 import QtCore, QtGui, QtWidgets


def _env_truthy(name: str) -> bool:
    return os.environ.get(name, "0").strip().lower() in {"1", "true", "yes", "on"}


def _env_float(name: str, default: float, minimum: float, maximum: float) -> float:
    raw = os.environ.get(name, "").strip()
    if not raw:
        return default
    try:
        value = float(raw)
    except ValueError:
        return default
    return max(minimum, min(maximum, value))


FORCE_DISABLE_WEBENGINE = _env_truthy("JFP_GUI_DISABLE_WEBENGINE")
GUI_SCALE = _env_float("JFP_GUI_SCALE", 1.0, 0.85, 1.75)

try:
    from PySide6 import QtWebEngineWidgets

    HAS_WEBENGINE = not FORCE_DISABLE_WEBENGINE
except ImportError:
    QtWebEngineWidgets = None
    HAS_WEBENGINE = False

if FORCE_DISABLE_WEBENGINE:
    QtWebEngineWidgets = None

MODEL_CONFIGS = {
    "random_walk": {
        "label": "Random Walk",
        "fields": [
            ("start_level", "25"),
            ("target_level", "50"),
            ("up_step_probability", "0.49"),
            ("number_of_simulations", "300"),
            ("max_steps_per_simulation", "400"),
            ("random_seed", "20260320"),
        ],
    },
    "viral_trend": {
        "label": "Viral Trend",
        "fields": [
            ("spread_rate", "0.45"),
            ("recovery_rate", "0.12"),
            ("start_susceptible", "0.99"),
            ("start_infected", "0.01"),
            ("start_recovered", "0.0"),
            ("days_to_simulate", "120"),
            ("time_step_days", "0.25"),
        ],
    },
    "wait_time": {
        "label": "Wait Time",
        "fields": [
            ("arrivals_per_time_unit", "3.2"),
            ("service_per_server_per_time_unit", "4.5"),
            ("number_of_servers", "2"),
            ("max_people_to_plot", "30"),
        ],
    },
    "markov_chain": {
        "label": "Markov Chain",
        "fields": [
            ("p01", "0.08"),
            ("p10", "0.20"),
            ("start_state1_probability", "0.10"),
            ("number_of_steps", "200"),
            ("number_of_paths", "4000"),
            ("random_seed", "20260320"),
        ],
    },
    "branching_process": {
        "label": "Branching Process",
        "fields": [
            ("offspring_mean", "0.95"),
            ("start_population", "10"),
            ("number_of_generations", "50"),
            ("number_of_lineages", "4000"),
            ("random_seed", "20260320"),
        ],
    },
    "bayesian_update": {
        "label": "Bayesian Update",
        "fields": [
            ("prior_alpha", "2.0"),
            ("prior_beta", "2.0"),
            ("observed_successes", "37"),
            ("observed_failures", "21"),
            ("posterior_samples", "20000"),
            ("random_seed", "20260320"),
        ],
    },
    "data_ingest": {
        "label": "Data Ingest",
        "fields": [
            ("input_file_path", ""),
            ("format", "auto"),
        ],
    },
    "secretary_theorem": {
        "label": "Secretary Theorem",
        "fields": [
            ("number_of_candidates", "100"),
            ("number_of_trials", "30000"),
            ("random_seed", "20260320"),
        ],
    },
}

SUPPORTED_PREVIEW_EXT = {".txt", ".csv", ".log", ".md", ".jl"}
IMAGE_EXT = {".png", ".gif", ".jpg", ".jpeg"}
HTML_EXT = {".html", ".htm", ".svg"}
SETTINGS_FILE = "modern_gui_settings.json"
SCENARIO_FILE_FILTER = "Scenario Files (*.yaml *.yml)"


def get_repo_root() -> Path:
    return Path(__file__).resolve().parent.parent


def format_field_label(raw: str) -> str:
    return raw.replace("_", " ").strip().title() + ":"


class WorkerThread(QtCore.QThread):
    append = QtCore.Signal(str)
    finished_success = QtCore.Signal(str)
    finished_error = QtCore.Signal(str)

    def __init__(self, command: list[str], cwd: Path):
        super().__init__()
        self.command = command
        self.cwd = cwd
        self.process = None

    def run(self):
        try:
            self.process = subprocess.Popen(
                self.command,
                cwd=str(self.cwd),
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                text=True,
                bufsize=1,
                universal_newlines=True,
            )
            assert self.process.stdout is not None
            for line in self.process.stdout:
                self.append.emit(line)
            exit_code = self.process.wait()
            if exit_code == 0:
                self.finished_success.emit("Process completed successfully.")
            else:
                self.finished_error.emit(f"Process failed with exit code {exit_code}.")
        except FileNotFoundError as e:
            self.finished_error.emit(f"Command not found: {e}")
        except Exception as e:
            self.finished_error.emit(str(e))

    def stop(self):
        if self.process and self.process.poll() is None:
            self.process.terminate()
            self.process.wait(timeout=10)


class OutputFileModel(QtCore.QAbstractListModel):
    def __init__(self, paths=None, parent=None):
        super().__init__(parent)
        self.paths = paths or []

    def data(self, index, role=int(QtCore.Qt.ItemDataRole.DisplayRole)):
        if role == int(QtCore.Qt.ItemDataRole.DisplayRole):
            return self.paths[index.row()].name

    def rowCount(self, parent=None):
        return len(self.paths)

    def path(self, idx):
        return self.paths[idx]


class ModernFuturePredictor(QtWidgets.QMainWindow):
    def __init__(self):
        super().__init__()

        self._debug_enabled = os.environ.get("JFP_GUI_DEBUG_STARTUP", "0") == "1"
        self._ui_scale = GUI_SCALE

        self.setWindowTitle("Julia Future Predictor (Modern UI)")
        self.setMinimumSize(int(1100 * self._ui_scale), int(760 * self._ui_scale))

        self.repo_root = get_repo_root()
        self.worker: WorkerThread | None = None
        self.current_html_path: Path | None = None
        self.settings = self._load_settings()
        self.current_theme = self.settings.get("theme", "Fluent Dark")

        self.central_widget = QtWidgets.QWidget()
        self.central_widget.setObjectName("MainSurface")
        self.setCentralWidget(self.central_widget)
        self._apply_theme(self.current_theme)

        root_layout = QtWidgets.QVBoxLayout(self.central_widget)
        root_layout.setContentsMargins(14, 12, 14, 12)
        root_layout.setSpacing(10)
        self._debug("building config panel")
        self._build_config_panel(root_layout)
        self._debug("building model tabs")
        self._build_tabs(root_layout)
        self._debug("building log panel")
        self._build_log_output(root_layout)
        self._debug("building output browser")
        self._build_output_browser(root_layout)
        self._debug("restoring geometry")
        self._restore_window_geometry()

        self.statusBar().showMessage("Ready")
        self._debug("window initialized")

    def _debug(self, message: str):
        if self._debug_enabled:
            print(f"[gui-debug] {message}", file=sys.stderr)

    def _settings_path(self) -> Path:
        if sys.platform.startswith("win"):
            base = Path(os.environ.get("APPDATA", Path.home() / "AppData" / "Roaming"))
        else:
            base = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config"))
        settings_dir = base / "JuliaFuturePredictor"
        settings_dir.mkdir(parents=True, exist_ok=True)
        return settings_dir / SETTINGS_FILE

    def _load_settings(self) -> dict:
        path = self._settings_path()
        if not path.exists():
            return {}
        try:
            return json.loads(path.read_text(encoding="utf-8"))
        except Exception:
            return {}

    def _save_settings(self):
        if not hasattr(self, "julia_exec"):
            return
        payload = {
            "julia_exec": self.julia_exec.text().strip(),
            "outdir": self.outdir.text().strip(),
            "run_name": self.run_name.text().strip(),
            "theme": self.current_theme,
            "window": {
                "x": self.x(),
                "y": self.y(),
                "width": self.width(),
                "height": self.height(),
            },
        }
        self._settings_path().write_text(json.dumps(payload, indent=2), encoding="utf-8")

    def _restore_window_geometry(self):
        window = self.settings.get("window", {})
        width = int(window.get("width", int(1200 * self._ui_scale)))
        height = int(window.get("height", int(820 * self._ui_scale)))
        self.resize(width, height)
        if all(key in window for key in ("x", "y")):
            self.move(int(window["x"]), int(window["y"]))

    def _apply_theme(self, theme_name: str):
        self.setStyle(QtWidgets.QStyleFactory.create("Fusion"))
        base_font_size = max(9, int(round(10 * self._ui_scale)))
        label_px = max(11, int(round(12 * self._ui_scale)))
        control_px = max(11, int(round(12 * self._ui_scale)))
        button_py = max(6, int(round(7 * self._ui_scale)))
        button_px = max(10, int(round(12 * self._ui_scale)))
        tab_py = max(7, int(round(8 * self._ui_scale)))
        tab_px = max(12, int(round(14 * self._ui_scale)))

        font = QtGui.QFont("Segoe UI", base_font_size)
        app = QtWidgets.QApplication.instance()
        if isinstance(app, QtWidgets.QApplication):
            app.setFont(font)

        dark_theme = """
            QWidget#MainSurface {
                background-color: #0f172a;
            }
            QMainWindow {
                background-color: #0f172a;
            }
            QLabel {
                color: #dbeafe;
                font-size: %dpx;
                padding: 0px;
            }
            QFrame {
                border: 1px solid #1e293b;
                border-radius: 10px;
                background-color: #111827;
            }
            QLineEdit, QTextEdit, QListView, QComboBox, QTabWidget, QTabBar, QPushButton {
                font-size: %dpx;
            }
            QLineEdit, QTextEdit, QListView, QComboBox {
                background-color: #0b1220;
                color: #e2e8f0;
                border: 1px solid #334155;
                border-radius: 8px;
                padding: 6px 8px;
                selection-background-color: #0284c7;
            }
            QListView {
                padding: 4px;
            }
            QLineEdit:focus, QTextEdit:focus, QListView:focus, QComboBox:focus {
                border: 1px solid #38bdf8;
            }
            QPushButton {
                background-color: #0ea5e9;
                color: #f8fafc;
                border: none;
                border-radius: 8px;
                padding: %dpx %dpx;
                font-weight: 600;
            }
            QPushButton:hover {
                background-color: #0284c7;
            }
            QPushButton:pressed {
                background-color: #0369a1;
            }
            QPushButton[role="secondary"] {
                background-color: #1f2937;
                border: 1px solid #334155;
                color: #e2e8f0;
            }
            QPushButton[role="secondary"]:hover {
                background-color: #0f172a;
            }
            QTabWidget::pane {
                border: 1px solid #1e293b;
                border-radius: 10px;
                background: #111827;
            }
            QTabBar::tab {
                background: #0b1220;
                color: #cbd5e1;
                border: 1px solid #1e293b;
                border-bottom: none;
                padding: %dpx %dpx;
                border-top-left-radius: 8px;
                border-top-right-radius: 8px;
                margin-right: 2px;
            }
            QTabBar::tab:selected {
                background: #1d4ed8;
                color: #ffffff;
            }
            QTabBar::tab:!selected {
                margin-top: 2px;
            }
            QSplitter::handle {
                background: #1e293b;
            }
            QSplitter::handle:horizontal {
                width: 6px;
            }
            QStatusBar {
                background: #020617;
                color: #93c5fd;
            }
            """ % (label_px, control_px, button_py, button_px, tab_py, tab_px)

        light_theme = """
            QWidget#MainSurface {
                background-color: #f1f5f9;
            }
            QMainWindow {
                background-color: #f1f5f9;
            }
            QLabel {
                color: #0f172a;
                font-size: %dpx;
                padding: 0px;
            }
            QFrame {
                border: 1px solid #cbd5e1;
                border-radius: 10px;
                background-color: #ffffff;
            }
            QLineEdit, QTextEdit, QListView, QComboBox, QTabWidget, QTabBar, QPushButton {
                font-size: %dpx;
            }
            QLineEdit, QTextEdit, QListView, QComboBox {
                background-color: #ffffff;
                color: #0f172a;
                border: 1px solid #94a3b8;
                border-radius: 8px;
                padding: 6px 8px;
                selection-background-color: #38bdf8;
            }
            QListView {
                padding: 4px;
            }
            QLineEdit:focus, QTextEdit:focus, QListView:focus, QComboBox:focus {
                border: 1px solid #0284c7;
            }
            QPushButton {
                background-color: #0ea5e9;
                color: #ffffff;
                border: none;
                border-radius: 8px;
                padding: %dpx %dpx;
                font-weight: 600;
            }
            QPushButton:hover {
                background-color: #0284c7;
            }
            QPushButton:pressed {
                background-color: #0369a1;
            }
            QPushButton[role="secondary"] {
                background-color: #f8fafc;
                border: 1px solid #cbd5e1;
                color: #334155;
            }
            QPushButton[role="secondary"]:hover {
                background-color: #eef2ff;
            }
            QTabWidget::pane {
                border: 1px solid #cbd5e1;
                border-radius: 10px;
                background: #ffffff;
            }
            QTabBar::tab {
                background: #f8fafc;
                color: #334155;
                border: 1px solid #cbd5e1;
                border-bottom: none;
                padding: %dpx %dpx;
                border-top-left-radius: 8px;
                border-top-right-radius: 8px;
                margin-right: 2px;
            }
            QTabBar::tab:selected {
                background: #2563eb;
                color: #ffffff;
            }
            QTabBar::tab:!selected {
                margin-top: 2px;
            }
            QSplitter::handle {
                background: #cbd5e1;
            }
            QSplitter::handle:horizontal {
                width: 6px;
            }
            QStatusBar {
                background: #e2e8f0;
                color: #1e3a8a;
            }
            """ % (label_px, control_px, button_py, button_px, tab_py, tab_px)

        self.setStyleSheet(dark_theme if theme_name == "Fluent Dark" else light_theme)

    def _build_config_panel(self, root_layout):
        self._debug("config: start")
        panel = QtWidgets.QFrame()
        panel.setObjectName("ConfigPanel")
        panel.setFrameShape(QtWidgets.QFrame.Shape.StyledPanel)
        panel_layout = QtWidgets.QGridLayout(panel)
        panel_layout.setContentsMargins(12, 12, 12, 12)
        panel_layout.setHorizontalSpacing(8)
        panel_layout.setVerticalSpacing(8)
        panel_layout.setColumnStretch(1, 1)
        self._debug("config: base widgets")

        julia_exec_label = QtWidgets.QLabel("Julia Executable:")
        julia_exec_label.setAlignment(QtCore.Qt.AlignmentFlag.AlignRight | QtCore.Qt.AlignmentFlag.AlignVCenter)
        detected = shutil.which("julia")
        self.julia_exec = QtWidgets.QLineEdit(str(detected if detected else "julia"))
        self.julia_exec.setPlaceholderText("Path to julia executable")

        outdir_label = QtWidgets.QLabel("Output Folder:")
        outdir_label.setAlignment(QtCore.Qt.AlignmentFlag.AlignRight | QtCore.Qt.AlignmentFlag.AlignVCenter)
        self.outdir = QtWidgets.QLineEdit(str(self.repo_root / "output"))
        self.outdir.setPlaceholderText("Directory to write outputs")

        run_name_label = QtWidgets.QLabel("Run Name (Optional):")
        run_name_label.setAlignment(QtCore.Qt.AlignmentFlag.AlignRight | QtCore.Qt.AlignmentFlag.AlignVCenter)
        self.run_name = QtWidgets.QLineEdit(self.settings.get("run_name", ""))
        self._debug("config: text controls ready")

        theme_label = QtWidgets.QLabel("Theme:")
        theme_label.setAlignment(QtCore.Qt.AlignmentFlag.AlignRight | QtCore.Qt.AlignmentFlag.AlignVCenter)
        self.theme_combo = QtWidgets.QComboBox()
        self.theme_combo.addItems(["Fluent Dark", "Fluent Light"])
        self.theme_combo.setCurrentText(self.current_theme if self.current_theme in {"Fluent Dark", "Fluent Light"} else "Fluent Dark")
        self.theme_combo.currentTextChanged.connect(self._on_theme_changed)
        self._debug("config: theme controls ready")

        instantiate_button = QtWidgets.QPushButton("Check/Install deps")
        self._debug("config: instantiate button created")
        instantiate_button.setToolTip("Run julia --project=. -e 'using Pkg; Pkg.instantiate()'")
        instantiate_button.clicked.connect(self._on_instantiate)
        self._debug("config: instantiate icon+signals")

        open_out_button = QtWidgets.QPushButton("Open output folder")
        open_out_button.setProperty("role", "secondary")
        open_out_button.clicked.connect(self._open_output_folder)
        self._debug("config: open-out ready")

        julia_browse_btn = QtWidgets.QPushButton("Browse...")
        julia_browse_btn.clicked.connect(self._browse_julia)
        self._debug("config: julia browse ready")

        outdir_browse_btn = QtWidgets.QPushButton("Browse...")
        outdir_browse_btn.clicked.connect(self._browse_outdir)
        self._debug("config: outdir browse ready")

        panel_layout.addWidget(julia_exec_label, 0, 0)
        self.julia_exec.setText(self.settings.get("julia_exec", self.julia_exec.text()))
        panel_layout.addWidget(self.julia_exec, 0, 1)
        panel_layout.addWidget(julia_browse_btn, 0, 2)
        panel_layout.addWidget(outdir_label, 1, 0)
        self.outdir.setText(self.settings.get("outdir", self.outdir.text()))
        panel_layout.addWidget(self.outdir, 1, 1)
        panel_layout.addWidget(outdir_browse_btn, 1, 2)
        panel_layout.addWidget(run_name_label, 2, 0)
        panel_layout.addWidget(self.run_name, 2, 1)
        actions_row = QtWidgets.QHBoxLayout()
        actions_row.setSpacing(6)
        actions_row.setContentsMargins(0, 0, 0, 0)
        actions_row.addWidget(instantiate_button)
        actions_row.addWidget(open_out_button)
        panel_layout.addLayout(actions_row, 2, 2, 1, 2)
        panel_layout.addWidget(theme_label, 3, 0)
        panel_layout.addWidget(self.theme_combo, 3, 1)
        self._debug("config: layout populated")

        self.julia_exec.editingFinished.connect(self._save_settings)
        self.outdir.editingFinished.connect(self._save_settings)
        self.run_name.editingFinished.connect(self._save_settings)

        root_layout.addWidget(panel)
        self._debug("config: done")

    def _build_tabs(self, root_layout):
        self.tab_widget = QtWidgets.QTabWidget()
        self.tab_widget.setDocumentMode(True)
        self.tab_widget.setUsesScrollButtons(True)
        self.tab_widget.tabBar().setElideMode(QtCore.Qt.TextElideMode.ElideRight)

        self.field_controls: dict[str, dict[str, QtWidgets.QLineEdit | QtWidgets.QComboBox]] = {}

        for model, cfg in MODEL_CONFIGS.items():
            tab = QtWidgets.QWidget()
            layout = QtWidgets.QFormLayout(tab)
            layout.setContentsMargins(12, 12, 12, 12)
            layout.setHorizontalSpacing(10)
            layout.setVerticalSpacing(8)
            layout.setLabelAlignment(QtCore.Qt.AlignmentFlag.AlignRight | QtCore.Qt.AlignmentFlag.AlignVCenter)
            layout.setFieldGrowthPolicy(QtWidgets.QFormLayout.FieldGrowthPolicy.AllNonFixedFieldsGrow)
            controls = {}

            for key, default in cfg["fields"]:
                label_text = format_field_label(key)
                if model == "data_ingest" and key == "format":
                    combo = QtWidgets.QComboBox()
                    combo.addItems(["auto", "json", "xml", "csv", "tsv", "txt"])
                    combo.setCurrentText(default)
                    layout.addRow(label_text, combo)
                    controls[key] = combo
                elif model == "data_ingest" and key == "input_file_path":
                    inner = QtWidgets.QHBoxLayout()
                    inner.setSpacing(6)
                    text = QtWidgets.QLineEdit(default)
                    button = QtWidgets.QPushButton("Browse")
                    button.setProperty("role", "secondary")
                    button.clicked.connect(lambda _, t=text: self._browse_data_file(t))
                    inner.addWidget(text)
                    inner.addWidget(button)
                    layout.addRow(label_text, inner)
                    controls[key] = text
                else:
                    field = QtWidgets.QLineEdit(default)
                    field.setPlaceholderText(default)
                    layout.addRow(label_text, field)
                    controls[key] = field
                
            btn = QtWidgets.QPushButton(f"Run {cfg['label']}")
            btn.clicked.connect(lambda _, m=model: self._run_model(m))
            layout.addRow(btn)

            self.tab_widget.addTab(tab, cfg["label"])
            self.field_controls[model] = controls

        scenario_tab = QtWidgets.QWidget()
        scenario_layout = QtWidgets.QFormLayout(scenario_tab)
        scenario_layout.setContentsMargins(12, 12, 12, 12)
        scenario_layout.setHorizontalSpacing(10)
        scenario_layout.setVerticalSpacing(8)
        scenario_layout.setLabelAlignment(QtCore.Qt.AlignmentFlag.AlignRight | QtCore.Qt.AlignmentFlag.AlignVCenter)
        scenario_layout.setFieldGrowthPolicy(QtWidgets.QFormLayout.FieldGrowthPolicy.AllNonFixedFieldsGrow)

        scenario_path_row = QtWidgets.QHBoxLayout()
        scenario_path_row.setSpacing(6)
        self.scenario_file = QtWidgets.QLineEdit()
        self.scenario_file.setPlaceholderText(str(get_repo_root() / "examples" / "scenarios" / "minimal_batch.yaml"))
        scenario_browse_button = QtWidgets.QPushButton("Browse")
        scenario_browse_button.setProperty("role", "secondary")
        scenario_browse_button.clicked.connect(self._browse_scenario_file)
        scenario_path_row.addWidget(self.scenario_file)
        scenario_path_row.addWidget(scenario_browse_button)
        scenario_layout.addRow("Scenario File:", scenario_path_row)

        self.scenario_continue_on_error = QtWidgets.QCheckBox("Continue batch when a run fails")
        self.scenario_continue_on_error.setChecked(False)
        scenario_layout.addRow("Failure Policy:", self.scenario_continue_on_error)

        run_scenario_btn = QtWidgets.QPushButton("Run Scenario")
        run_scenario_btn.clicked.connect(self._run_scenario_file)
        scenario_layout.addRow(run_scenario_btn)

        self.tab_widget.addTab(scenario_tab, "Scenario DSL")

        root_layout.addWidget(self.tab_widget)

    def _build_log_output(self, root_layout):
        self.log_output = QtWidgets.QTextEdit()
        self.log_output.setReadOnly(True)
        self.log_output.setAcceptRichText(False)
        self.log_output.setFixedHeight(int(160 * self._ui_scale))
        mono_font = QtGui.QFont("Consolas", max(9, int(round(10 * self._ui_scale))))
        if not QtGui.QFontInfo(mono_font).exactMatch():
            mono_font = QtGui.QFont("Menlo", max(9, int(round(10 * self._ui_scale))))
        self.log_output.setFont(mono_font)
        root_layout.addWidget(QtWidgets.QLabel("Run Log:"))
        root_layout.addWidget(self.log_output)

    def _build_output_browser(self, root_layout):
        self._debug("output browser: start")
        container = QtWidgets.QSplitter(QtCore.Qt.Orientation.Horizontal)

        left = QtWidgets.QWidget()
        left_layout = QtWidgets.QVBoxLayout(left)
        left_layout.setContentsMargins(8, 8, 8, 8)
        left_layout.setSpacing(8)
        left_layout.addWidget(QtWidgets.QLabel("Output files"))

        self.output_list = QtWidgets.QListView()
        self.output_model = OutputFileModel([])
        self.output_list.setModel(self.output_model)
        self.output_list.clicked.connect(self._on_output_selected)
        left_layout.addWidget(self.output_list)

        refresh_button = QtWidgets.QPushButton("Refresh")
        refresh_button.setProperty("role", "secondary")
        refresh_button.clicked.connect(self._refresh_outputs)
        left_layout.addWidget(refresh_button)

        right = QtWidgets.QWidget()
        right_layout = QtWidgets.QVBoxLayout(right)
        right_layout.setContentsMargins(8, 8, 8, 8)
        right_layout.setSpacing(8)

        self.preview_label = QtWidgets.QLabel("Select a file to preview")
        self.preview_label.setAlignment(QtCore.Qt.AlignmentFlag.AlignCenter)
        self.preview_label.setWordWrap(True)

        self.preview_tabs = QtWidgets.QTabWidget()

        self.preview_text = QtWidgets.QTextEdit()
        self.preview_text.setReadOnly(True)

        self.preview_image = QtWidgets.QLabel("Image preview")
        self.preview_image.setAlignment(QtCore.Qt.AlignmentFlag.AlignCenter)
        self.preview_image.setMinimumHeight(int(320 * self._ui_scale))

        if HAS_WEBENGINE and QtWebEngineWidgets is not None:
            self._debug("output browser: preparing webengine controls")
            html_toolbar = QtWidgets.QHBoxLayout()
            html_toolbar.setContentsMargins(0, 0, 0, 0)
            html_toolbar.setSpacing(6)
            self.html_back_btn = QtWidgets.QPushButton("Back")
            self.html_back_btn.clicked.connect(self._html_back)
            self.html_forward_btn = QtWidgets.QPushButton("Forward")
            self.html_forward_btn.clicked.connect(self._html_forward)
            self.html_reload_btn = QtWidgets.QPushButton("Reload")
            self.html_reload_btn.clicked.connect(self._html_reload)
            self.html_open_external_btn = QtWidgets.QPushButton("Open In Browser")
            self.html_open_external_btn.clicked.connect(self._html_open_external)
            self.html_url_label = QtWidgets.QLineEdit()
            self.html_url_label.setReadOnly(True)
            self.html_url_label.setPlaceholderText("No HTML file selected")

            html_toolbar.addWidget(self.html_back_btn)
            html_toolbar.addWidget(self.html_forward_btn)
            html_toolbar.addWidget(self.html_reload_btn)
            html_toolbar.addWidget(self.html_open_external_btn)
            html_toolbar.addWidget(self.html_url_label, stretch=1)

            right_layout.addLayout(html_toolbar)
            try:
                self._debug("output browser: creating QWebEngineView")
                self.preview_html_view = QtWebEngineWidgets.QWebEngineView()
                self.preview_html_view.setHtml("<html><body style='font-family:Segoe UI;background:#0b1220;color:#e2e8f0;'>Select an HTML/SVG file to preview.</body></html>")
                self.preview_html_view.urlChanged.connect(self._on_html_url_changed)
                self.preview_html = self.preview_html_view
                self._debug("output browser: webengine ready")
            except Exception as exc:
                self._debug(f"output browser: webengine failed: {exc}")
                self.preview_html_fallback = QtWidgets.QTextEdit()
                self.preview_html_fallback.setReadOnly(True)
                self.preview_html_fallback.setPlainText(
                    "Qt WebEngine failed to initialize. Falling back to text preview.\n\n"
                    f"Error: {exc}"
                )
                self.preview_html = self.preview_html_fallback
        else:
            self._debug("output browser: webengine unavailable, using fallback")
            self.preview_html_fallback = QtWidgets.QTextEdit()
            self.preview_html_fallback.setReadOnly(True)
            self.preview_html_fallback.setPlainText("Qt WebEngine is not installed. Install 'PySide6-Addons' for embedded HTML preview.")
            self.preview_html = self.preview_html_fallback

        self.preview_tabs.addTab(self.preview_text, "Text")
        self.preview_tabs.addTab(self.preview_image, "Image")
        self.preview_tabs.addTab(self.preview_html, "HTML")

        right_layout.addWidget(self.preview_label)
        right_layout.addWidget(self.preview_tabs)

        container.addWidget(left)
        container.addWidget(right)
        container.setSizes([int(340 * self._ui_scale), int(760 * self._ui_scale)])

        root_layout.addWidget(container)

        self._refresh_outputs()
        self._debug("output browser: done")

    def _browse_julia(self):
        path, _ = QtWidgets.QFileDialog.getOpenFileName(self, "Select Julia executable")
        if path:
            self.julia_exec.setText(path)
            self._save_settings()

    def _browse_outdir(self):
        folder = QtWidgets.QFileDialog.getExistingDirectory(self, "Select Output Folder")
        if folder:
            self.outdir.setText(folder)
            self._save_settings()
            self._refresh_outputs()

    def _browse_data_file(self, line_edit: QtWidgets.QLineEdit):
        file, _ = QtWidgets.QFileDialog.getOpenFileName(self, "Select Data File")
        if file:
            line_edit.setText(file)

    def _browse_scenario_file(self):
        file, _ = QtWidgets.QFileDialog.getOpenFileName(
            self,
            "Select Scenario YAML File",
            str(get_repo_root()),
            SCENARIO_FILE_FILTER,
        )
        if file:
            self.scenario_file.setText(file)

    def _open_output_folder(self):
        target = Path(self.outdir.text()).expanduser()
        target.mkdir(parents=True, exist_ok=True)
        QtGui.QDesktopServices.openUrl(QtCore.QUrl.fromLocalFile(str(target)))

    def _on_theme_changed(self, theme: str):
        self.current_theme = theme
        self._apply_theme(theme)
        self._save_settings()

    def _on_html_url_changed(self, url: QtCore.QUrl):
        if hasattr(self, "html_url_label"):
            self.html_url_label.setText(url.toString())

    def _html_back(self):
        if hasattr(self, "preview_html_view"):
            self.preview_html_view.back()

    def _html_forward(self):
        if hasattr(self, "preview_html_view"):
            self.preview_html_view.forward()

    def _html_reload(self):
        if hasattr(self, "preview_html_view"):
            self.preview_html_view.reload()

    def _html_open_external(self):
        if self.current_html_path is not None:
            QtGui.QDesktopServices.openUrl(QtCore.QUrl.fromLocalFile(str(self.current_html_path)))

    def _append_log(self, message: str):
        self.log_output.append(message)
        self.log_output.verticalScrollBar().setValue(self.log_output.verticalScrollBar().maximum())

    def _run_model(self, model_key: str):
        if self.worker and self.worker.isRunning():
            self._append_log("A job is already running. Wait or stop first.")
            return

        julia_exec = self.julia_exec.text().strip() or "julia"
        outdir = self.outdir.text().strip()
        run_name = self.run_name.text().strip()

        if not outdir:
            self._append_log("Output folder is required.")
            return

        outdir_path = Path(outdir).expanduser()
        outdir_path.mkdir(parents=True, exist_ok=True)

        args = [model_key]
        controls = self.field_controls.get(model_key, {})

        for key, _ in MODEL_CONFIGS[model_key]["fields"]:
            if key == "format":
                combo = controls[key]
                assert isinstance(combo, QtWidgets.QComboBox)
                args.extend(["--format", combo.currentText()])
                continue
            widget = controls[key]
            if isinstance(widget, QtWidgets.QLineEdit):
                value = widget.text().strip()
            else:
                value = widget.currentText()
            if key == "input_file_path":
                args.append(value)
            else:
                args.append(value)

        args.extend(["--outdir", str(outdir_path)])
        if run_name:
            args.extend(["--name", run_name])

        cmd = [julia_exec, "--project=.", str(get_repo_root() / "src" / "start.jl")] + args

        self._append_log(f"Running: {' '.join(cmd)}")
        self.statusBar().showMessage(f"Running {model_key}...")

        self.worker = WorkerThread(cmd, get_repo_root())
        self.worker.append.connect(self._append_log)
        self.worker.finished_success.connect(self._on_finished)
        self.worker.finished_error.connect(self._on_error)
        self.worker.start()

    def _run_scenario_file(self):
        if self.worker and self.worker.isRunning():
            self._append_log("A job is already running. Wait or stop first.")
            return

        julia_exec = self.julia_exec.text().strip() or "julia"
        outdir = self.outdir.text().strip()
        run_name = self.run_name.text().strip()
        scenario_file = self.scenario_file.text().strip()

        if not outdir:
            self._append_log("Output folder is required.")
            return

        if not scenario_file:
            self._append_log("Scenario file is required.")
            return

        scenario_path = Path(scenario_file).expanduser()
        if not scenario_path.exists():
            self._append_log(f"Scenario file not found: {scenario_path}")
            return

        outdir_path = Path(outdir).expanduser()
        outdir_path.mkdir(parents=True, exist_ok=True)

        args = ["scenario", str(scenario_path), "--outdir", str(outdir_path)]
        if run_name:
            args.extend(["--name", run_name])
        if self.scenario_continue_on_error.isChecked():
            args.append("--continue-on-error")

        cmd = [julia_exec, "--project=.", str(get_repo_root() / "src" / "start.jl")] + args

        self._append_log(f"Running: {' '.join(cmd)}")
        self.statusBar().showMessage("Running scenario DSL...")

        self.worker = WorkerThread(cmd, get_repo_root())
        self.worker.append.connect(self._append_log)
        self.worker.finished_success.connect(self._on_finished)
        self.worker.finished_error.connect(self._on_error)
        self.worker.start()

    def _on_finished(self, msg: str):
        self._append_log(msg)
        self.statusBar().showMessage("Finished")
        self._refresh_outputs()

    def _on_error(self, msg: str):
        self._append_log(f"Error: {msg}")
        self.statusBar().showMessage("Error")

    def _refresh_outputs(self):
        outdir = Path(self.outdir.text()).expanduser()
        if not outdir.exists():
            self.output_model.paths = []
            self.output_model.layoutChanged.emit()
            return

        files = sorted([p for p in outdir.iterdir() if p.is_file()], key=lambda p: p.stat().st_mtime, reverse=True)
        self.output_model.paths = files
        self.output_model.layoutChanged.emit()

    def _on_output_selected(self, idx: QtCore.QModelIndex):
        path = self.output_model.paths[idx.row()]
        self.preview_label.setText(path.name)
        self.preview_image.setPixmap(QtGui.QPixmap())
        self.current_html_path = None

        ext = path.suffix.lower()
        if ext in SUPPORTED_PREVIEW_EXT:
            text = path.read_text(encoding="utf-8", errors="replace")
            self.preview_text.setPlainText(text[:15000])
            self.preview_tabs.setCurrentWidget(self.preview_text)
        elif ext in IMAGE_EXT:
            pixmap = QtGui.QPixmap(str(path))
            if pixmap.isNull():
                self.preview_text.setPlainText("Image preview could not be rendered.")
                self.preview_tabs.setCurrentWidget(self.preview_text)
                return
            scaled = pixmap.scaled(
                900,
                500,
                QtCore.Qt.AspectRatioMode.KeepAspectRatio,
                QtCore.Qt.TransformationMode.SmoothTransformation,
            )
            self.preview_image.setPixmap(scaled)
            self.preview_tabs.setCurrentWidget(self.preview_image)
        elif ext in HTML_EXT:
            self.current_html_path = path.resolve()
            if HAS_WEBENGINE and QtWebEngineWidgets is not None and hasattr(self, "preview_html_view"):
                self.preview_html_view.setUrl(QtCore.QUrl.fromLocalFile(str(path.resolve())))
            else:
                self.preview_html_fallback.setPlainText(
                    "Qt WebEngine is unavailable. Install PySide6-Addons to enable embedded HTML preview.\n\n"
                    f"File: {path}"
                )
            self.preview_tabs.setCurrentWidget(self.preview_html)
        else:
            self.preview_text.setPlainText("No built-in preview for this file type. Open file manually.")
            self.preview_tabs.setCurrentWidget(self.preview_text)

    def _on_instantiate(self):
        julia_exec = self.julia_exec.text().strip() or "julia"
        cmd = [julia_exec, "--project=.", "-e", "using Pkg; Pkg.instantiate();"]
        self._append_log(f"Running: {' '.join(cmd)}")
        self.statusBar().showMessage("Installing dependencies...")

        p = subprocess.Popen(cmd, cwd=str(get_repo_root()), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        out, _ = p.communicate()
        self._append_log(out)
        if p.returncode == 0:
            self.statusBar().showMessage("Dependencies installed successfully")
        else:
            self.statusBar().showMessage("Dependency installation failed")

    def closeEvent(self, event):
        self._save_settings()
        super().closeEvent(event)


def main():
    args = sys.argv[1:]
    self_test = "--self-test" in args
    qt_args = [sys.argv[0]] + [arg for arg in args if arg != "--self-test"]

    try:
        app = QtWidgets.QApplication(qt_args)
        window = ModernFuturePredictor()
        window.show()
        if self_test:
            QtCore.QTimer.singleShot(1200, app.quit)
        return app.exec()
    except Exception as exc:
        print(f"GUI startup error: {exc}", file=sys.stderr)
        import traceback

        traceback.print_exc()
        return 1


if __name__ == "__main__":
    sys.exit(main())
