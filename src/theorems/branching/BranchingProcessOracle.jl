module BranchingProcessOracle

using Random
using Statistics
using Distributions
using Plots
using Base.Threads

include(joinpath(@__DIR__, "..", "..", "tools", "ReportWriter.jl"))

export BranchingParams, run_oracle, validate

thread_slot_count() = try
    nthreads(:default) + nthreads(:interactive)
catch
    nthreads()
end

struct BranchingParams
    offspring_mean::Float64
    start_population::Int64
    n_generations::Int64
    n_lineages::Int64
    rng_seed::Int64
end

function validate(params::BranchingParams)::Nothing
    params.offspring_mean >= 0.0 || throw(ArgumentError("offspring_mean must be greater than or equal to 0."))
    params.start_population >= 0 || throw(ArgumentError("start_population must be greater than or equal to 0."))
    params.n_generations > 0 || throw(ArgumentError("n_generations must be greater than 0."))
    params.n_lineages > 0 || throw(ArgumentError("n_lineages must be greater than 0."))
    # Guard rails against pathological blowups in large supercritical simulations.
    params.offspring_mean * max(params.start_population, 1) <= 5.0e5 || throw(ArgumentError("offspring_mean * start_population is too large for this oracle. Reduce either value."))
    return nothing
end

function theoretical_extinction_probability(mu::Float64)::Float64
    if mu <= 1.0
        return 1.0
    end

    # Solve q = exp(mu * (q - 1)) using fixed-point iterations with damping.
    q = 0.5
    for _ in 1:2000
        next_q = exp(mu * (q - 1.0))
        damped = 0.5 * q + 0.5 * next_q
        if abs(damped - q) < 1.0e-12
            return clamp(damped, 0.0, 1.0)
        end
        q = damped
    end
    return clamp(q, 0.0, 1.0)
end

function simulate_branching(params::BranchingParams, rng::AbstractRNG)::Tuple{Vector{Float64}, Vector{Float64}, Float64}
    _ = rng
    n_g = params.n_generations
    nslots = thread_slot_count()
    partial_mean = [zeros(Float64, n_g + 1) for _ in 1:nslots]
    partial_ext = [zeros(Int64, n_g + 1) for _ in 1:nslots]
    partial_survived = zeros(Int64, nslots)

    @threads for lineage_idx in 1:params.n_lineages
        tid = threadid()
        local_mean = partial_mean[tid]
        local_ext = partial_ext[tid]
        local_rng = MersenneTwister(params.rng_seed + lineage_idx)

        pop = params.start_population
        ext_gen = -1

        local_mean[1] += pop
        if pop == 0
            ext_gen = 0
        end

        for g in 1:n_g
            if pop > 0
                # Poisson branching can be sampled as Poisson(mu * current_population).
                pop = rand(local_rng, Poisson(params.offspring_mean * pop))
                if pop == 0 && ext_gen < 0
                    ext_gen = g
                end
            end
            local_mean[g + 1] += pop
        end

        if ext_gen >= 0
            local_ext[ext_gen + 1] += 1
        else
            partial_survived[tid] += 1
        end
    end

    mean_population = zeros(Float64, n_g + 1)
    extinction_generation_counts = zeros(Int64, n_g + 1)
    for tid in 1:nslots
        mean_population .+= partial_mean[tid]
        extinction_generation_counts .+= partial_ext[tid]
    end
    survived_horizon = sum(partial_survived)

    mean_population ./= params.n_lineages

    extinction_probability_by_generation = zeros(Float64, n_g + 1)
    cumulative = 0
    for g in 0:n_g
        cumulative += extinction_generation_counts[g + 1]
        extinction_probability_by_generation[g + 1] = cumulative / params.n_lineages
    end

    survival_probability_at_horizon = survived_horizon / params.n_lineages
    return mean_population, extinction_probability_by_generation, survival_probability_at_horizon
end

function run_oracle(
    params::BranchingParams;
    outdir::String = "output",
    base_filename::String = "branching_process",
    population_name::String = "population",
    save_summary::Bool = true,
    save_data::Bool = true,
    save_report::Bool = true,
)
    validate(params)
    mkpath(outdir)

    rng = MersenneTwister(params.rng_seed)
    mean_population, extinction_by_generation, survival_horizon = simulate_branching(params, rng)
    generations = collect(0:params.n_generations)

    theo_extinction = theoretical_extinction_probability(params.offspring_mean)
    final_extinction = extinction_by_generation[end]
    final_mean_population = mean_population[end]

    plt = plot(
        generations,
        mean_population,
        label = "Empirical E[" * population_name * "]",
        color = :steelblue,
        linewidth = 2.5,
        xlabel = "generation",
        ylabel = "value",
        title = "Branching Process Oracle",
        size = (1100, 700),
    )
    plot!(plt, generations, extinction_by_generation, label = "Extinction probability", color = :orangered2, linewidth = 2.2)
    hline!(plt, [theo_extinction], label = "Theoretical extinction", color = :forestgreen, linestyle = :dash)

    png_path = joinpath(outdir, base_filename * ".png")
    svg_path = joinpath(outdir, base_filename * ".svg")
    savefig(plt, png_path)
    savefig(plt, svg_path)

    summary_lines = [
        "=== Branching Process Oracle: Results ===",
        "Offspring mean: $(round(params.offspring_mean, digits = 6))",
        "Start population: $(params.start_population)",
        "Simulated generations: $(params.n_generations)",
        "Simulated lineages: $(params.n_lineages)",
        "Final empirical extinction probability: $(round(final_extinction, digits = 6))",
        "Theoretical extinction probability: $(round(theo_extinction, digits = 6))",
        "Final mean population: $(round(final_mean_population, digits = 6))",
        "Survival probability at horizon: $(round(survival_horizon, digits = 6))",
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
            println(io, "generation,mean_population,extinction_probability,theoretical_extinction_probability")
            for i in eachindex(generations)
                println(io, "$(generations[i]),$(mean_population[i]),$(extinction_by_generation[i]),$(theo_extinction)")
            end
        end
    end

    report_path = joinpath(outdir, base_filename * "_report.html")
    if save_report
        ReportWriter.write_html_report(
            report_path,
            "Branching Process Report",
            "Galton-Watson style extinction and growth dashboard",
            [
                ("Offspring mean", string(round(params.offspring_mean, digits = 6))),
                ("Final empirical extinction", string(round(final_extinction, digits = 6))),
                ("Theoretical extinction", string(round(theo_extinction, digits = 6))),
                ("Final mean population", string(round(final_mean_population, digits = 6))),
                ("Survival at horizon", string(round(survival_horizon, digits = 6))),
                ("Lineages", string(params.n_lineages)),
                ("Generations", string(params.n_generations)),
                ("Start population", string(params.start_population)),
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
        final_extinction_probability = final_extinction,
        theoretical_extinction_probability = theo_extinction,
        final_mean_population = final_mean_population,
        survival_probability_at_horizon = survival_horizon,
        png_path = png_path,
        svg_path = svg_path,
        summary_path = summary_path,
        data_path = data_path,
        report_path = report_path,
    )
end

end
