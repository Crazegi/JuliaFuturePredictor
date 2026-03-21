# Installation Guide

## Prerequisites
- Julia (recommended version: 1.8 or later)
- (Optional) Python 3.x for GUI
- Git (for cloning the repository)

## Steps
1. Clone the repository:
   ```sh
   git clone https://github.com/yourusername/JuliaFuturePredictor.git
   ```
2. Navigate to the project directory:
   ```sh
   cd JuliaFuturePredictor
   ```
3. Install Julia dependencies:
   ```julia
   import Pkg; Pkg.instantiate()
   ```
4. (Optional) Set up Python environment for GUI:
   - Install Python 3.x
   - Install required packages:
     ```sh
       pip install PySide6
     ```

## Running the Application
- See [usage.md](usage.md) for details on running simulations and the GUI.