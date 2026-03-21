module RandomWalkBoundary

using Random
using Statistics
using Plots

include(joinpath(@__DIR__, "..", "..", "tools", "ReportWriter.jl"))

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
                ReportWriter.write_html_report(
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

end
