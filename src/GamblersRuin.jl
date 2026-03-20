module GamblersRuin

using Random
using Statistics
using Plots

export SimParams, run_simulation

struct SimParams
    initial_bankroll::Int64
    goal_bankroll::Int64
    p_win::Float64
    n_paths::Int64
    max_steps::Int64
    rng_seed::Int64
end

function validate(params::SimParams)::Nothing
    params.initial_bankroll > 0 || throw(ArgumentError("Start level must be greater than 0."))
    params.goal_bankroll > params.initial_bankroll || throw(ArgumentError("Target level must be greater than start level."))
    0.0 < params.p_win < 1.0 || throw(ArgumentError("Up-step probability must be between 0 and 1 (for example 0.49)."))
    params.n_paths > 0 || throw(ArgumentError("Number of simulations must be greater than 0."))
    params.max_steps > 0 || throw(ArgumentError("Maximum steps per simulation must be greater than 0."))
    return nothing
end

function expected_step_value(p_win::Float64)::Float64
    # One-step expected bankroll change for unit-size bets: +1 with p, -1 with (1-p).
    return (1.0 * p_win) + (-1.0 * (1.0 - p_win))
end

function run_single_path(params::SimParams, rng::AbstractRNG)::Tuple{Vector{Int64},Bool,Int64}
    bankroll = params.initial_bankroll
    trajectory = Vector{Int64}(undef, params.max_steps + 1)
    trajectory[1] = bankroll

    for step in 1:params.max_steps
        bankroll += rand(rng) < params.p_win ? 1 : -1
        trajectory[step + 1] = bankroll

        if bankroll <= 0
            return trajectory[1:(step + 1)], false, step
        elseif bankroll >= params.goal_bankroll
            return trajectory[1:(step + 1)], true, step
        end
    end

    hit_goal = bankroll >= params.goal_bankroll
    return trajectory, hit_goal, params.max_steps
end

function run_simulation(
    params::SimParams;
    outdir::String = "output",
    base_filename::String = "gamblers_ruin",
    count_name::String = "money units",
    step_name::String = "rounds",
)
    validate(params)
    mkpath(outdir)

    rng = MersenneTwister(params.rng_seed)
    trajectories = Vector{Vector{Int64}}(undef, params.n_paths)
    outcomes = Vector{Bool}(undef, params.n_paths)
    durations = Vector{Int64}(undef, params.n_paths)

    for i in 1:params.n_paths
        path, won, steps = run_single_path(params, rng)
        trajectories[i] = path
        outcomes[i] = won
        durations[i] = steps
    end

    win_prob = mean(outcomes)
    loss_prob = 1.0 - win_prob
    avg_steps = mean(durations)
    ev_step = expected_step_value(params.p_win)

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

    hline!(plt, [0, params.goal_bankroll], color = [:firebrick :forestgreen], linestyle = [:dash :dash])

    png_path = joinpath(outdir, base_filename * ".png")
    svg_path = joinpath(outdir, base_filename * ".svg")
    savefig(plt, png_path)
    savefig(plt, svg_path)

    println("=== Random-Walk Boundary Probability: Results ===")
    println("Your starting $(count_name)                 : $(params.initial_bankroll)")
    println("Your target $(count_name)                   : $(params.goal_bankroll)")
    println("Probability of +1 step each $(step_name)      : $(round(params.p_win, digits = 4))")
    println("Average $(count_name) change per $(step_name) (theory): $(round(ev_step, digits = 6))")
    println("Number of simulated futures                 : $(params.n_paths)")
    println("Max $(step_name) simulated per future       : $(params.max_steps)")
    println("Estimated chance of reaching upper boundary : $(round(win_prob, digits = 4))")
    println("Estimated chance of hitting lower boundary  : $(round(loss_prob, digits = 4))")
    println("Average $(step_name) before stopping        : $(round(avg_steps, digits = 2))")
    println("Saved chart files                           : $(png_path), $(svg_path)")

    return (
        win_probability = win_prob,
        loss_probability = loss_prob,
        average_steps = avg_steps,
        expected_step_value = ev_step,
        png_path = png_path,
        svg_path = svg_path,
    )
end

end
