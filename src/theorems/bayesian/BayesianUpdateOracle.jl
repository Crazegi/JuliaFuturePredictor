module BayesianUpdateOracle

using Random
using Statistics
using Distributions
using Plots

include(joinpath(@__DIR__, "..", "..", "tools", "ReportWriter.jl"))

export BayesianParams, run_oracle, validate

struct BayesianParams
    prior_alpha::Float64
    prior_beta::Float64
    observed_successes::Int64
    observed_failures::Int64
    posterior_samples::Int64
    rng_seed::Int64
end

function validate(params::BayesianParams)::Nothing
    params.prior_alpha > 0.0 || throw(ArgumentError("prior_alpha must be greater than 0."))
    params.prior_beta > 0.0 || throw(ArgumentError("prior_beta must be greater than 0."))
    params.observed_successes >= 0 || throw(ArgumentError("observed_successes must be greater than or equal to 0."))
    params.observed_failures >= 0 || throw(ArgumentError("observed_failures must be greater than or equal to 0."))
    params.posterior_samples > 100 || throw(ArgumentError("posterior_samples must be greater than 100 for stable estimates."))
    return nothing
end

function posterior_mode(alpha::Float64, beta::Float64)::Union{Nothing, Float64}
    if alpha > 1.0 && beta > 1.0
        return (alpha - 1.0) / (alpha + beta - 2.0)
    end
    return nothing
end

function run_oracle(
    params::BayesianParams;
    outdir::String = "output",
    base_filename::String = "bayesian_update",
    event_name::String = "success",
    credible_mass::Float64 = 0.95,
    save_summary::Bool = true,
    save_data::Bool = true,
    save_report::Bool = true,
)
    validate(params)
    0.0 < credible_mass < 1.0 || throw(ArgumentError("credible_mass must be between 0 and 1."))
    mkpath(outdir)

    post_alpha = params.prior_alpha + params.observed_successes
    post_beta = params.prior_beta + params.observed_failures

    prior_dist = Beta(params.prior_alpha, params.prior_beta)
    post_dist = Beta(post_alpha, post_beta)

    post_mean = post_alpha / (post_alpha + post_beta)
    post_var = (post_alpha * post_beta) / (((post_alpha + post_beta) ^ 2) * (post_alpha + post_beta + 1.0))
    post_std = sqrt(post_var)

    tail = (1.0 - credible_mass) / 2.0
    ci_low = quantile(post_dist, tail)
    ci_high = quantile(post_dist, 1.0 - tail)

    p_gt_half = 1.0 - cdf(post_dist, 0.5)

    rng = MersenneTwister(params.rng_seed)
    # Single vectorized sample draw for efficient posterior Monte Carlo diagnostics.
    samples = rand(rng, post_dist, params.posterior_samples)
    empirical_mean = mean(samples)

    theta = collect(range(0.0, 1.0, length = 500))
    prior_density = pdf.(Ref(prior_dist), theta)
    posterior_density = pdf.(Ref(post_dist), theta)

    plt = plot(
        theta,
        prior_density,
        label = "Prior Beta($(round(params.prior_alpha, digits = 3)), $(round(params.prior_beta, digits = 3)))",
        color = :slategray,
        linewidth = 2.2,
        xlabel = "P(" * event_name * ")",
        ylabel = "density",
        title = "Bayesian Updating (Beta-Binomial)",
        size = (1100, 700),
    )
    plot!(plt, theta, posterior_density, label = "Posterior Beta($(round(post_alpha, digits = 3)), $(round(post_beta, digits = 3)))", color = :steelblue, linewidth = 2.6)
    vline!(plt, [post_mean], label = "Posterior mean", color = :orangered2, linestyle = :dash)

    png_path = joinpath(outdir, base_filename * ".png")
    svg_path = joinpath(outdir, base_filename * ".svg")
    savefig(plt, png_path)
    savefig(plt, svg_path)

    mode_value = posterior_mode(post_alpha, post_beta)
    mode_text = isnothing(mode_value) ? "undefined (boundary mode)" : string(round(mode_value, digits = 6))

    summary_lines = [
        "=== Bayesian Updating Oracle: Results ===",
        "Event name: $(event_name)",
        "Prior alpha: $(round(params.prior_alpha, digits = 6))",
        "Prior beta: $(round(params.prior_beta, digits = 6))",
        "Observed successes: $(params.observed_successes)",
        "Observed failures: $(params.observed_failures)",
        "Posterior alpha: $(round(post_alpha, digits = 6))",
        "Posterior beta: $(round(post_beta, digits = 6))",
        "Posterior mean: $(round(post_mean, digits = 6))",
        "Posterior mode: $(mode_text)",
        "Posterior std dev: $(round(post_std, digits = 6))",
        "$(Int(round(credible_mass * 100)))% credible interval: [$(round(ci_low, digits = 6)), $(round(ci_high, digits = 6))]",
        "Posterior P($(event_name) > 0.5): $(round(p_gt_half, digits = 6))",
        "Monte Carlo posterior mean estimate: $(round(empirical_mean, digits = 6))",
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

    data_path = joinpath(outdir, base_filename * "_density.csv")
    if save_data
        open(data_path, "w") do io
            println(io, "theta,prior_density,posterior_density")
            for i in eachindex(theta)
                println(io, "$(theta[i]),$(prior_density[i]),$(posterior_density[i])")
            end
        end
    end

    report_path = joinpath(outdir, base_filename * "_report.html")
    if save_report
        ReportWriter.write_html_report(
            report_path,
            "Bayesian Update Report",
            "Conjugate Beta-Binomial posterior diagnostics",
            [
                ("Posterior mean", string(round(post_mean, digits = 6))),
                ("Posterior mode", mode_text),
                ("Posterior std dev", string(round(post_std, digits = 6))),
                ("Lower credible bound", string(round(ci_low, digits = 6))),
                ("Upper credible bound", string(round(ci_high, digits = 6))),
                ("P(" * event_name * " > 0.5)", string(round(p_gt_half, digits = 6))),
                ("Posterior alpha", string(round(post_alpha, digits = 6))),
                ("Posterior beta", string(round(post_beta, digits = 6))),
            ],
            [
                ("Chart (PNG)", png_path),
                ("Chart (SVG)", svg_path),
                ("Summary text", summary_path),
                ("Density CSV", data_path),
            ],
            png_path,
        )
        println("Saved report file: $(report_path)")
    end

    return (
        posterior_mean = post_mean,
        posterior_std = post_std,
        credible_low = ci_low,
        credible_high = ci_high,
        probability_gt_half = p_gt_half,
        png_path = png_path,
        svg_path = svg_path,
        summary_path = summary_path,
        data_path = data_path,
        report_path = report_path,
    )
end

end
