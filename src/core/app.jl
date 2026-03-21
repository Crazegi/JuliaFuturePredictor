using Dates
using LinearAlgebra
using Base.Threads

struct OutputOptions
    outdir::String
    base_filename::String
end

function load_random_walk_module()::Nothing
    if !isdefined(Main, :RandomWalkBoundary)
        include(joinpath(@__DIR__, "..", "theorems", "random_walk", "RandomWalkBoundary.jl"))
    end
    return nothing
end

function load_viral_trend_module()::Nothing
    if !isdefined(Main, :ViralTrend)
        include(joinpath(@__DIR__, "..", "theorems", "epidemic", "ViralTrend.jl"))
    end
    return nothing
end

function load_wait_time_module()::Nothing
    if !isdefined(Main, :WaitTimeOracle)
        include(joinpath(@__DIR__, "..", "theorems", "queueing", "WaitTimeOracle.jl"))
    end
    return nothing
end

function load_markov_chain_module()::Nothing
    if !isdefined(Main, :MarkovChainOracle)
        include(joinpath(@__DIR__, "..", "theorems", "markov", "MarkovChainOracle.jl"))
    end
    return nothing
end

function load_branching_process_module()::Nothing
    if !isdefined(Main, :BranchingProcessOracle)
        include(joinpath(@__DIR__, "..", "theorems", "branching", "BranchingProcessOracle.jl"))
    end
    return nothing
end

function load_bayesian_update_module()::Nothing
    if !isdefined(Main, :BayesianUpdateOracle)
        include(joinpath(@__DIR__, "..", "theorems", "bayesian", "BayesianUpdateOracle.jl"))
    end
    return nothing
end

function load_data_ingestor_module()::Nothing
    if !isdefined(Main, :DataIngestor)
        include(joinpath(@__DIR__, "..", "tools", "DataIngestor.jl"))
    end
    return nothing
end

function load_secretary_module()::Nothing
    if !isdefined(Main, :SecretaryOracle)
        include(joinpath(@__DIR__, "..", "theorems", "optimal_stopping", "SecretaryOracle.jl"))
    end
    return nothing
end

include(joinpath(@__DIR__, "scenario_dsl.jl"))

function default_run_name(prefix::AbstractString)::String
    return string(prefix, "_", Dates.format(now(), "yyyymmdd_HHMMSS"))
end

function configure_parallel_runtime()::Nothing
    # Keep BLAS from oversubscribing relative to Julia worker threads.
    try
        LinearAlgebra.BLAS.set_num_threads(max(1, min(Sys.CPU_THREADS, nthreads())))
    catch
    end

    if get(ENV, "JFP_ENABLE_NUMA", "0") == "1"
        try
            @eval import ThreadPinning
            ThreadPinning.pinthreads(:numa)
            println("NUMA pinning enabled via ThreadPinning.pinthreads(:numa)")
        catch
            println("NUMA requested but ThreadPinning.jl is not installed. Install with: julia --project=. -e \"using Pkg; Pkg.add(\\\"ThreadPinning\\\")\"")
        end
    end

    println("Parallel runtime: Julia threads=$(nthreads()), logical CPUs=$(Sys.CPU_THREADS)")
    if nthreads() == 1 && Sys.CPU_THREADS > 1
        println("Performance tip: start Julia with --threads auto to use all available CPU cores.")
    end
    return nothing
end

function usage()::Nothing
    println("Julia Future Predictor")
    println("This tool has 9 commands.")
    println()
    println("1) random_walk (alias: gamblers_ruin)")
    println("   Purpose: Simulate many random paths and estimate chance of hitting boundaries.")
    println("   Command:")
    println("   julia --project=. src/start.jl random_walk <start_level> <target_level> <up_step_probability> <number_of_simulations> <max_steps_per_simulation> [random_seed] [--outdir <folder>] [--name <base_filename>]")
    println("   Example:")
    println("   julia --project=. src/start.jl random_walk 25 50 0.49 300 400 42")
    println()
    println("2) viral_trend")
    println("   Purpose: Predict how a trend spreads and fades over time (SIR model).")
    println("   Command:")
    println("   julia --project=. src/start.jl viral_trend <spread_rate> <recovery_rate> <start_susceptible> <start_infected> <start_recovered> <days_to_simulate> [time_step_days] [--outdir <folder>] [--name <base_filename>]")
    println("   Example:")
    println("   julia --project=. src/start.jl viral_trend 0.45 0.12 0.99 0.01 0.0 120 0.25")
    println()
    println("3) wait_time")
    println("   Purpose: Estimate queue wait times and queue-size probabilities.")
    println("   Command:")
    println("   julia --project=. src/start.jl wait_time <arrivals_per_time_unit> <service_per_server_per_time_unit> [number_of_servers] [max_people_to_plot] [--outdir <folder>] [--name <base_filename>]")
    println("   Example:")
    println("   julia --project=. src/start.jl wait_time 3.2 4.5 2 30")
    println()
    println("4) markov_chain")
    println("   Purpose: Simulate a 2-state Markov chain and track convergence to stationary probabilities.")
    println("   Command:")
    println("   julia --project=. src/start.jl markov_chain <p01> <p10> <start_state1_probability> <number_of_steps> <number_of_paths> [random_seed] [--outdir <folder>] [--name <base_filename>]")
    println("   Example:")
    println("   julia --project=. src/start.jl markov_chain 0.08 0.20 0.10 200 4000 42")
    println()
    println("5) branching_process")
    println("   Purpose: Simulate Galton-Watson branching extinction and growth over generations.")
    println("   Command:")
    println("   julia --project=. src/start.jl branching_process <offspring_mean> <start_population> <number_of_generations> <number_of_lineages> [random_seed] [--outdir <folder>] [--name <base_filename>]")
    println("   Example:")
    println("   julia --project=. src/start.jl branching_process 0.95 10 50 4000 42")
    println()
    println("6) bayesian_update")
    println("   Purpose: Run Beta-Binomial Bayesian updating with posterior diagnostics and credible interval.")
    println("   Command:")
    println("   julia --project=. src/start.jl bayesian_update <prior_alpha> <prior_beta> <observed_successes> <observed_failures> [posterior_samples] [random_seed] [--outdir <folder>] [--name <base_filename>]")
    println("   Example:")
    println("   julia --project=. src/start.jl bayesian_update 2.0 2.0 37 21 20000 42")
    println()
    println("7) data_ingest")
    println("   Purpose: Normalize external data files (.json/.xml/.csv/.tsv/.txt) into a unified CSV and report.")
    println("   Command:")
    println("   julia --project=. src/start.jl data_ingest <input_file_path> [--format <auto|json|xml|csv|tsv|txt>] [--outdir <folder>] [--name <base_filename>]")
    println("   Example:")
    println("   julia --project=. src/start.jl data_ingest data/source.json --format auto")
    println()
    println("8) secretary_theorem")
    println("   Purpose: Solve the Secretary Problem (37% rule) with exact finite-N curve and Monte Carlo validation.")
    println("   Command:")
    println("   julia --project=. src/start.jl secretary_theorem <number_of_candidates> [number_of_trials] [random_seed] [--outdir <folder>] [--name <base_filename>]")
    println("   Example:")
    println("   julia --project=. src/start.jl secretary_theorem 100 30000 42")
    println()
    println("9) scenario")
    println("   Purpose: Run a YAML scenario file with one or more theorem runs.")
    println("   Command:")
    println("   julia --project=. src/start.jl scenario <scenario_file.yaml> [--outdir <folder>] [--name <run_name_prefix>] [--continue-on-error] [--only-tag <tag>] [--tag-mode <any|all>] [--dry-run]")
    println("   Example:")
    println("   julia --project=. src/start.jl scenario examples/scenarios/growth_matrix.yaml --outdir output --only-tag smoke --tag-mode any")
    println()
    println("Tip: Use --help to print this guide anytime.")
    println("Tip: Run with no command to start interactive beginner mode.")
    println("Tip: You can also run: julia --project=. src/start.jl interactive")
    println("Tip: Optional output flags for non-interactive mode: --outdir <folder>, --name <base_filename>")
    println("Tip: Add --perf to any command to print wall-time and thread usage for that run.")
    println("Tip: For multi-core speed, launch with: julia --threads auto --project=. src/start.jl <command> ...")
    println("Tip: Optional NUMA pinning: set JFP_ENABLE_NUMA=1 and install ThreadPinning.jl.")
    println("Tip: Each run saves charts (.png/.svg), a summary text file, CSV data, and a rich HTML report into the output folder.")
    return nothing
end

function parse_output_options(args::Vector{String}, default_prefix::String)::Tuple{Vector{String}, OutputOptions}
    positional = String[]
    outdir = "output"
    base_filename::Union{Nothing, String} = nothing

    i = 1
    while i <= length(args)
        token = args[i]
        if token == "--outdir"
            i < length(args) || error("Missing value for --outdir. Example: --outdir output")
            outdir = args[i + 1]
            i += 2
        elseif token == "--name"
            i < length(args) || error("Missing value for --name. Example: --name my_run")
            base_filename = args[i + 1]
            i += 2
        else
            push!(positional, token)
            i += 1
        end
    end

    resolved_name = isnothing(base_filename) ? default_run_name(default_prefix) : base_filename
    return positional, OutputOptions(outdir, resolved_name)
end

function parse_global_flags(args::Vector{String})::Tuple{Vector{String}, Bool}
    filtered = String[]
    perf_mode = false
    for token in args
        if token == "--perf"
            perf_mode = true
        else
            push!(filtered, token)
        end
    end
    return filtered, perf_mode
end

function _history_value(result, key::Symbol)::String
    if hasproperty(result, key)
        return string(getproperty(result, key))
    end
    return ""
end

function append_run_history(command::String, options::OutputOptions, result)::Nothing
    mkpath(options.outdir)
    history_path = joinpath(options.outdir, "run_history.csv")
    expected_header = "timestamp,command,base_filename,png_path,svg_path,summary_path,data_path,report_path"

    if isfile(history_path)
        lines = readlines(history_path)
        if isempty(lines) || lines[1] != expected_header
            upgraded = String[]
            push!(upgraded, expected_header)
            for idx in 2:length(lines)
                row = lines[idx]
                if isempty(strip(row))
                    continue
                end
                fields = split(row, ",")
                if length(fields) < 8
                    push!(upgraded, string(row, ","))
                else
                    push!(upgraded, row)
                end
            end
            open(history_path, "w") do io
                for line in upgraded
                    println(io, line)
                end
            end
        end
    end

    is_new_file = !isfile(history_path)

    open(history_path, "a") do io
        if is_new_file
            println(io, expected_header)
        end
        println(
            io,
            string(
                Dates.format(now(), dateformat"yyyy-mm-ddTHH:MM:SS"),
                ",",
                command,
                ",",
                options.base_filename,
                ",",
                _history_value(result, :png_path),
                ",",
                _history_value(result, :svg_path),
                ",",
                _history_value(result, :summary_path),
                ",",
                _history_value(result, :data_path),
                ",",
                _history_value(result, :report_path),
            ),
        )
    end

    println("Run history updated: $(history_path)")
    return nothing
end

function parse_int64(raw::AbstractString, label::AbstractString)::Int64
    try
        return parse(Int64, raw)
    catch
        error("Could not read $(label). Please enter a whole number. You entered: '$(raw)'.")
    end
end

function parse_float64(raw::AbstractString, label::AbstractString)::Float64
    try
        return parse(Float64, raw)
    catch
        error("Could not read $(label). Please enter a decimal number. You entered: '$(raw)'.")
    end
end

function prompt_text(parameter_name::AbstractString, explanation::AbstractString; default::Union{Nothing, String} = nothing)::String
    if isnothing(default)
        print("$(parameter_name) - $(explanation): ")
    else
        print("$(parameter_name) - $(explanation) [default: $(default)]: ")
    end

    value = strip(readline())
    if isempty(value) && !isnothing(default)
        return default
    end
    return value
end

function prompt_int64(parameter_name::AbstractString, explanation::AbstractString; default::Union{Nothing, Int64} = nothing)::Int64
    while true
        default_raw = isnothing(default) ? nothing : string(default)
        raw = prompt_text(parameter_name, explanation; default = default_raw)
        try
            return parse(Int64, raw)
        catch
            println("Please enter a whole number for $(parameter_name).")
        end
    end
end

function prompt_float64(parameter_name::AbstractString, explanation::AbstractString; default::Union{Nothing, Float64} = nothing)::Float64
    while true
        default_raw = isnothing(default) ? nothing : string(default)
        raw = prompt_text(parameter_name, explanation; default = default_raw)
        try
            return parse(Float64, raw)
        catch
            println("Please enter a decimal number for $(parameter_name).")
        end
    end
end

function prompt_output_config(default_prefix::String)::Tuple{String, String}
    output_folder = prompt_text("output_folder", "Folder where files should be saved", default = "output")
    file_base_name = prompt_text("file_base_name", "Base name for saved files", default = default_run_name(default_prefix))
    return output_folder, file_base_name
end

function run_interactive_gamblers_ruin()::Nothing
    println()
    println("Interactive Mode: Absorbing Random Walk")
    println("Answer each parameter below.")

    count_name = prompt_text("what_are_you_counting", "Short name for your measured quantity (examples: score, population, quality points)", default = "units")
    step_name = prompt_text("step_name", "Name for each process step (examples: rounds, iterations, time steps)", default = "steps")

    start_money = prompt_int64("start_level", "Starting value of your quantity")
    target_money = prompt_int64("target_level", "Upper boundary value you want to reach")
    chance_to_win_each_round = prompt_float64("up_step_probability", "Probability of moving +1 in one step, between 0 and 1")
    number_of_simulations = prompt_int64("number_of_simulations", "How many alternate futures to simulate")
    max_rounds_per_simulation = prompt_int64("max_steps_per_simulation", "Maximum steps in each simulated future")
    random_seed = prompt_int64("random_seed", "Random seed for reproducible results", default = Int64(20260320))
    outdir, base_filename = prompt_output_config("random_walk")

    println()
    println("Running random-walk boundary simulation with your inputs...")
    load_random_walk_module()
    rw_mod = Base.invokelatest(getfield, Main, :RandomWalkBoundary)
    rw_ctor = Base.invokelatest(getfield, rw_mod, :RandomWalkParams)
    rw_run = Base.invokelatest(getfield, rw_mod, :run_simulation)
    params = Base.invokelatest(rw_ctor, start_money, target_money, chance_to_win_each_round, number_of_simulations, max_rounds_per_simulation, random_seed)
    Base.invokelatest(rw_run, params; count_name = count_name, step_name = step_name, outdir = outdir, base_filename = base_filename)
    return nothing
end

function run_interactive_viral_trend()::Nothing
    println()
    println("Interactive Mode: Viral Trend")
    println("Answer each parameter below.")

    tracked_name = prompt_text("what_are_you_counting", "What does this trend track? (examples: people, users, views)", default = "people")
    time_unit = prompt_text("time_unit", "Time unit for this simulation (examples: days, weeks, hours)", default = "days")

    spread_rate = prompt_float64("spread_rate", "How quickly infection spreads (beta)")
    recovery_rate = prompt_float64("recovery_rate", "How quickly infected people recover (gamma)")
    start_susceptible = prompt_float64("start_susceptible", "Starting susceptible fraction (usually near 1.0)")
    start_infected = prompt_float64("start_infected", "Starting infected fraction")
    start_recovered = prompt_float64("start_recovered", "Starting recovered fraction")
    days_to_simulate = prompt_float64("days_to_simulate", "Total days to model")
    time_step_days = prompt_float64("time_step_days", "Time gap between saved points in days", default = 0.25)
    outdir, base_filename = prompt_output_config("viral_trend")

    println()
    println("Running Viral Trend with your inputs...")
    load_viral_trend_module()
    vt_mod = Base.invokelatest(getfield, Main, :ViralTrend)
    vt_ctor = Base.invokelatest(getfield, vt_mod, :SIRParams)
    vt_run = Base.invokelatest(getfield, vt_mod, :run_prediction)
    params = Base.invokelatest(vt_ctor, spread_rate, recovery_rate, start_susceptible, start_infected, start_recovered, days_to_simulate, time_step_days)
    Base.invokelatest(vt_run, params; tracked_name = tracked_name, time_unit = time_unit, outdir = outdir, base_filename = base_filename)
    return nothing
end

function run_interactive_wait_time()::Nothing
    println()
    println("Interactive Mode: Wait Time")
    println("Answer each parameter below.")

    queue_item_name = prompt_text("what_is_waiting", "What is waiting in line? (examples: people, jobs, requests)", default = "people")
    time_unit = prompt_text("time_unit", "Time unit for rates and waits (examples: minutes, hours, days)", default = "time unit")
    outdir, base_filename = prompt_output_config("wait_time")

    load_wait_time_module()
    wt_mod = Base.invokelatest(getfield, Main, :WaitTimeOracle)
    wt_ctor = Base.invokelatest(getfield, wt_mod, :QueueParams)
    wt_run = Base.invokelatest(getfield, wt_mod, :run_oracle)
    wt_validate = Base.invokelatest(getfield, wt_mod, :validate)

    while true
        arrivals_per_time_unit = prompt_float64("arrivals_per_time_unit", "Average incoming jobs/people per time unit")
        service_per_server_per_time_unit = prompt_float64("service_per_server_per_time_unit", "Average completed jobs per server per time unit")
        number_of_servers = prompt_int64("number_of_servers", "How many servers/workers are serving", default = Int64(1))
        max_people_to_plot = prompt_int64("max_people_to_plot", "Largest people count to show on bar chart", default = Int64(25))

        if arrivals_per_time_unit >= number_of_servers * service_per_server_per_time_unit
            minimum_servers = floor(Int64, arrivals_per_time_unit / service_per_server_per_time_unit) + 1
            minimum_service_per_server = arrivals_per_time_unit / number_of_servers
            println()
            println("That queue setup is unstable, so wait time would grow without limit.")
            println("Need: arrivals_per_time_unit < number_of_servers * service_per_server_per_time_unit")
            println("Try either:")
            println("  - Increase servers to at least $(minimum_servers)")
            println("  - Or increase service rate per server to greater than $(round(minimum_service_per_server, digits = 6))")
            println("Let's enter these queue numbers again.")
            println()
            continue
        end

        params = Base.invokelatest(wt_ctor, arrivals_per_time_unit, service_per_server_per_time_unit, number_of_servers, max_people_to_plot)

        try
            Base.invokelatest(wt_validate, params)
            println()
            println("Running Wait Time with your inputs...")
            Base.invokelatest(wt_run, params; queue_item_name = queue_item_name, time_unit = time_unit, outdir = outdir, base_filename = base_filename)
            return nothing
        catch err
            if err isa ArgumentError
                println()
                println("Input issue: $(err)")
                println("Please enter the queue numbers again.")
                println()
            else
                rethrow(err)
            end
        end
    end

    return nothing
end

function run_interactive()::Nothing
    println("Julia Future Predictor - Interactive Beginner Mode")
    println("Choose what you want to calculate:")
    println("  1) Random-walk boundary probability")
    println("  2) Viral trend prediction (SIR)")
    println("  3) Queue wait time prediction")
    println("  4) Markov chain convergence")
    println("  5) Branching process extinction")
    println("  6) Bayesian updating")
    println("  7) Data ingest and normalization")
    println("  8) Secretary theorem optimal stopping")

    choice = prompt_int64("choice", "Enter 1 to 8")
    if choice == 1
        run_interactive_gamblers_ruin()
    elseif choice == 2
        run_interactive_viral_trend()
    elseif choice == 3
        run_interactive_wait_time()
    elseif choice == 4
        run_interactive_markov_chain()
    elseif choice == 5
        run_interactive_branching_process()
    elseif choice == 6
        run_interactive_bayesian_update()
    elseif choice == 7
        run_interactive_data_ingest()
    elseif choice == 8
        run_interactive_secretary_theorem()
    else
        error("Invalid choice. Please run again and choose 1, 2, 3, 4, 5, 6, 7, or 8.")
    end

    return nothing
end

function run_gamblers_ruin(args::Vector{String})::Nothing
    positional_args, output_options = parse_output_options(args, "random_walk")

    if !(length(positional_args) in (5, 6))
        error("random_walk needs 5 required inputs plus optional random_seed. Run with --help to see each input explained.")
    end

    initial = parse_int64(positional_args[1], "start_level")
    goal = parse_int64(positional_args[2], "target_level")
    p_win = parse_float64(positional_args[3], "up_step_probability")
    n_paths = parse_int64(positional_args[4], "number_of_simulations")
    max_steps = parse_int64(positional_args[5], "max_steps_per_simulation")
    seed = length(positional_args) == 6 ? parse_int64(positional_args[6], "random_seed") : Int64(20260320)

    load_random_walk_module()
    rw_mod = Base.invokelatest(getfield, Main, :RandomWalkBoundary)
    rw_ctor = Base.invokelatest(getfield, rw_mod, :RandomWalkParams)
    rw_run = Base.invokelatest(getfield, rw_mod, :run_simulation)
    params = Base.invokelatest(rw_ctor, initial, goal, p_win, n_paths, max_steps, seed)
    result = Base.invokelatest(rw_run, params; outdir = output_options.outdir, base_filename = output_options.base_filename)
    append_run_history("random_walk", output_options, result)
    return nothing
end

function run_viral_trend(args::Vector{String})::Nothing
    positional_args, output_options = parse_output_options(args, "viral_trend")

    if !(length(positional_args) in (6, 7))
        error("viral_trend needs 6 required inputs plus optional time_step_days. Run with --help to see each input explained.")
    end

    beta = parse_float64(positional_args[1], "spread_rate")
    gamma = parse_float64(positional_args[2], "recovery_rate")
    s0 = parse_float64(positional_args[3], "start_susceptible")
    i0 = parse_float64(positional_args[4], "start_infected")
    r0 = parse_float64(positional_args[5], "start_recovered")
    tmax = parse_float64(positional_args[6], "days_to_simulate")
    dt = length(positional_args) == 7 ? parse_float64(positional_args[7], "time_step_days") : 0.25

    load_viral_trend_module()
    vt_mod = Base.invokelatest(getfield, Main, :ViralTrend)
    vt_ctor = Base.invokelatest(getfield, vt_mod, :SIRParams)
    vt_run = Base.invokelatest(getfield, vt_mod, :run_prediction)
    params = Base.invokelatest(vt_ctor, beta, gamma, s0, i0, r0, tmax, dt)
    result = Base.invokelatest(vt_run, params; outdir = output_options.outdir, base_filename = output_options.base_filename)
    append_run_history("viral_trend", output_options, result)
    return nothing
end

function run_wait_time(args::Vector{String})::Nothing
    positional_args, output_options = parse_output_options(args, "wait_time")

    if !(length(positional_args) in (2, 3, 4))
        error("wait_time needs 2 required inputs and optional number_of_servers and max_people_to_plot. Run with --help to see each input explained.")
    end

    lambda = parse_float64(positional_args[1], "arrivals_per_time_unit")
    mu = parse_float64(positional_args[2], "service_per_server_per_time_unit")
    servers = length(positional_args) >= 3 ? parse_int64(positional_args[3], "number_of_servers") : Int64(1)
    max_n = length(positional_args) == 4 ? parse_int64(positional_args[4], "max_people_to_plot") : Int64(25)

    load_wait_time_module()
    wt_mod = Base.invokelatest(getfield, Main, :WaitTimeOracle)
    wt_ctor = Base.invokelatest(getfield, wt_mod, :QueueParams)
    wt_run = Base.invokelatest(getfield, wt_mod, :run_oracle)
    params = Base.invokelatest(wt_ctor, lambda, mu, servers, max_n)
    result = Base.invokelatest(wt_run, params; outdir = output_options.outdir, base_filename = output_options.base_filename)
    append_run_history("wait_time", output_options, result)
    return nothing
end

function run_markov_chain(args::Vector{String})::Nothing
    positional_args, output_options = parse_output_options(args, "markov_chain")

    if !(length(positional_args) in (5, 6))
        error("markov_chain needs 5 required inputs plus optional random_seed. Run with --help to see each input explained.")
    end

    p01 = parse_float64(positional_args[1], "p01")
    p10 = parse_float64(positional_args[2], "p10")
    start_p1 = parse_float64(positional_args[3], "start_state1_probability")
    n_steps = parse_int64(positional_args[4], "number_of_steps")
    n_paths = parse_int64(positional_args[5], "number_of_paths")
    seed = length(positional_args) == 6 ? parse_int64(positional_args[6], "random_seed") : Int64(20260320)

    load_markov_chain_module()
    mc_mod = Base.invokelatest(getfield, Main, :MarkovChainOracle)
    mc_ctor = Base.invokelatest(getfield, mc_mod, :MarkovParams)
    mc_run = Base.invokelatest(getfield, mc_mod, :run_oracle)
    params = Base.invokelatest(mc_ctor, p01, p10, start_p1, n_steps, n_paths, seed)
    result = Base.invokelatest(mc_run, params; outdir = output_options.outdir, base_filename = output_options.base_filename)
    append_run_history("markov_chain", output_options, result)
    return nothing
end

function run_branching_process(args::Vector{String})::Nothing
    positional_args, output_options = parse_output_options(args, "branching_process")

    if !(length(positional_args) in (4, 5))
        error("branching_process needs 4 required inputs plus optional random_seed. Run with --help to see each input explained.")
    end

    offspring_mean = parse_float64(positional_args[1], "offspring_mean")
    start_population = parse_int64(positional_args[2], "start_population")
    n_generations = parse_int64(positional_args[3], "number_of_generations")
    n_lineages = parse_int64(positional_args[4], "number_of_lineages")
    seed = length(positional_args) == 5 ? parse_int64(positional_args[5], "random_seed") : Int64(20260320)

    load_branching_process_module()
    bp_mod = Base.invokelatest(getfield, Main, :BranchingProcessOracle)
    bp_ctor = Base.invokelatest(getfield, bp_mod, :BranchingParams)
    bp_run = Base.invokelatest(getfield, bp_mod, :run_oracle)
    params = Base.invokelatest(bp_ctor, offspring_mean, start_population, n_generations, n_lineages, seed)
    result = Base.invokelatest(bp_run, params; outdir = output_options.outdir, base_filename = output_options.base_filename)
    append_run_history("branching_process", output_options, result)
    return nothing
end

function run_bayesian_update(args::Vector{String})::Nothing
    positional_args, output_options = parse_output_options(args, "bayesian_update")

    if !(length(positional_args) in (4, 5, 6))
        error("bayesian_update needs 4 required inputs and optional posterior_samples and random_seed. Run with --help to see each input explained.")
    end

    prior_alpha = parse_float64(positional_args[1], "prior_alpha")
    prior_beta = parse_float64(positional_args[2], "prior_beta")
    observed_successes = parse_int64(positional_args[3], "observed_successes")
    observed_failures = parse_int64(positional_args[4], "observed_failures")
    posterior_samples = length(positional_args) >= 5 ? parse_int64(positional_args[5], "posterior_samples") : Int64(20000)
    seed = length(positional_args) == 6 ? parse_int64(positional_args[6], "random_seed") : Int64(20260320)

    load_bayesian_update_module()
    bu_mod = Base.invokelatest(getfield, Main, :BayesianUpdateOracle)
    bu_ctor = Base.invokelatest(getfield, bu_mod, :BayesianParams)
    bu_run = Base.invokelatest(getfield, bu_mod, :run_oracle)
    params = Base.invokelatest(bu_ctor, prior_alpha, prior_beta, observed_successes, observed_failures, posterior_samples, seed)
    result = Base.invokelatest(bu_run, params; outdir = output_options.outdir, base_filename = output_options.base_filename)
    append_run_history("bayesian_update", output_options, result)
    return nothing
end

function run_data_ingest(args::Vector{String})::Nothing
    positional_args, output_options = parse_output_options(args, "data_ingest")

    format = "auto"
    filtered = String[]
    i = 1
    while i <= length(positional_args)
        token = positional_args[i]
        if token == "--format"
            i < length(positional_args) || error("Missing value for --format. Example: --format json")
            format = lowercase(positional_args[i + 1])
            i += 2
        else
            push!(filtered, token)
            i += 1
        end
    end

    if length(filtered) != 1
        error("data_ingest requires exactly one input file path. Run with --help for examples.")
    end

    input_path = filtered[1]

    load_data_ingestor_module()
    di_mod = Base.invokelatest(getfield, Main, :DataIngestor)
    di_ctor = Base.invokelatest(getfield, di_mod, :IngestParams)
    di_run = Base.invokelatest(getfield, di_mod, :run_handler)
    params = Base.invokelatest(di_ctor, input_path, format)
    result = Base.invokelatest(di_run, params; outdir = output_options.outdir, base_filename = output_options.base_filename)
    append_run_history("data_ingest", output_options, result)
    return nothing
end

function run_secretary_theorem(args::Vector{String})::Nothing
    positional_args, output_options = parse_output_options(args, "secretary_theorem")

    if !(length(positional_args) in (1, 2, 3))
        error("secretary_theorem needs 1 required input and optional number_of_trials and random_seed. Run with --help to see each input explained.")
    end

    n_candidates = parse_int64(positional_args[1], "number_of_candidates")
    n_trials = length(positional_args) >= 2 ? parse_int64(positional_args[2], "number_of_trials") : Int64(30000)
    seed = length(positional_args) == 3 ? parse_int64(positional_args[3], "random_seed") : Int64(20260320)

    load_secretary_module()
    st_mod = Base.invokelatest(getfield, Main, :SecretaryOracle)
    st_ctor = Base.invokelatest(getfield, st_mod, :SecretaryParams)
    st_run = Base.invokelatest(getfield, st_mod, :run_oracle)
    params = Base.invokelatest(st_ctor, n_candidates, n_trials, seed)
    result = Base.invokelatest(st_run, params; outdir = output_options.outdir, base_filename = output_options.base_filename)
    append_run_history("secretary_theorem", output_options, result)
    return nothing
end

function run_interactive_markov_chain()::Nothing
    println()
    println("Interactive Mode: Markov Chain Convergence")
    println("Answer each parameter below.")

    state0_name = prompt_text("state_0_name", "Label for state 0", default = "state_0")
    state1_name = prompt_text("state_1_name", "Label for state 1", default = "state_1")

    p01 = prompt_float64("p01", "Probability of moving from state 0 to state 1")
    p10 = prompt_float64("p10", "Probability of moving from state 1 to state 0")
    start_state1_probability = prompt_float64("start_state1_probability", "Starting probability of state 1", default = 0.5)
    n_steps = prompt_int64("number_of_steps", "How many Markov steps to simulate", default = Int64(200))
    n_paths = prompt_int64("number_of_paths", "How many independent paths to simulate", default = Int64(5000))
    random_seed = prompt_int64("random_seed", "Random seed for reproducible results", default = Int64(20260320))
    outdir, base_filename = prompt_output_config("markov_chain")

    println()
    println("Running Markov chain convergence simulation with your inputs...")
    load_markov_chain_module()
    mc_mod = Base.invokelatest(getfield, Main, :MarkovChainOracle)
    mc_ctor = Base.invokelatest(getfield, mc_mod, :MarkovParams)
    mc_run = Base.invokelatest(getfield, mc_mod, :run_oracle)
    params = Base.invokelatest(mc_ctor, p01, p10, start_state1_probability, n_steps, n_paths, random_seed)
    Base.invokelatest(mc_run, params; state0_name = state0_name, state1_name = state1_name, outdir = outdir, base_filename = base_filename)
    return nothing
end

function run_interactive_branching_process()::Nothing
    println()
    println("Interactive Mode: Branching Process Extinction")
    println("Answer each parameter below.")

    population_name = prompt_text("population_name", "Name of the branching quantity", default = "population")
    offspring_mean = prompt_float64("offspring_mean", "Mean offspring count per individual per generation")
    start_population = prompt_int64("start_population", "Initial population at generation 0", default = Int64(10))
    n_generations = prompt_int64("number_of_generations", "How many generations to simulate", default = Int64(50))
    n_lineages = prompt_int64("number_of_lineages", "How many independent lineages to simulate", default = Int64(4000))
    random_seed = prompt_int64("random_seed", "Random seed for reproducible results", default = Int64(20260320))
    outdir, base_filename = prompt_output_config("branching_process")

    println()
    println("Running branching process oracle with your inputs...")
    load_branching_process_module()
    bp_mod = Base.invokelatest(getfield, Main, :BranchingProcessOracle)
    bp_ctor = Base.invokelatest(getfield, bp_mod, :BranchingParams)
    bp_run = Base.invokelatest(getfield, bp_mod, :run_oracle)
    params = Base.invokelatest(bp_ctor, offspring_mean, start_population, n_generations, n_lineages, random_seed)
    Base.invokelatest(bp_run, params; population_name = population_name, outdir = outdir, base_filename = base_filename)
    return nothing
end

function run_interactive_bayesian_update()::Nothing
    println()
    println("Interactive Mode: Bayesian Updating")
    println("Answer each parameter below.")

    event_name = prompt_text("event_name", "Name of the success event", default = "success")
    prior_alpha = prompt_float64("prior_alpha", "Prior alpha for Beta(alpha, beta)", default = 2.0)
    prior_beta = prompt_float64("prior_beta", "Prior beta for Beta(alpha, beta)", default = 2.0)
    observed_successes = prompt_int64("observed_successes", "Number of observed successes", default = Int64(37))
    observed_failures = prompt_int64("observed_failures", "Number of observed failures", default = Int64(21))
    posterior_samples = prompt_int64("posterior_samples", "Posterior Monte Carlo sample count", default = Int64(20000))
    random_seed = prompt_int64("random_seed", "Random seed for reproducible results", default = Int64(20260320))
    outdir, base_filename = prompt_output_config("bayesian_update")

    println()
    println("Running Bayesian update oracle with your inputs...")
    load_bayesian_update_module()
    bu_mod = Base.invokelatest(getfield, Main, :BayesianUpdateOracle)
    bu_ctor = Base.invokelatest(getfield, bu_mod, :BayesianParams)
    bu_run = Base.invokelatest(getfield, bu_mod, :run_oracle)
    params = Base.invokelatest(bu_ctor, prior_alpha, prior_beta, observed_successes, observed_failures, posterior_samples, random_seed)
    Base.invokelatest(bu_run, params; event_name = event_name, outdir = outdir, base_filename = base_filename)
    return nothing
end

function run_interactive_data_ingest()::Nothing
    println()
    println("Interactive Mode: Data Ingest")
    println("Answer each parameter below.")

    input_path = prompt_text("input_file_path", "Path to source data file (.json, .xml, .csv, .tsv, .txt)")
    format = lowercase(prompt_text("format", "Format override: auto/json/xml/csv/tsv/txt", default = "auto"))
    outdir, base_filename = prompt_output_config("data_ingest")

    println()
    println("Running data ingest with your inputs...")
    load_data_ingestor_module()
    di_mod = Base.invokelatest(getfield, Main, :DataIngestor)
    di_ctor = Base.invokelatest(getfield, di_mod, :IngestParams)
    di_run = Base.invokelatest(getfield, di_mod, :run_handler)
    params = Base.invokelatest(di_ctor, input_path, format)
    Base.invokelatest(di_run, params; outdir = outdir, base_filename = base_filename)
    return nothing
end

function run_interactive_secretary_theorem()::Nothing
    println()
    println("Interactive Mode: Secretary Theorem Optimal Stopping")
    println("Answer each parameter below.")

    n_candidates = prompt_int64("number_of_candidates", "How many sequential candidates are in your pool", default = Int64(100))
    n_trials = prompt_int64("number_of_trials", "How many Monte Carlo trials to run", default = Int64(30000))
    random_seed = prompt_int64("random_seed", "Random seed for reproducible results", default = Int64(20260320))
    outdir, base_filename = prompt_output_config("secretary_theorem")

    println()
    println("Running secretary theorem oracle with your inputs...")
    load_secretary_module()
    st_mod = Base.invokelatest(getfield, Main, :SecretaryOracle)
    st_ctor = Base.invokelatest(getfield, st_mod, :SecretaryParams)
    st_run = Base.invokelatest(getfield, st_mod, :run_oracle)
    params = Base.invokelatest(st_ctor, n_candidates, n_trials, random_seed)
    Base.invokelatest(st_run, params; outdir = outdir, base_filename = base_filename)
    return nothing
end

function main(args::Vector{String} = ARGS)::Nothing
    configure_parallel_runtime()

    args, perf_mode = parse_global_flags(args)

    if isempty(args)
        run_interactive()
        return nothing
    end

    cmd = args[1]
    cmd_args = args[2:end]

    if cmd in ("-h", "--help", "help")
        usage()
        return nothing
    end

    execute = function ()
        if cmd == "interactive"
            run_interactive()
        elseif cmd in ("gamblers_ruin", "random_walk")
            run_gamblers_ruin(cmd_args)
        elseif cmd == "viral_trend"
            run_viral_trend(cmd_args)
        elseif cmd == "wait_time"
            run_wait_time(cmd_args)
        elseif cmd == "markov_chain"
            run_markov_chain(cmd_args)
        elseif cmd == "branching_process"
            run_branching_process(cmd_args)
        elseif cmd == "bayesian_update"
            run_bayesian_update(cmd_args)
        elseif cmd == "data_ingest"
            run_data_ingest(cmd_args)
        elseif cmd == "secretary_theorem"
            run_secretary_theorem(cmd_args)
        elseif cmd == "scenario"
            run_scenario(cmd_args)
        else
            error("Unknown command '$(cmd)'. Use --help to see available commands.")
        end
    end

    try
        if perf_mode
            elapsed_seconds = @elapsed execute()
            println("=== Performance Summary ===")
            println("Command: $(cmd)")
            println("Elapsed wall time: $(round(elapsed_seconds, digits = 3)) seconds")
            println("Julia threads: $(nthreads())")
            try
                println("BLAS threads: $(LinearAlgebra.BLAS.get_num_threads())")
            catch
            end
        else
            execute()
        end
    catch err
        println("Error: $(err)")
        println()
        usage()
        rethrow(err)
    end

    return nothing
end

if abspath(PROGRAM_FILE) == @__FILE__
    main()
end
