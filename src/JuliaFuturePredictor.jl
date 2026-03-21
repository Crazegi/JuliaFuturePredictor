module JuliaFuturePredictor

# Lightweight package entrypoint so Pkg.test/CI can precompile the project.
include(joinpath(@__DIR__, "core", "app.jl"))

export main

end
