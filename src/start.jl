include(joinpath(@__DIR__, "core", "app.jl"))

if isempty(ARGS)
    # One-file entrypoint for beginners: open interactive chooser immediately.
    main(["interactive"])
else
    # Advanced use: forward CLI args unchanged.
    main(ARGS)
end
