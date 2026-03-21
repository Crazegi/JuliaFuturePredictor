module SecretaryOracle

using Random
using Statistics
using Plots
using Base.Threads

include(joinpath(@__DIR__, "..", "..", "tools", "ReportWriter.jl"))

export SecretaryParams, run_oracle, validate

thread_slot_count() = try
    nthreads(:default) + nthreads(:interactive)
catch
    nthreads()
end

struct SecretaryParams
    n_candidates::Int64
    n_trials::Int64
    rng_seed::Int64
end

function validate(params::SecretaryParams)::Nothing
    params.n_candidates >= 2 || throw(ArgumentError("n_candidates must be at least 2."))
    params.n_trials > 0 || throw(ArgumentError("n_trials must be greater than 0."))
    params.n_candidates <= 10000 || throw(ArgumentError("n_candidates is too large for this oracle. Use 10000 or less."))
    params.n_trials <= 200000 || throw(ArgumentError("n_trials is too large for this oracle. Use 200000 or less."))
    return nothing
end

function optimal_reject_count(n_candidates::Int64)::Int64
    return clamp(floor(Int64, n_candidates / exp(1)), 1, n_candidates - 1)
end

function theoretical_curve(n_candidates::Int64)::Tuple{Vector{Int64}, Vector{Float64}, Vector{Float64}}
    reject_counts = collect(Int64(1):Int64(n_candidates - 1))
    reject_fractions = [r / n_candidates for r in reject_counts]

    harmonic = zeros(Float64, n_candidates)
    for k in 1:(n_candidates - 1)
        harmonic[k + 1] = harmonic[k] + 1.0 / k
    end

    total_harmonic = harmonic[n_candidates]
    success_probabilities = Vector{Float64}(undef, length(reject_counts))
    for (idx, r) in enumerate(reject_counts)
        tail_sum = total_harmonic - harmonic[r]
        success_probabilities[idx] = (r / n_candidates) * tail_sum
    end

    return reject_counts, reject_fractions, success_probabilities
end

function simulate_success_probability(reject_count::Int64, n_candidates::Int64, n_trials::Int64, rng::AbstractRNG, base_seed::Int64)::Float64
    _ = rng
    successes_per_thread = zeros(Int64, thread_slot_count())

    @threads for trial_idx in 1:n_trials
        tid = threadid()
        local_rng = MersenneTwister(base_seed + trial_idx)
        perm = randperm(local_rng, n_candidates)
        best_seen = 0
        chosen = 0

        for i in 1:n_candidates
            candidate_rank = perm[i]
            if candidate_rank > best_seen
                best_seen = candidate_rank
                if i > reject_count
                    chosen = candidate_rank
                    break
                end
            end
        end

        if chosen == 0
            chosen = perm[end]
        end

        successes_per_thread[tid] += (chosen == n_candidates) ? 1 : 0
    end

    successes = sum(successes_per_thread)
    return successes / n_trials
end

function run_oracle(
    params::SecretaryParams;
    outdir::String = "output",
    base_filename::String = "secretary_theorem",
    save_summary::Bool = true,
    save_data::Bool = true,
    save_report::Bool = true,
)
    validate(params)
    mkpath(outdir)

    reject_counts, reject_fractions, theoretical_probs = theoretical_curve(params.n_candidates)
    best_idx = argmax(theoretical_probs)
    best_reject_count = reject_counts[best_idx]
    best_reject_fraction = reject_fractions[best_idx]
    best_theoretical_success = theoretical_probs[best_idx]

    asymptotic_fraction = 1.0 / exp(1)
    asymptotic_success = 1.0 / exp(1)

    rng = MersenneTwister(params.rng_seed)
    empirical_success = simulate_success_probability(best_reject_count, params.n_candidates, params.n_trials, rng, params.rng_seed)

    plt = plot(
        reject_fractions,
        theoretical_probs,
        label = "Exact success probability",
        color = :steelblue,
        linewidth = 2.5,
        xlabel = "Initial rejection fraction",
        ylabel = "Success probability",
        title = "Secretary Problem Optimal Stopping",
        ylim = (0.0, 0.6),
        size = (1100, 700),
    )
    scatter!(
        plt,
        [best_reject_fraction],
        [best_theoretical_success],
        label = "Best finite-N threshold",
        color = :orangered2,
        markersize = 7,
    )
    hline!(plt, [asymptotic_success], label = "Asymptotic success = 1/e", color = :forestgreen, linestyle = :dash)
    vline!(plt, [asymptotic_fraction], label = "Asymptotic reject fraction = 1/e", color = :purple, linestyle = :dot)

    png_path = joinpath(outdir, base_filename * ".png")
    svg_path = joinpath(outdir, base_filename * ".svg")
    savefig(plt, png_path)
    savefig(plt, svg_path)

    summary_lines = [
        "=== Secretary Theorem Oracle: Results ===",
        "Alternative names: Marriage Problem, Sultan's Dowry Problem, Best Choice Problem, 37% Rule",
        "Candidate pool size (N): $(params.n_candidates)",
        "Monte Carlo trials: $(params.n_trials)",
        "Best reject count (finite N): $(best_reject_count)",
        "Best reject fraction (finite N): $(round(best_reject_fraction, digits = 6))",
        "Best exact success probability (finite N): $(round(best_theoretical_success, digits = 6))",
        "Asymptotic reject fraction (1/e): $(round(asymptotic_fraction, digits = 6))",
        "Asymptotic success probability (1/e): $(round(asymptotic_success, digits = 6))",
        "Empirical success at finite-N optimum: $(round(empirical_success, digits = 6))",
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

    data_path = joinpath(outdir, base_filename * "_curve.csv")
    if save_data
        open(data_path, "w") do io
            println(io, "reject_count,reject_fraction,theoretical_success_probability")
            for i in eachindex(reject_counts)
                println(io, "$(reject_counts[i]),$(reject_fractions[i]),$(theoretical_probs[i])")
            end
        end
    end

    report_path = joinpath(outdir, base_filename * "_report.html")
    if save_report
        ReportWriter.write_html_report(
            report_path,
            "Secretary Theorem Report",
            "Optimal stopping dashboard for the 37% rule",
            [
                ("Candidates (N)", string(params.n_candidates)),
                ("Best reject count", string(best_reject_count)),
                ("Best reject fraction", string(round(best_reject_fraction, digits = 6))),
                ("Best finite-N success", string(round(best_theoretical_success, digits = 6))),
                ("Asymptotic threshold (1/e)", string(round(asymptotic_fraction, digits = 6))),
                ("Asymptotic success (1/e)", string(round(asymptotic_success, digits = 6))),
                ("Empirical success at optimum", string(round(empirical_success, digits = 6))),
                ("Trials", string(params.n_trials)),
            ],
            [
                ("Chart (PNG)", png_path),
                ("Chart (SVG)", svg_path),
                ("Summary text", summary_path),
                ("Curve CSV", data_path),
            ],
            png_path,
        )
        println("Saved report file: $(report_path)")
    end

    return (
        best_reject_count = best_reject_count,
        best_reject_fraction = best_reject_fraction,
        best_theoretical_success = best_theoretical_success,
        asymptotic_fraction = asymptotic_fraction,
        asymptotic_success = asymptotic_success,
        empirical_success = empirical_success,
        png_path = png_path,
        svg_path = svg_path,
        summary_path = summary_path,
        data_path = data_path,
        report_path = report_path,
    )
end

end
