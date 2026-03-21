using Test
using Dates

include(joinpath(@__DIR__, "..", "src", "tools", "ReportWriter.jl"))
include(joinpath(@__DIR__, "..", "src", "tools", "DataIngestor.jl"))
include(joinpath(@__DIR__, "..", "src", "theorems", "markov", "MarkovChainOracle.jl"))
include(joinpath(@__DIR__, "..", "src", "theorems", "branching", "BranchingProcessOracle.jl"))
include(joinpath(@__DIR__, "..", "src", "theorems", "bayesian", "BayesianUpdateOracle.jl"))
include(joinpath(@__DIR__, "..", "src", "core", "app.jl"))

@testset "ReportWriter" begin
    mktempdir() do dir
        report_path = joinpath(dir, "report.html")
        ReportWriter.write_html_report(
            report_path,
            "Test Report",
            "Subtitle",
            [("Metric A", "1.0")],
            [("Data", "data.csv")],
            "",
        )
        @test isfile(report_path)
        content = read(report_path, String)
        @test occursin("Test Report", content)
        @test occursin("Metric A", content)
    end
end

@testset "DataIngestor JSON" begin
    mktempdir() do dir
        input_path = joinpath(dir, "sample.json")
        write(input_path, "[{\"a\":1,\"b\":\"x\"},{\"a\":2,\"b\":\"y\"}]")

        params = DataIngestor.IngestParams(input_path, "json")
        result = DataIngestor.run_handler(params; outdir = dir, base_filename = "ingest_test")

        @test isfile(result.data_path)
        @test isfile(result.summary_path)
        @test isfile(result.report_path)

        csv_content = read(result.data_path, String)
        @test occursin("a,b", csv_content)
        @test occursin("1,x", csv_content)
    end
end

@testset "Markov/Branching/Bayesian Validation" begin
    @test isnothing(MarkovChainOracle.validate(MarkovChainOracle.MarkovParams(0.1, 0.2, 0.3, 10, 10, 42)))
    @test_throws ArgumentError MarkovChainOracle.validate(MarkovChainOracle.MarkovParams(-0.1, 0.2, 0.3, 10, 10, 42))

    @test isnothing(BranchingProcessOracle.validate(BranchingProcessOracle.BranchingParams(0.9, 10, 10, 20, 42)))
    @test_throws ArgumentError BranchingProcessOracle.validate(BranchingProcessOracle.BranchingParams(-0.1, 10, 10, 20, 42))

    @test isnothing(BayesianUpdateOracle.validate(BayesianUpdateOracle.BayesianParams(2.0, 2.0, 3, 4, 1000, 42)))
    @test_throws ArgumentError BayesianUpdateOracle.validate(BayesianUpdateOracle.BayesianParams(0.0, 2.0, 3, 4, 1000, 42))
end

@testset "Scenario DSL Batch Run" begin
    mktempdir() do dir
        scenario_path = joinpath(@__DIR__, "..", "examples", "scenarios", "minimal_batch.yaml")
        run_scenario([scenario_path, "--outdir", dir, "--name", "test_scenario"])

        @test isfile(joinpath(dir, "minimal_batch_scenario_summary.txt"))
        @test isfile(joinpath(dir, "minimal_batch_scenario_results.csv"))
        @test isfile(joinpath(dir, "run_history.csv"))
    end
end
