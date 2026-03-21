using YAML

const SCENARIO_DEFAULT_SEED = Int64(20260320)
const SUPPORTED_SCENARIO_THEOREMS = (
    "random_walk",
    "viral_trend",
    "wait_time",
    "markov_chain",
    "branching_process",
    "bayesian_update",
    "secretary_theorem",
)
const SCENARIO_ALLOWED_SPEC_KEYS = Set(["name", "description", "defaults", "runs"])
const SCENARIO_ALLOWED_RUN_KEYS = Set(["id", "theorem", "params", "output", "enabled", "tags"])
const SCENARIO_ALLOWED_OUTPUT_KEYS = Set(["directory", "name"])
const SCENARIO_ALLOWED_DEFAULTS_KEYS = Set(["output", "behavior"])
const SCENARIO_ALLOWED_DEFAULTS_OUTPUT_KEYS = Set(["directory", "name_prefix"])
const SCENARIO_ALLOWED_DEFAULTS_BEHAVIOR_KEYS = Set(["continue_on_error"])

const SCENARIO_THEOREM_ALIASES = Dict(
    "gamblers_ruin" => "random_walk",
    "randomwalk" => "random_walk",
    "sir" => "viral_trend",
    "sir_model" => "viral_trend",
    "queue" => "wait_time",
    "queueing" => "wait_time",
    "markov" => "markov_chain",
    "branching" => "branching_process",
    "bayesian" => "bayesian_update",
    "secretary" => "secretary_theorem",
)

const SCENARIO_PARAM_ALIASES = Dict{String, Dict{String, Vector{String}}}(
    "random_walk" => Dict(
        "initial_level" => ["initial_level", "start_level"],
        "target_level" => ["target_level", "goal_level"],
        "up_step_probability" => ["up_step_probability", "p_win"],
        "number_of_simulations" => ["number_of_simulations", "n_paths"],
        "max_steps_per_simulation" => ["max_steps_per_simulation", "max_steps"],
        "random_seed" => ["random_seed", "rng_seed", "seed"],
    ),
    "viral_trend" => Dict(
        "spread_rate" => ["spread_rate", "beta"],
        "recovery_rate" => ["recovery_rate", "gamma"],
        "start_susceptible" => ["start_susceptible", "s0"],
        "start_infected" => ["start_infected", "i0"],
        "start_recovered" => ["start_recovered", "r0"],
        "days_to_simulate" => ["days_to_simulate", "tmax"],
        "time_step_days" => ["time_step_days", "dt"],
    ),
    "wait_time" => Dict(
        "arrivals_per_time_unit" => ["arrivals_per_time_unit", "arrival_rate", "lambda"],
        "service_per_server_per_time_unit" => ["service_per_server_per_time_unit", "service_rate", "mu"],
        "number_of_servers" => ["number_of_servers", "servers"],
        "max_people_to_plot" => ["max_people_to_plot", "max_n"],
    ),
    "markov_chain" => Dict(
        "p01" => ["p01"],
        "p10" => ["p10"],
        "start_state1_probability" => ["start_state1_probability", "start_p1"],
        "number_of_steps" => ["number_of_steps", "n_steps"],
        "number_of_paths" => ["number_of_paths", "n_paths"],
        "random_seed" => ["random_seed", "rng_seed", "seed"],
    ),
    "branching_process" => Dict(
        "offspring_mean" => ["offspring_mean"],
        "start_population" => ["start_population"],
        "number_of_generations" => ["number_of_generations", "n_generations"],
        "number_of_lineages" => ["number_of_lineages", "n_lineages"],
        "random_seed" => ["random_seed", "rng_seed", "seed"],
    ),
    "bayesian_update" => Dict(
        "prior_alpha" => ["prior_alpha"],
        "prior_beta" => ["prior_beta"],
        "observed_successes" => ["observed_successes"],
        "observed_failures" => ["observed_failures"],
        "posterior_samples" => ["posterior_samples"],
        "random_seed" => ["random_seed", "rng_seed", "seed"],
    ),
    "secretary_theorem" => Dict(
        "number_of_candidates" => ["number_of_candidates", "n_candidates"],
        "number_of_trials" => ["number_of_trials", "n_trials"],
        "random_seed" => ["random_seed", "rng_seed", "seed"],
    ),
)

function _scenario_error(msg::AbstractString)
    throw(ArgumentError("Scenario DSL error: " * String(msg)))
end

function _validate_allowed_keys(dict::Dict{String, Any}, allowed::Set{String}, context::AbstractString)::Nothing
    extras = sort([k for k in keys(dict) if !(k in allowed)])
    if !isempty(extras)
        _scenario_error("$(context) has unknown field(s): $(join(extras, ", ")).")
    end
    return nothing
end

function _collect_aliases(alias_map::Dict{String, Vector{String}})::Set{String}
    out = Set{String}()
    for values in values(alias_map)
        for key in values
            push!(out, key)
        end
    end
    return out
end

function _validate_no_unknown_params(theorem::String, params_dict::Dict{String, Any}, context::AbstractString)::Nothing
    alias_map = get(SCENARIO_PARAM_ALIASES, theorem, Dict{String, Vector{String}}())
    allowed_keys = _collect_aliases(alias_map)
    extras = sort([k for k in keys(params_dict) if !(k in allowed_keys)])
    if !isempty(extras)
        _scenario_error("$(context) contains unknown parameter(s) for theorem '$(theorem)': $(join(extras, ", ")).")
    end
    return nothing
end

function _csv_escape(value::AbstractString)::String
    if occursin(',', value) || occursin('"', value) || occursin('\n', value)
        return string('"', replace(value, '"' => "\"\""), '"')
    end
    return value
end

function _as_dict(value, context::AbstractString)::Dict{String, Any}
    value isa Dict || _scenario_error("$(context) must be a mapping/object.")
    out = Dict{String, Any}()
    for (k, v) in value
        out[string(k)] = v
    end
    return out
end

function _as_vector(value, context::AbstractString)::Vector{Any}
    value isa AbstractVector || _scenario_error("$(context) must be a list/array.")
    return collect(value)
end

function _get_with_aliases(dict::Dict{String, Any}, aliases::Vector{String}, context::AbstractString; required::Bool = true, default = nothing)
    for key in aliases
        if haskey(dict, key)
            return dict[key]
        end
    end
    if required
        _scenario_error("$(context) is missing required field. Expected one of: $(join(aliases, ", ")).")
    end
    return default
end

function _to_string(value, context::AbstractString)::String
    value isa AbstractString || _scenario_error("$(context) must be a string.")
    return strip(String(value))
end

function _to_int64(value, context::AbstractString)::Int64
    if value isa Int64
        return value
    elseif value isa Integer
        return Int64(value)
    elseif value isa AbstractFloat
        isfinite(value) || _scenario_error("$(context) must be finite.")
        round(value) == value || _scenario_error("$(context) must be a whole number.")
        return Int64(round(value))
    elseif value isa AbstractString
        try
            return parse(Int64, strip(value))
        catch
            _scenario_error("$(context) must be a whole number.")
        end
    else
        _scenario_error("$(context) must be a whole number.")
    end
end

function _to_float64(value, context::AbstractString)::Float64
    if value isa Float64
        return value
    elseif value isa AbstractFloat
        return Float64(value)
    elseif value isa Integer
        return Float64(value)
    elseif value isa AbstractString
        try
            return parse(Float64, strip(value))
        catch
            _scenario_error("$(context) must be a decimal number.")
        end
    else
        _scenario_error("$(context) must be a decimal number.")
    end
end

function _to_bool(value, context::AbstractString)::Bool
    if value isa Bool
        return value
    elseif value isa AbstractString
        normalized = lowercase(strip(value))
        normalized in ("true", "yes", "1", "on") && return true
        normalized in ("false", "no", "0", "off") && return false
    end
    _scenario_error("$(context) must be a boolean value.")
end

function _to_string_vector(value, context::AbstractString)::Vector{String}
    items = _as_vector(value, context)
    return [_to_string(item, context) for item in items]
end

function _normalize_theorem_name(raw::String)::String
    normalized = lowercase(strip(raw))
    return get(SCENARIO_THEOREM_ALIASES, normalized, normalized)
end

function _load_scenario_spec(path::String)::Dict{String, Any}
    isfile(path) || _scenario_error("Scenario file not found: $(path)")
    root = YAML.load_file(path)
    root_dict = _as_dict(root, "Top-level scenario file")

    spec = if haskey(root_dict, "scenario")
        _validate_allowed_keys(root_dict, Set(["scenario"]), "Top-level scenario file")
        _as_dict(root_dict["scenario"], "scenario")
    else
        root_dict
    end

    _validate_allowed_keys(spec, SCENARIO_ALLOWED_SPEC_KEYS, "scenario")

    haskey(spec, "runs") || _scenario_error("Scenario must include a runs list.")
    _ = _as_vector(spec["runs"], "scenario.runs")
    return spec
end

function _read_scenario_defaults(spec::Dict{String, Any})::Tuple{String, Union{Nothing, String}, Bool}
    defaults = haskey(spec, "defaults") ? _as_dict(spec["defaults"], "scenario.defaults") : Dict{String, Any}()
    _validate_allowed_keys(defaults, SCENARIO_ALLOWED_DEFAULTS_KEYS, "scenario.defaults")

    defaults_output = haskey(defaults, "output") ? _as_dict(defaults["output"], "scenario.defaults.output") : Dict{String, Any}()
    _validate_allowed_keys(defaults_output, SCENARIO_ALLOWED_DEFAULTS_OUTPUT_KEYS, "scenario.defaults.output")

    defaults_behavior = haskey(defaults, "behavior") ? _as_dict(defaults["behavior"], "scenario.defaults.behavior") : Dict{String, Any}()
    _validate_allowed_keys(defaults_behavior, SCENARIO_ALLOWED_DEFAULTS_BEHAVIOR_KEYS, "scenario.defaults.behavior")

    defaults_outdir = haskey(defaults_output, "directory") ? _to_string(defaults_output["directory"], "scenario.defaults.output.directory") : "output"
    defaults_name_prefix = haskey(defaults_output, "name_prefix") ? _to_string(defaults_output["name_prefix"], "scenario.defaults.output.name_prefix") : nothing
    defaults_continue_on_error = haskey(defaults_behavior, "continue_on_error") ? _to_bool(defaults_behavior["continue_on_error"], "scenario.defaults.behavior.continue_on_error") : false

    return defaults_outdir, defaults_name_prefix, defaults_continue_on_error
end

function _resolve_run_output(
    scenario_name::String,
    theorem::String,
    run_id::String,
    output_dict::Dict{String, Any},
    defaults_outdir::String,
    defaults_name_prefix::Union{Nothing, String},
    cli_outdir_override::Union{Nothing, String},
    cli_name_prefix::Union{Nothing, String},
)::OutputOptions
    run_outdir = haskey(output_dict, "directory") ? _to_string(output_dict["directory"], "run output directory") : defaults_outdir
    if !isnothing(cli_outdir_override)
        run_outdir = cli_outdir_override
    end

    run_name = haskey(output_dict, "name") ? _to_string(output_dict["name"], "run output name") : ""
    if isempty(run_name)
        if !isnothing(cli_name_prefix)
            run_name = string(cli_name_prefix, "_", run_id)
        elseif !isnothing(defaults_name_prefix)
            run_name = string(defaults_name_prefix, "_", run_id)
        else
            run_name = default_run_name(theorem)
        end
    end

    return OutputOptions(run_outdir, run_name)
end

function _run_random_walk(params_dict::Dict{String, Any}, options::OutputOptions)
    initial = _to_int64(_get_with_aliases(params_dict, ["initial_level", "start_level"], "random_walk.params.initial_level"), "random_walk.params.initial_level")
    target = _to_int64(_get_with_aliases(params_dict, ["target_level", "goal_level"], "random_walk.params.target_level"), "random_walk.params.target_level")
    p_win = _to_float64(_get_with_aliases(params_dict, ["up_step_probability", "p_win"], "random_walk.params.up_step_probability"), "random_walk.params.up_step_probability")
    n_paths = _to_int64(_get_with_aliases(params_dict, ["number_of_simulations", "n_paths"], "random_walk.params.number_of_simulations"), "random_walk.params.number_of_simulations")
    max_steps = _to_int64(_get_with_aliases(params_dict, ["max_steps_per_simulation", "max_steps"], "random_walk.params.max_steps_per_simulation"), "random_walk.params.max_steps_per_simulation")
    seed = _to_int64(_get_with_aliases(params_dict, ["random_seed", "rng_seed", "seed"], "random_walk.params.random_seed"; required = false, default = SCENARIO_DEFAULT_SEED), "random_walk.params.random_seed")

    load_random_walk_module()
    mod = Base.invokelatest(getfield, Main, :RandomWalkBoundary)
    ctor = Base.invokelatest(getfield, mod, :RandomWalkParams)
    run_fn = Base.invokelatest(getfield, mod, :run_simulation)
    value = Base.invokelatest(ctor, initial, target, p_win, n_paths, max_steps, seed)
    return Base.invokelatest(run_fn, value; outdir = options.outdir, base_filename = options.base_filename)
end

function _run_viral_trend(params_dict::Dict{String, Any}, options::OutputOptions)
    beta = _to_float64(_get_with_aliases(params_dict, ["spread_rate", "beta"], "viral_trend.params.spread_rate"), "viral_trend.params.spread_rate")
    gamma = _to_float64(_get_with_aliases(params_dict, ["recovery_rate", "gamma"], "viral_trend.params.recovery_rate"), "viral_trend.params.recovery_rate")
    s0 = _to_float64(_get_with_aliases(params_dict, ["start_susceptible", "s0"], "viral_trend.params.start_susceptible"), "viral_trend.params.start_susceptible")
    i0 = _to_float64(_get_with_aliases(params_dict, ["start_infected", "i0"], "viral_trend.params.start_infected"), "viral_trend.params.start_infected")
    r0 = _to_float64(_get_with_aliases(params_dict, ["start_recovered", "r0"], "viral_trend.params.start_recovered"), "viral_trend.params.start_recovered")
    tmax = _to_float64(_get_with_aliases(params_dict, ["days_to_simulate", "tmax"], "viral_trend.params.days_to_simulate"), "viral_trend.params.days_to_simulate")
    dt = _to_float64(_get_with_aliases(params_dict, ["time_step_days", "dt"], "viral_trend.params.time_step_days"; required = false, default = 0.25), "viral_trend.params.time_step_days")

    load_viral_trend_module()
    mod = Base.invokelatest(getfield, Main, :ViralTrend)
    ctor = Base.invokelatest(getfield, mod, :SIRParams)
    run_fn = Base.invokelatest(getfield, mod, :run_prediction)
    value = Base.invokelatest(ctor, beta, gamma, s0, i0, r0, tmax, dt)
    return Base.invokelatest(run_fn, value; outdir = options.outdir, base_filename = options.base_filename)
end

function _run_wait_time(params_dict::Dict{String, Any}, options::OutputOptions)
    lambda = _to_float64(_get_with_aliases(params_dict, ["arrivals_per_time_unit", "arrival_rate", "lambda"], "wait_time.params.arrivals_per_time_unit"), "wait_time.params.arrivals_per_time_unit")
    mu = _to_float64(_get_with_aliases(params_dict, ["service_per_server_per_time_unit", "service_rate", "mu"], "wait_time.params.service_per_server_per_time_unit"), "wait_time.params.service_per_server_per_time_unit")
    servers = _to_int64(_get_with_aliases(params_dict, ["number_of_servers", "servers"], "wait_time.params.number_of_servers"; required = false, default = Int64(1)), "wait_time.params.number_of_servers")
    max_n = _to_int64(_get_with_aliases(params_dict, ["max_people_to_plot", "max_n"], "wait_time.params.max_people_to_plot"; required = false, default = Int64(25)), "wait_time.params.max_people_to_plot")

    load_wait_time_module()
    mod = Base.invokelatest(getfield, Main, :WaitTimeOracle)
    ctor = Base.invokelatest(getfield, mod, :QueueParams)
    run_fn = Base.invokelatest(getfield, mod, :run_oracle)
    value = Base.invokelatest(ctor, lambda, mu, servers, max_n)
    return Base.invokelatest(run_fn, value; outdir = options.outdir, base_filename = options.base_filename)
end

function _run_markov_chain(params_dict::Dict{String, Any}, options::OutputOptions)
    p01 = _to_float64(_get_with_aliases(params_dict, ["p01"], "markov_chain.params.p01"), "markov_chain.params.p01")
    p10 = _to_float64(_get_with_aliases(params_dict, ["p10"], "markov_chain.params.p10"), "markov_chain.params.p10")
    start_p1 = _to_float64(_get_with_aliases(params_dict, ["start_state1_probability", "start_p1"], "markov_chain.params.start_state1_probability"), "markov_chain.params.start_state1_probability")
    n_steps = _to_int64(_get_with_aliases(params_dict, ["number_of_steps", "n_steps"], "markov_chain.params.number_of_steps"), "markov_chain.params.number_of_steps")
    n_paths = _to_int64(_get_with_aliases(params_dict, ["number_of_paths", "n_paths"], "markov_chain.params.number_of_paths"), "markov_chain.params.number_of_paths")
    seed = _to_int64(_get_with_aliases(params_dict, ["random_seed", "rng_seed", "seed"], "markov_chain.params.random_seed"; required = false, default = SCENARIO_DEFAULT_SEED), "markov_chain.params.random_seed")

    load_markov_chain_module()
    mod = Base.invokelatest(getfield, Main, :MarkovChainOracle)
    ctor = Base.invokelatest(getfield, mod, :MarkovParams)
    run_fn = Base.invokelatest(getfield, mod, :run_oracle)
    value = Base.invokelatest(ctor, p01, p10, start_p1, n_steps, n_paths, seed)
    return Base.invokelatest(run_fn, value; outdir = options.outdir, base_filename = options.base_filename)
end

function _run_branching_process(params_dict::Dict{String, Any}, options::OutputOptions)
    offspring_mean = _to_float64(_get_with_aliases(params_dict, ["offspring_mean"], "branching_process.params.offspring_mean"), "branching_process.params.offspring_mean")
    start_population = _to_int64(_get_with_aliases(params_dict, ["start_population"], "branching_process.params.start_population"), "branching_process.params.start_population")
    n_generations = _to_int64(_get_with_aliases(params_dict, ["number_of_generations", "n_generations"], "branching_process.params.number_of_generations"), "branching_process.params.number_of_generations")
    n_lineages = _to_int64(_get_with_aliases(params_dict, ["number_of_lineages", "n_lineages"], "branching_process.params.number_of_lineages"), "branching_process.params.number_of_lineages")
    seed = _to_int64(_get_with_aliases(params_dict, ["random_seed", "rng_seed", "seed"], "branching_process.params.random_seed"; required = false, default = SCENARIO_DEFAULT_SEED), "branching_process.params.random_seed")

    load_branching_process_module()
    mod = Base.invokelatest(getfield, Main, :BranchingProcessOracle)
    ctor = Base.invokelatest(getfield, mod, :BranchingParams)
    run_fn = Base.invokelatest(getfield, mod, :run_oracle)
    value = Base.invokelatest(ctor, offspring_mean, start_population, n_generations, n_lineages, seed)
    return Base.invokelatest(run_fn, value; outdir = options.outdir, base_filename = options.base_filename)
end

function _run_bayesian_update(params_dict::Dict{String, Any}, options::OutputOptions)
    prior_alpha = _to_float64(_get_with_aliases(params_dict, ["prior_alpha"], "bayesian_update.params.prior_alpha"), "bayesian_update.params.prior_alpha")
    prior_beta = _to_float64(_get_with_aliases(params_dict, ["prior_beta"], "bayesian_update.params.prior_beta"), "bayesian_update.params.prior_beta")
    observed_successes = _to_int64(_get_with_aliases(params_dict, ["observed_successes"], "bayesian_update.params.observed_successes"), "bayesian_update.params.observed_successes")
    observed_failures = _to_int64(_get_with_aliases(params_dict, ["observed_failures"], "bayesian_update.params.observed_failures"), "bayesian_update.params.observed_failures")
    posterior_samples = _to_int64(_get_with_aliases(params_dict, ["posterior_samples"], "bayesian_update.params.posterior_samples"; required = false, default = Int64(20000)), "bayesian_update.params.posterior_samples")
    seed = _to_int64(_get_with_aliases(params_dict, ["random_seed", "rng_seed", "seed"], "bayesian_update.params.random_seed"; required = false, default = SCENARIO_DEFAULT_SEED), "bayesian_update.params.random_seed")

    load_bayesian_update_module()
    mod = Base.invokelatest(getfield, Main, :BayesianUpdateOracle)
    ctor = Base.invokelatest(getfield, mod, :BayesianParams)
    run_fn = Base.invokelatest(getfield, mod, :run_oracle)
    value = Base.invokelatest(ctor, prior_alpha, prior_beta, observed_successes, observed_failures, posterior_samples, seed)
    return Base.invokelatest(run_fn, value; outdir = options.outdir, base_filename = options.base_filename)
end

function _run_secretary_theorem(params_dict::Dict{String, Any}, options::OutputOptions)
    n_candidates = _to_int64(_get_with_aliases(params_dict, ["number_of_candidates", "n_candidates"], "secretary_theorem.params.number_of_candidates"), "secretary_theorem.params.number_of_candidates")
    n_trials = _to_int64(_get_with_aliases(params_dict, ["number_of_trials", "n_trials"], "secretary_theorem.params.number_of_trials"; required = false, default = Int64(30000)), "secretary_theorem.params.number_of_trials")
    seed = _to_int64(_get_with_aliases(params_dict, ["random_seed", "rng_seed", "seed"], "secretary_theorem.params.random_seed"; required = false, default = SCENARIO_DEFAULT_SEED), "secretary_theorem.params.random_seed")

    load_secretary_module()
    mod = Base.invokelatest(getfield, Main, :SecretaryOracle)
    ctor = Base.invokelatest(getfield, mod, :SecretaryParams)
    run_fn = Base.invokelatest(getfield, mod, :run_oracle)
    value = Base.invokelatest(ctor, n_candidates, n_trials, seed)
    return Base.invokelatest(run_fn, value; outdir = options.outdir, base_filename = options.base_filename)
end

function _dispatch_scenario_run(theorem::String, params_dict::Dict{String, Any}, options::OutputOptions)
    theorem == "random_walk" && return _run_random_walk(params_dict, options)
    theorem == "viral_trend" && return _run_viral_trend(params_dict, options)
    theorem == "wait_time" && return _run_wait_time(params_dict, options)
    theorem == "markov_chain" && return _run_markov_chain(params_dict, options)
    theorem == "branching_process" && return _run_branching_process(params_dict, options)
    theorem == "bayesian_update" && return _run_bayesian_update(params_dict, options)
    theorem == "secretary_theorem" && return _run_secretary_theorem(params_dict, options)
    _scenario_error("Unsupported theorem '$(theorem)'. Supported: $(join(SUPPORTED_SCENARIO_THEOREMS, ", ")).")
end

function _parse_scenario_command_args(args::Vector{String})::Tuple{String, Union{Nothing, String}, Union{Nothing, String}, Union{Nothing, Bool}, Set{String}}
    length(args) >= 1 || _scenario_error("Usage: scenario <scenario_file.yaml> [--outdir <folder>] [--name <prefix>] [--continue-on-error] [--only-tag <tag>]")

    scenario_file = ""
    outdir_override::Union{Nothing, String} = nothing
    name_prefix::Union{Nothing, String} = nothing
    continue_on_error::Union{Nothing, Bool} = nothing
    only_tags = Set{String}()

    i = 1
    while i <= length(args)
        token = args[i]
        if token == "--outdir"
            i < length(args) || _scenario_error("Missing value for --outdir")
            outdir_override = args[i + 1]
            i += 2
        elseif token == "--name"
            i < length(args) || _scenario_error("Missing value for --name")
            name_prefix = args[i + 1]
            i += 2
        elseif token == "--continue-on-error"
            continue_on_error = true
            i += 1
        elseif token == "--only-tag"
            i < length(args) || _scenario_error("Missing value for --only-tag")
            push!(only_tags, lowercase(strip(args[i + 1])))
            i += 2
        elseif startswith(token, "--")
            _scenario_error("Unknown scenario option: $(token)")
        elseif isempty(scenario_file)
            scenario_file = token
            i += 1
        else
            _scenario_error("Unexpected extra argument: $(token)")
        end
    end

    isempty(scenario_file) && _scenario_error("Scenario file path is required.")
    return scenario_file, outdir_override, name_prefix, continue_on_error, only_tags
end

function run_scenario(args::Vector{String})::Nothing
    scenario_file, outdir_override, name_prefix, cli_continue_on_error, only_tags = _parse_scenario_command_args(args)
    spec = _load_scenario_spec(scenario_file)
    defaults_outdir, defaults_name_prefix, defaults_continue_on_error = _read_scenario_defaults(spec)
    continue_on_error = isnothing(cli_continue_on_error) ? defaults_continue_on_error : cli_continue_on_error

    scenario_name = haskey(spec, "name") ? _to_string(spec["name"], "scenario.name") : splitext(basename(scenario_file))[1]
    runs = _as_vector(spec["runs"], "scenario.runs")
    isempty(runs) && _scenario_error("scenario.runs cannot be empty.")

    seen_ids = Set{String}()
    seen_outputs = Set{String}()

    scenario_outdir = isnothing(outdir_override) ? defaults_outdir : outdir_override
    mkpath(scenario_outdir)
    aggregate_summary_path = joinpath(scenario_outdir, string(scenario_name, "_scenario_summary.txt"))
    aggregate_csv_path = joinpath(scenario_outdir, string(scenario_name, "_scenario_results.csv"))

    statuses = Vector{Tuple{String, String, String, String, String}}()

    open(aggregate_csv_path, "w") do io
        println(io, "run_id,theorem,status,base_filename,error_message")
        for (idx, run_any) in enumerate(runs)
            run_dict = _as_dict(run_any, "scenario.runs[$(idx)]")
            _validate_allowed_keys(run_dict, SCENARIO_ALLOWED_RUN_KEYS, "scenario.runs[$(idx)]")

            run_id = haskey(run_dict, "id") ? _to_string(run_dict["id"], "scenario.runs[$(idx)].id") : string("run_", idx)
            isempty(run_id) && _scenario_error("scenario.runs[$(idx)].id cannot be empty.")
            run_id in seen_ids && _scenario_error("Duplicate run id found: $(run_id)")
            push!(seen_ids, run_id)

            enabled = haskey(run_dict, "enabled") ? _to_bool(run_dict["enabled"], "scenario.runs[$(idx)].enabled") : true
            run_tags = haskey(run_dict, "tags") ? [lowercase(x) for x in _to_string_vector(run_dict["tags"], "scenario.runs[$(idx)].tags")] : String[]

            if !enabled
                push!(statuses, (run_id, "unknown", "skipped", string("skipped_", run_id), "run disabled"))
                println(io, string(_csv_escape(run_id), ",unknown,skipped,", _csv_escape(string("skipped_", run_id)), ",", _csv_escape("run disabled")))
                continue
            end

            if !isempty(only_tags)
                matched = any(tag -> tag in only_tags, run_tags)
                if !matched
                    push!(statuses, (run_id, "unknown", "skipped", string("skipped_", run_id), "tag filter mismatch"))
                    println(io, string(_csv_escape(run_id), ",unknown,skipped,", _csv_escape(string("skipped_", run_id)), ",", _csv_escape("tag filter mismatch")))
                    continue
                end
            end

            theorem = "unknown"
            base_filename = ""
            try
                theorem = _normalize_theorem_name(_to_string(_get_with_aliases(run_dict, ["theorem"], "scenario.runs[$(idx)].theorem"), "scenario.runs[$(idx)].theorem"))
                theorem in SUPPORTED_SCENARIO_THEOREMS || _scenario_error("Unsupported theorem '$(theorem)' in run id '$(run_id)'.")

                params_dict = _as_dict(_get_with_aliases(run_dict, ["params"], "scenario.runs[$(idx)].params"), "scenario.runs[$(idx)].params")
                output_dict = haskey(run_dict, "output") ? _as_dict(run_dict["output"], "scenario.runs[$(idx)].output") : Dict{String, Any}()
                _validate_allowed_keys(output_dict, SCENARIO_ALLOWED_OUTPUT_KEYS, "scenario.runs[$(idx)].output")
                _validate_no_unknown_params(theorem, params_dict, "scenario.runs[$(idx)].params")

                options = _resolve_run_output(scenario_name, theorem, run_id, output_dict, defaults_outdir, defaults_name_prefix, outdir_override, name_prefix)
                base_filename = options.base_filename

                output_key = string(options.outdir, "|", options.base_filename)
                output_key in seen_outputs && _scenario_error("Duplicate output target detected for run id '$(run_id)': $(options.outdir)/$(options.base_filename)")
                push!(seen_outputs, output_key)

                result = _dispatch_scenario_run(theorem, params_dict, options)
                append_run_history(theorem, options, result)
                push!(statuses, (run_id, theorem, "success", options.base_filename, ""))
                println(io, string(_csv_escape(run_id), ",", _csv_escape(theorem), ",success,", _csv_escape(options.base_filename), ","))
                println("Scenario run completed: id=$(run_id), theorem=$(theorem), output=$(options.base_filename)")
            catch err
                err_msg = string(err)
                failed_name = isempty(base_filename) ? string("failed_", run_id) : base_filename
                push!(statuses, (run_id, theorem, "failed", failed_name, err_msg))
                println(io, string(_csv_escape(run_id), ",", _csv_escape(theorem), ",failed,", _csv_escape(failed_name), ",", _csv_escape(err_msg)))
                if continue_on_error
                    println("Scenario run failed: id=$(run_id), theorem=$(theorem), error=$(err_msg)")
                else
                    _scenario_error("Run '$(run_id)' failed: $(err_msg)")
                end
            end
        end
    end

    open(aggregate_summary_path, "w") do io
        println(io, "=== Scenario Execution Summary ===")
        println(io, "Scenario name: $(scenario_name)")
        println(io, "Scenario file: $(scenario_file)")
        println(io, "Total runs: $(length(statuses))")
        success_count = count(x -> x[3] == "success", statuses)
        failed_count = count(x -> x[3] == "failed", statuses)
        skipped_count = count(x -> x[3] == "skipped", statuses)
        println(io, "Succeeded: $(success_count)")
        println(io, "Failed: $(failed_count)")
        println(io, "Skipped: $(skipped_count)")
        println(io, "Continue on error: $(continue_on_error)")
        if !isempty(only_tags)
            println(io, "Tag filter: $(join(sort(collect(only_tags)), ","))")
        end
        println(io, "")
        println(io, "run_id,theorem,status,base_filename,error_message")
        for item in statuses
            println(io, string(item[1], ",", item[2], ",", item[3], ",", item[4], ",", item[5]))
        end
        println(io, "")
        println(io, "Detailed CSV: $(aggregate_csv_path)")
    end

    println("Scenario complete. Summary: $(aggregate_summary_path)")
    println("Scenario complete. Results CSV: $(aggregate_csv_path)")
    failures = count(x -> x[3] == "failed", statuses)
    if failures > 0
        _scenario_error("Scenario completed with $(failures) failed run(s). See $(aggregate_summary_path)")
    end
    return nothing
end
