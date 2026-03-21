# Data Structures and Algorithms

## Data Structures
- **Simulation Parameters**: Typically stored as Julia structs or dictionaries, containing all user-configurable options for a run.
- **Results**: Returned as arrays, dictionaries, or custom structs, depending on the model.
- **Output Data**: Written as CSV, HTML, or TXT files for analysis and visualization.

## Algorithms
- **Markov Chain Simulation**: Implements state transition logic using transition matrices and random sampling.
- **Random Walks**: Uses iterative or recursive algorithms to simulate stepwise movement, with boundary conditions as needed.
- **Coupon Collector**: Simulates repeated sampling with/without replacement until all items are collected.
- **Queueing Models**: Employs discrete-event simulation or analytical formulas for wait times and queue lengths.

## Performance Considerations
- Vectorized operations and efficient random number generation are used where possible.
- Results are batched and written to disk in bulk to minimize I/O overhead.

See the relevant theorem module in `src/core/theorems/` for implementation details.