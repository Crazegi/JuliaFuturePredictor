module ViralTrend

using DifferentialEquations
using Plots

export SIRParams, run_prediction

struct SIRParams
    beta::Float64
    gamma::Float64
    s0::Float64
    i0::Float64
    r0::Float64
    tmax::Float64
    dt::Float64
end

function validate(params::SIRParams)::Nothing
    params.beta > 0.0 || throw(ArgumentError("Spread rate must be greater than 0."))
    params.gamma > 0.0 || throw(ArgumentError("Recovery rate must be greater than 0."))
    params.s0 >= 0.0 || throw(ArgumentError("Starting susceptible fraction must be 0 or greater."))
    params.i0 >= 0.0 || throw(ArgumentError("Starting infected fraction must be 0 or greater."))
    params.r0 >= 0.0 || throw(ArgumentError("Starting recovered fraction must be 0 or greater."))
    (params.s0 + params.i0 + params.r0) > 0.0 || throw(ArgumentError("The starting fractions cannot all be 0."))
    params.tmax > 0.0 || throw(ArgumentError("Days to simulate must be greater than 0."))
    params.dt > 0.0 || throw(ArgumentError("Time step (days) must be greater than 0."))
    return nothing
end

function sir_ode!(du::Vector{Float64}, u::Vector{Float64}, p::Tuple{Float64, Float64}, _t::Float64)::Nothing
    s, i, r = u
    beta, gamma = p
    du[1] = -beta * s * i
    du[2] = beta * s * i - gamma * i
    du[3] = gamma * i
    return nothing
end

function run_prediction(
    params::SIRParams;
    outdir::String = "output",
    base_filename::String = "viral_trend",
    tracked_name::String = "people",
    time_unit::String = "days",
    save_summary::Bool = true,
    save_data::Bool = true,
    save_report::Bool = true,
)
    validate(params)
    mkpath(outdir)

    u0 = [params.s0, params.i0, params.r0]
    prob = ODEProblem(sir_ode!, u0, (0.0, params.tmax), (params.beta, params.gamma))
    sol = solve(prob, Tsit5(); saveat = params.dt)

    t = sol.t
    s = sol[1, :]
    i = sol[2, :]
    r = sol[3, :]

    peak_index = argmax(i)
    peak_day = t[peak_index]
    peak_infected = i[peak_index]

    plt = plot(
        t,
        s,
        label = "Susceptible",
        color = :royalblue,
        linewidth = 2.4,
        xlabel = time_unit,
        ylabel = "Fraction of $(tracked_name)",
        title = "Viral Trend Predictor (SIR)",
        size = (1100, 700),
    )
    plot!(plt, t, i, label = "Infected", color = :orangered2, linewidth = 2.4)
    plot!(plt, t, r, label = "Recovered", color = :forestgreen, linewidth = 2.4)
    vline!(plt, [peak_day], label = "Peak infection", linestyle = :dash, color = :gray25)

    png_path = joinpath(outdir, base_filename * ".png")
    svg_path = joinpath(outdir, base_filename * ".svg")
    savefig(plt, png_path)
    savefig(plt, svg_path)

    summary_lines = [
        "=== Viral Trend Prediction: Results ===",
        "How fast spread happens: $(round(params.beta, digits = 6))",
        "How fast recovery happens: $(round(params.gamma, digits = 6))",
        "What this trend counts: $(tracked_name)",
        "Starting groups (susceptible, infected, recovered): ($(params.s0), $(params.i0), $(params.r0))",
        "Total simulated time ($(time_unit)): $(round(params.tmax, digits = 2))",
        "$(time_unit) with highest infected level: $(round(peak_day, digits = 3))",
        "Highest infected fraction of $(tracked_name): $(round(peak_infected, digits = 6))",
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
            println(io, "time,susceptible,infected,recovered")
            for j in eachindex(t)
                println(io, "$(t[j]),$(s[j]),$(i[j]),$(r[j])")
            end
        end
    end

        report_path = joinpath(outdir, base_filename * "_report.html")
        if save_report
                write_html_report(
                        report_path,
                        "Viral Trend Forecast Report",
                        "SIR dashboard with spread, recovery, and peak timing insights",
                        [
                                ("Peak infected fraction", string(round(peak_infected, digits = 6))),
                                ("Peak time", string(round(peak_day, digits = 3)) * " " * time_unit),
                                ("Spread rate (beta)", string(round(params.beta, digits = 6))),
                                ("Recovery rate (gamma)", string(round(params.gamma, digits = 6))),
                                ("Start susceptible", string(round(params.s0, digits = 6))),
                                ("Start infected", string(round(params.i0, digits = 6))),
                                ("Start recovered", string(round(params.r0, digits = 6))),
                                ("Simulated duration", string(round(params.tmax, digits = 2)) * " " * time_unit),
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
        peak_day = peak_day,
        peak_infected = peak_infected,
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
