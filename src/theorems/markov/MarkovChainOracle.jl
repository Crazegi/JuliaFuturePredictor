module MarkovChainOracle

using Random
using Statistics
using Plots
using Base.Threads

include(joinpath(@__DIR__, "..", "..", "tools", "ReportWriter.jl"))

export MarkovParams, run_oracle, validate

thread_slot_count() = try
    nthreads(:default) + nthreads(:interactive)
catch
    nthreads()
end

struct MarkovParams
    p01::Float64
    p10::Float64
    start_state1_probability::Float64
    n_steps::Int64
    n_paths::Int64
    rng_seed::Int64
end

function validate(params::MarkovParams)::Nothing
    0.0 <= params.p01 <= 1.0 || throw(ArgumentError("p01 must be between 0 and 1."))
    0.0 <= params.p10 <= 1.0 || throw(ArgumentError("p10 must be between 0 and 1."))
    (params.p01 + params.p10) > 0.0 || throw(ArgumentError("p01 + p10 must be greater than 0 so the chain is not degenerate."))
    0.0 <= params.start_state1_probability <= 1.0 || throw(ArgumentError("start_state1_probability must be between 0 and 1."))
    params.n_steps > 0 || throw(ArgumentError("n_steps must be greater than 0."))
    params.n_paths > 0 || throw(ArgumentError("n_paths must be greater than 0."))
    return nothing
end

function stationary_state1_probability(params::MarkovParams)::Float64
    return params.p01 / (params.p01 + params.p10)
end

function simulate_state1_frequency(params::MarkovParams, rng::AbstractRNG)::Vector{Float64}
    _ = rng
    nslots = thread_slot_count()
    partial_counts = [zeros(Int64, params.n_steps + 1) for _ in 1:nslots]

    @threads for path_idx in 1:params.n_paths
        tid = threadid()
        local_counts = partial_counts[tid]
        local_rng = MersenneTwister(params.rng_seed + path_idx)

        in_state1 = rand(local_rng) < params.start_state1_probability
        local_counts[1] += in_state1 ? 1 : 0

        for t in 1:params.n_steps
            u = rand(local_rng)
            if in_state1
                in_state1 = !(u < params.p10)
            else
                in_state1 = (u < params.p01)
            end
            local_counts[t + 1] += in_state1 ? 1 : 0
        end
    end

    state1_counts = zeros(Int64, params.n_steps + 1)
    for local_counts in partial_counts
        state1_counts .+= local_counts
    end

    return [count / params.n_paths for count in state1_counts]
end

function run_oracle(
    params::MarkovParams;
    outdir::String = "output",
    base_filename::String = "markov_chain",
    state0_name::String = "state_0",
    state1_name::String = "state_1",
    save_summary::Bool = true,
    save_data::Bool = true,
    save_report::Bool = true,
)
    validate(params)
    mkpath(outdir)

    rng = MersenneTwister(params.rng_seed)
    state1_freq = simulate_state1_frequency(params, rng)
    times = collect(0:params.n_steps)

    pi1 = stationary_state1_probability(params)
    pi0 = 1.0 - pi1
    final_state1 = state1_freq[end]
    final_state0 = 1.0 - final_state1
    abs_error_to_stationary = abs(final_state1 - pi1)

    plt = plot(
        times,
        state1_freq,
        label = "Empirical P($(state1_name))",
        color = :steelblue,
        linewidth = 2.5,
        xlabel = "step",
        ylabel = "probability",
        title = "Two-State Markov Chain Convergence",
        ylim = (0.0, 1.0),
        size = (1100, 700),
    )
    hline!(plt, [pi1], label = "Stationary P($(state1_name))", color = :orangered2, linestyle = :dash)

    png_path = joinpath(outdir, base_filename * ".png")
    svg_path = joinpath(outdir, base_filename * ".svg")
    savefig(plt, png_path)
    savefig(plt, svg_path)

    summary_lines = [
        "=== Markov Chain Oracle: Results ===",
        "State names: $(state0_name), $(state1_name)",
        "Transition p01 ($(state0_name) -> $(state1_name)): $(round(params.p01, digits = 6))",
        "Transition p10 ($(state1_name) -> $(state0_name)): $(round(params.p10, digits = 6))",
        "Start probability of $(state1_name): $(round(params.start_state1_probability, digits = 6))",
        "Simulated steps: $(params.n_steps)",
        "Simulated paths: $(params.n_paths)",
        "Stationary probability of $(state1_name): $(round(pi1, digits = 6))",
        "Final empirical probability of $(state1_name): $(round(final_state1, digits = 6))",
        "Absolute error to stationary probability: $(round(abs_error_to_stationary, digits = 6))",
        "Saved chart files: $(png_path), $(svg_path)",
    ]

    for line in summary_lines
        println(line)
    end

    summary_path = joinpath(outdir, base_filename * "_summary.txt")
    if save_summary
        open(summary_path, "w") do io
            for line in summary_lines
                println(io, line)
            end
        end
    end

    data_path = joinpath(outdir, base_filename * "_timeseries.csv")
    if save_data
        open(data_path, "w") do io
            println(io, "step,empirical_state1_probability,empirical_state0_probability,stationary_state1_probability")
            for i in eachindex(times)
                p1 = state1_freq[i]
                println(io, "$(times[i]),$(p1),$(1.0 - p1),$(pi1)")
            end
        end
    end

    report_path = joinpath(outdir, base_filename * "_report.html")
    if save_report
        ReportWriter.write_html_report(
            report_path,
            "Markov Chain Oracle Report",
            "Two-state chain convergence dashboard",
            [
                ("Stationary P(" * state1_name * ")", string(round(pi1, digits = 6))),
                ("Final empirical P(" * state1_name * ")", string(round(final_state1, digits = 6))),
                ("Final empirical P(" * state0_name * ")", string(round(final_state0, digits = 6))),
                ("Absolute error", string(round(abs_error_to_stationary, digits = 6))),
                ("p01", string(round(params.p01, digits = 6))),
                ("p10", string(round(params.p10, digits = 6))),
                ("Paths", string(params.n_paths)),
                ("Steps", string(params.n_steps)),
            ],
            [
                ("Chart (PNG)", png_path),
                ("Chart (SVG)", svg_path),
                ("Summary text", summary_path),
                ("Timeseries CSV", data_path),
            ],
            png_path,
        )
        println("Saved report file: $(report_path)")
    end

    return (
        stationary_state1_probability = pi1,
        final_empirical_state1_probability = final_state1,
        absolute_error = abs_error_to_stationary,
        png_path = png_path,
        svg_path = svg_path,
        summary_path = summary_path,
        data_path = data_path,
        report_path = report_path,
    )
end

end