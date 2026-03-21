module MarkovChainOracle

using Random
using Statistics
using Plots

export MarkovParams, run_oracle, validate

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
    state1_counts = zeros(Int64, params.n_steps + 1)

    for _ in 1:params.n_paths
        in_state1 = rand(rng) < params.start_state1_probability
        state1_counts[1] += in_state1 ? 1 : 0

        for t in 1:params.n_steps
            u = rand(rng)
            if in_state1
                in_state1 = !(u < params.p10)
            else
                in_state1 = (u < params.p01)
            end
            state1_counts[t + 1] += in_state1 ? 1 : 0
        end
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
        write_html_report(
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

function html_escape(value::AbstractString)::String
    escaped = replace(value, "&" => "&amp;")
    escaped = replace(escaped, "<" => "&lt;")
    escaped = replace(escaped, ">" => "&gt;")
    escaped = replace(escaped, '"' => "&quot;")
    return replace(escaped, "'" => "&#39;")
end

function write_html_report(
    report_path::String,
    title::String,
    subtitle::String,
    metrics::Vector{Tuple{String, String}},
    artifacts::Vector{Tuple{String, String}},
    preview_image_path::String,
)::Nothing
    metric_cards = join(
        [
            "<article class=\"card\"><h3>$(html_escape(k))</h3><p>$(html_escape(v))</p></article>" for (k, v) in metrics
        ],
        "\n",
    )
    artifact_items = join(
        [
            "<li><span>$(html_escape(name))</span><a href=\"$(html_escape(path))\">open</a></li>" for (name, path) in artifacts
        ],
        "\n",
    )

    html = """
<!doctype html>
<html lang=\"en\">
<head>
    <meta charset=\"utf-8\" />
    <meta name=\"viewport\" content=\"width=device-width, initial-scale=1\" />
    <title>$(html_escape(title))</title>
    <style>
        :root {
            --bg: #f2f5f7;
            --surface: #ffffff;
            --ink: #10222b;
            --muted: #4e6671;
            --line: #d8e2e7;
            --accent: #0e8a8a;
            --accent-soft: #d8f0ef;
            --shadow: 0 18px 40px rgba(16, 34, 43, 0.08);
        }
        * { box-sizing: border-box; }
        body {
            margin: 0;
            font-family: Segoe UI, Arial, sans-serif;
            color: var(--ink);
            background:
                radial-gradient(circle at 15% -10%, #dff5f3 0%, transparent 45%),
                radial-gradient(circle at 90% 0%, #ffe7cc 0%, transparent 35%),
                linear-gradient(160deg, #eef3f6 0%, #f9fbfc 100%);
            min-height: 100vh;
            padding: 28px 16px 44px;
        }
        .shell {
            max-width: 1040px;
            margin: 0 auto;
            display: grid;
            gap: 18px;
        }
        .hero {
            background: linear-gradient(135deg, #ffffff 0%, #f5fbfb 100%);
            border: 1px solid var(--line);
            border-radius: 22px;
            box-shadow: var(--shadow);
            padding: 24px;
        }
        h1 { margin: 0 0 8px; }
        .sub { margin: 0; color: var(--muted); }
        .grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(190px, 1fr));
            gap: 12px;
        }
        .card {
            background: var(--surface);
            border: 1px solid var(--line);
            border-radius: 16px;
            padding: 14px;
            box-shadow: 0 8px 22px rgba(16, 34, 43, 0.05);
        }
        .card h3 {
            margin: 0;
            color: var(--muted);
            font-size: 0.84rem;
            text-transform: uppercase;
        }
        .card p { margin: 8px 0 0; font-size: 1.05rem; }
        .panel {
            background: var(--surface);
            border: 1px solid var(--line);
            border-radius: 20px;
            box-shadow: var(--shadow);
            overflow: hidden;
        }
        .panel h2 {
            margin: 0;
            padding: 16px 18px;
            border-bottom: 1px solid var(--line);
            font-size: 1.05rem;
        }
        .preview {
            display: block;
            width: 100%;
            max-height: 480px;
            object-fit: contain;
            background: #f9fbfb;
        }
        ul { list-style: none; margin: 0; padding: 8px 14px 14px; }
        li {
            display: flex;
            justify-content: space-between;
            align-items: center;
            border-bottom: 1px dashed var(--line);
            padding: 10px 4px;
            gap: 8px;
            font-size: 0.95rem;
        }
        li:last-child { border-bottom: none; }
        a {
            text-decoration: none;
            color: #0b6f8a;
            background: var(--accent-soft);
            border: 1px solid #b8dfdd;
            border-radius: 999px;
            padding: 4px 10px;
            font-size: 0.8rem;
            font-weight: 600;
        }
        .foot { color: #5f747e; font-size: 0.82rem; text-align: right; }
    </style>
</head>
<body>
    <main class=\"shell\">
        <section class=\"hero\">
            <h1>$(html_escape(title))</h1>
            <p class=\"sub\">$(html_escape(subtitle))</p>
        </section>
        <section class=\"grid\">
            $(metric_cards)
        </section>
        <section class=\"panel\">
            <h2>Chart preview</h2>
            <img class=\"preview\" src=\"$(html_escape(preview_image_path))\" alt=\"Simulation chart preview\" />
        </section>
        <section class=\"panel\">
            <h2>Saved artifacts</h2>
            <ul>
                $(artifact_items)
            </ul>
        </section>
        <p class=\"foot\">Generated by Julia Future Predictor</p>
    </main>
</body>
</html>
"""

    open(report_path, "w") do io
        write(io, html)
    end

    return nothing
end

end