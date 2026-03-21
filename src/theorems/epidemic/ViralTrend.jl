module ViralTrend

using DifferentialEquations
using Plots

include(joinpath(@__DIR__, "..", "..", "tools", "ReportWriter.jl"))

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
                ReportWriter.write_html_report(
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

end
