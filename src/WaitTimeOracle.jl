module WaitTimeOracle

using Distributions
using Plots

export QueueParams, run_oracle

struct QueueParams
    arrival_rate::Float64
    service_rate::Float64
    servers::Int64
    max_n::Int64
end

function validate(params::QueueParams)::Nothing
    params.arrival_rate > 0.0 || throw(ArgumentError("Arrivals per time unit must be greater than 0."))
    params.service_rate > 0.0 || throw(ArgumentError("Service rate per server must be greater than 0."))
    params.servers > 0 || throw(ArgumentError("Number of servers must be greater than 0."))
    params.max_n > 0 || throw(ArgumentError("Maximum people to show on chart must be greater than 0."))
    params.arrival_rate < params.servers * params.service_rate || throw(ArgumentError("Queue is unstable. Arrivals are too fast for service capacity (need arrivals < servers * service rate)."))
    return nothing
end

function traffic_intensity(params::QueueParams)::Float64
    return params.arrival_rate / (params.servers * params.service_rate)
end

function mmc_p0(params::QueueParams)::Float64
    a = params.arrival_rate / params.service_rate
    c = params.servers
    rho = traffic_intensity(params)

    partial_sum = 0.0
    for n in 0:(c - 1)
        partial_sum += (a ^ n) / Float64(factorial(big(n)))
    end

    tail_term = (a ^ c) / (Float64(factorial(big(c))) * (1.0 - rho))
    return 1.0 / (partial_sum + tail_term)
end

function mmc_probabilities(params::QueueParams)::Vector{Float64}
    p0 = mmc_p0(params)
    a = params.arrival_rate / params.service_rate
    c = params.servers

    probs = Vector{Float64}(undef, params.max_n + 1)
    for n in 0:params.max_n
        if n < c
            probs[n + 1] = ((a ^ n) / Float64(factorial(big(n)))) * p0
        else
            probs[n + 1] = ((a ^ n) / (Float64(factorial(big(c))) * (c ^ (n - c)))) * p0
        end
    end
    return probs
end

function run_oracle(
    params::QueueParams;
    outdir::String = "output",
    base_filename::String = "wait_time_oracle",
    queue_item_name::String = "people",
    time_unit::String = "time unit",
    save_summary::Bool = true,
    save_data::Bool = true,
    save_report::Bool = true,
)
    validate(params)
    mkpath(outdir)

    rho = traffic_intensity(params)
    p0 = mmc_p0(params)
    a = params.arrival_rate / params.service_rate
    c = params.servers

    p_wait = ((a ^ c) / (Float64(factorial(big(c))) * (1.0 - rho))) * p0
    lq = p_wait * rho / (1.0 - rho)
    wq = lq / params.arrival_rate
    w = wq + 1.0 / params.service_rate
    l = params.arrival_rate * w

    queue_probs = mmc_probabilities(params)
    n_values = collect(0:params.max_n)
    shown_mass = sum(queue_probs)

    # Poisson arrivals reference with mean offered load a = lambda/mu.
    arrivals_ref = Poisson(a)
    poisson_probs = [pdf(arrivals_ref, n) for n in n_values]

    plt = bar(
        n_values,
        queue_probs,
        label = "P(N = n)",
        color = :steelblue,
        alpha = 0.85,
        xlabel = "n $(queue_item_name) in system",
        ylabel = "Probability",
        title = "Wait Time Oracle Queue Distribution",
        size = (1100, 700),
    )
    scatter!(plt, n_values, poisson_probs, label = "Poisson reference", color = :orangered2, markersize = 3.6)

    png_path = joinpath(outdir, base_filename * ".png")
    svg_path = joinpath(outdir, base_filename * ".svg")
    savefig(plt, png_path)
    savefig(plt, svg_path)

    summary_lines = [
        "=== Wait Time Prediction: Results ===",
        "What is waiting in the queue: $(queue_item_name)",
        "Arrivals per $(time_unit): $(round(params.arrival_rate, digits = 6))",
        "Service speed per server per $(time_unit): $(round(params.service_rate, digits = 6))",
        "Number of servers: $(params.servers)",
        "Server load ratio (0 to 1 is safer): $(round(rho, digits = 6))",
        "Average $(queue_item_name) waiting in line: $(round(lq, digits = 6))",
        "Average $(queue_item_name) in full system: $(round(l, digits = 6))",
        "Average waiting time before service ($(time_unit)): $(round(wq, digits = 6))",
        "Average total time in system ($(time_unit)): $(round(w, digits = 6))",
        "Probability covered by displayed bars: $(round(shown_mass, digits = 6)) for $(queue_item_name) count 0 to $(params.max_n)",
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

    data_path = joinpath(outdir, base_filename * "_distribution.csv")
    if save_data
        open(data_path, "w") do io
            println(io, "n,queue_probability,poisson_reference")
            for j in eachindex(n_values)
                println(io, "$(n_values[j]),$(queue_probs[j]),$(poisson_probs[j])")
            end
        end
    end

    report_path = joinpath(outdir, base_filename * "_report.html")
    if save_report
        write_html_report(
            report_path,
            "Queue Wait-Time Report",
            "M/M/c service dashboard with waiting and load diagnostics",
            [
                ("Server load ratio", string(round(rho, digits = 6))),
                ("Average queue length", string(round(lq, digits = 6))),
                ("Average system size", string(round(l, digits = 6))),
                ("Average waiting time", string(round(wq, digits = 6)) * " " * time_unit),
                ("Average total time", string(round(w, digits = 6)) * " " * time_unit),
                ("Probability mass shown", string(round(shown_mass, digits = 6))),
                ("Arrival rate", string(round(params.arrival_rate, digits = 6))),
                ("Service rate per server", string(round(params.service_rate, digits = 6))),
            ],
            [
                ("Chart (PNG)", png_path),
                ("Chart (SVG)", svg_path),
                ("Summary text", summary_path),
                ("Distribution CSV", data_path),
            ],
            png_path,
        )
        println("Saved report file: $(report_path)")
    end

    return (
        rho = rho,
        lq = lq,
        wq = wq,
        l = l,
        w = w,
        shown_mass = shown_mass,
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
