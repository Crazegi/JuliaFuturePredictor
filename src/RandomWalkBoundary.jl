module RandomWalkBoundary

using Random
using Statistics
using Plots

export RandomWalkParams, run_simulation

struct RandomWalkParams
    initial_level::Int64
    target_level::Int64
    up_step_probability::Float64
    n_paths::Int64
    max_steps::Int64
    rng_seed::Int64
end

function validate(params::RandomWalkParams)::Nothing
    params.initial_level > 0 || throw(ArgumentError("Start level must be greater than 0."))
    params.target_level > params.initial_level || throw(ArgumentError("Target level must be greater than start level."))
    0.0 < params.up_step_probability < 1.0 || throw(ArgumentError("Up-step probability must be between 0 and 1 (for example 0.49)."))
    params.n_paths > 0 || throw(ArgumentError("Number of simulations must be greater than 0."))
    params.max_steps > 0 || throw(ArgumentError("Maximum steps per simulation must be greater than 0."))
    return nothing
end

function expected_step_value(p_up::Float64)::Float64
    # One-step expected level change for unit-size moves: +1 with p, -1 with (1-p).
    return (1.0 * p_up) + (-1.0 * (1.0 - p_up))
end

function run_single_path(params::RandomWalkParams, rng::AbstractRNG)::Tuple{Vector{Int64},Bool,Int64}
    level = params.initial_level
    trajectory = Vector{Int64}(undef, params.max_steps + 1)
    trajectory[1] = level

    for step in 1:params.max_steps
        level += rand(rng) < params.up_step_probability ? 1 : -1
        trajectory[step + 1] = level

        if level <= 0
            return trajectory[1:(step + 1)], false, step
        elseif level >= params.target_level
            return trajectory[1:(step + 1)], true, step
        end
    end

    hit_target = level >= params.target_level
    return trajectory, hit_target, params.max_steps
end

function run_simulation(
    params::RandomWalkParams;
    outdir::String = "output",
    base_filename::String = "random_walk",
    count_name::String = "units",
    step_name::String = "steps",
    show_progress::Bool = true,
    save_summary::Bool = true,
    save_data::Bool = true,
    save_report::Bool = true,
)
    validate(params)
    mkpath(outdir)

    rng = MersenneTwister(params.rng_seed)
    trajectories = Vector{Vector{Int64}}(undef, params.n_paths)
    outcomes = Vector{Bool}(undef, params.n_paths)
    durations = Vector{Int64}(undef, params.n_paths)

    progress_stride = max(1, params.n_paths ÷ 10)
    if show_progress && params.n_paths >= 20
        println("Simulation progress: 0% (0/$(params.n_paths))")
    end

    for i in 1:params.n_paths
        path, reached_upper, steps = run_single_path(params, rng)
        trajectories[i] = path
        outcomes[i] = reached_upper
        durations[i] = steps

        if show_progress && params.n_paths >= 20 && (i % progress_stride == 0 || i == params.n_paths)
            pct = round(Int, (100.0 * i) / params.n_paths)
            println("Simulation progress: $(pct)% ($(i)/$(params.n_paths))")
        end
    end

    win_prob = mean(outcomes)
    loss_prob = 1.0 - win_prob
    avg_steps = mean(durations)
    ev_step = expected_step_value(params.up_step_probability)

    plt = plot(
        title = "Absorbing Random Walk Trajectories",
        xlabel = step_name,
        ylabel = count_name,
        legend = false,
        alpha = 0.35,
        linewidth = 1.2,
        color = :steelblue,
        size = (1100, 700),
    )

    for path in trajectories
        plot!(plt, 0:(length(path) - 1), path)
    end

    hline!(plt, [0, params.target_level], color = [:firebrick :forestgreen], linestyle = [:dash :dash])

    png_path = joinpath(outdir, base_filename * ".png")
    svg_path = joinpath(outdir, base_filename * ".svg")
    savefig(plt, png_path)
    savefig(plt, svg_path)

    summary_lines = [
        "=== Random-Walk Boundary Probability: Results ===",
        "Your starting $(count_name): $(params.initial_level)",
        "Your target $(count_name): $(params.target_level)",
        "Probability of +1 step each $(step_name): $(round(params.up_step_probability, digits = 4))",
        "Average $(count_name) change per $(step_name) (theory): $(round(ev_step, digits = 6))",
        "Number of simulated futures: $(params.n_paths)",
        "Max $(step_name) simulated per future: $(params.max_steps)",
        "Estimated chance of reaching upper boundary: $(round(win_prob, digits = 4))",
        "Estimated chance of hitting lower boundary: $(round(loss_prob, digits = 4))",
        "Average $(step_name) before stopping: $(round(avg_steps, digits = 2))",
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

    data_path = joinpath(outdir, base_filename * "_durations.csv")
    if save_data
        open(data_path, "w") do io
            println(io, "path_id,reached_upper_boundary,stopping_step")
            for i in 1:params.n_paths
                println(io, "$(i),$(outcomes[i]),$(durations[i])")
            end
        end
    end

        report_path = joinpath(outdir, base_filename * "_report.html")
        if save_report
                write_html_report(
                        report_path,
                        "Random-Walk Boundary Report",
                        "Simulation dashboard for boundary-hit probabilities",
                        [
                                ("Upper boundary probability", string(round(win_prob, digits = 4))),
                                ("Lower boundary probability", string(round(loss_prob, digits = 4))),
                                ("Average stopping steps", string(round(avg_steps, digits = 2))),
                                ("Expected step value", string(round(ev_step, digits = 6))),
                                ("Start level", string(params.initial_level)),
                                ("Target level", string(params.target_level)),
                                ("Up-step probability", string(round(params.up_step_probability, digits = 4))),
                                ("Simulated paths", string(params.n_paths)),
                        ],
                        [
                                ("Chart (PNG)", png_path),
                                ("Chart (SVG)", svg_path),
                                ("Summary text", summary_path),
                                ("Durations CSV", data_path),
                        ],
                        png_path,
                )
                println("Saved report file: $(report_path)")
        end

    return (
        upper_boundary_probability = win_prob,
        lower_boundary_probability = loss_prob,
        average_steps = avg_steps,
        expected_step_value = ev_step,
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
    <link rel=\"preconnect\" href=\"https://fonts.googleapis.com\" />
    <link rel=\"preconnect\" href=\"https://fonts.gstatic.com\" crossorigin />
    <link href=\"https://fonts.googleapis.com/css2?family=Space+Grotesk:wght@400;500;700&family=IBM+Plex+Mono:wght@400;500&display=swap\" rel=\"stylesheet\" />
    <style>
        :root {
            --bg: #f2f5f7;
            --surface: #ffffff;
            --ink: #10222b;
            --muted: #4e6671;
            --line: #d8e2e7;
            --accent: #0e8a8a;
            --accent-soft: #d8f0ef;
            --warm: #f0a34a;
            --shadow: 0 18px 40px rgba(16, 34, 43, 0.08);
        }
        * { box-sizing: border-box; }
        body {
            margin: 0;
            font-family: "Space Grotesk", "Segoe UI", sans-serif;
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
            animation: rise .55s ease-out;
        }
        h1 {
            margin: 0 0 8px;
            font-size: clamp(1.5rem, 1.2rem + 1.4vw, 2.2rem);
            letter-spacing: -0.02em;
        }
        .sub {
            margin: 0;
            color: var(--muted);
            max-width: 64ch;
        }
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
            font-weight: 500;
            text-transform: uppercase;
            letter-spacing: 0.04em;
        }
        .card p {
            margin: 8px 0 0;
            font-family: "IBM Plex Mono", monospace;
            font-size: 1.06rem;
            color: #0f2f38;
        }
        .panel {
            background: var(--surface);
            border: 1px solid var(--line);
            border-radius: 20px;
            box-shadow: var(--shadow);
            overflow: hidden;
            animation: rise .65s ease-out;
        }
        .panel h2 {
            margin: 0;
            padding: 16px 18px;
            border-bottom: 1px solid var(--line);
            font-size: 1.05rem;
            background: linear-gradient(180deg, #fbfdfd 0%, #f6f9fa 100%);
        }
        .preview {
            display: block;
            width: 100%;
            max-height: 480px;
            object-fit: contain;
            background: #f9fbfb;
        }
        ul {
            list-style: none;
            margin: 0;
            padding: 8px 14px 14px;
        }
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
        a:hover { background: #cce9e7; }
        .foot {
            color: #5f747e;
            font-size: 0.82rem;
            text-align: right;
            padding-right: 2px;
        }
        @keyframes rise {
            from { opacity: 0; transform: translateY(10px); }
            to { opacity: 1; transform: translateY(0); }
        }
        @media (max-width: 640px) {
            body { padding: 14px 10px 24px; }
            .hero { padding: 18px; }
            .panel h2 { padding: 13px 14px; }
        }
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
