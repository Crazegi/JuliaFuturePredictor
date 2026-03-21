module WaitTimeOracle

using Distributions
using Plots

include(joinpath(@__DIR__, "..", "..", "tools", "ReportWriter.jl"))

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
        ReportWriter.write_html_report(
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

end
