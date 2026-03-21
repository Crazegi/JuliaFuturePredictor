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

@testset "Scenario DSL Strict Key Validation" begin
    mktempdir() do dir
        scenario_path = joinpath(dir, "bad_params.yaml")
        write(
            scenario_path,
            """
scenario:
  name: strict_validation_case
  runs:
    - id: bad_markov
      theorem: markov_chain
      params:
        p01: 0.08
        p10: 0.20
        start_state1_probability: 0.10
        number_of_steps: 20
        number_of_paths: 200
        typo_field: 999
""",
        )

        @test_throws ArgumentError run_scenario([scenario_path, "--outdir", dir])
    end
end

@testset "Scenario DSL Continue On Error" begin
    mktempdir() do dir
        scenario_path = joinpath(dir, "continue_on_error.yaml")
        write(
            scenario_path,
            """
scenario:
  name: continue_error_case
  runs:
    - id: first_bad
      theorem: markov_chain
      params:
        p01: 0.08
        p10: 0.20
        start_state1_probability: 0.10
        number_of_steps: 20
        number_of_paths: 200
        typo_field: 999
      output:
        directory: output
        name: should_fail_first
    - id: second_good
      theorem: wait_time
      params:
        arrivals_per_time_unit: 3.2
        service_per_server_per_time_unit: 4.5
        number_of_servers: 2
        max_people_to_plot: 15
      output:
        directory: output
        name: should_succeed_second
""",
        )

        @test_throws ArgumentError run_scenario([scenario_path, "--outdir", dir, "--continue-on-error"])
        @test isfile(joinpath(dir, "continue_error_case_scenario_results.csv"))
        csv = read(joinpath(dir, "continue_error_case_scenario_results.csv"), String)
        @test occursin("first_bad,markov_chain,failed", csv)
        @test occursin("second_good,wait_time,success", csv)
    end
end

  @testset "Scenario DSL Custom Syntax" begin
    mktempdir() do dir
      scenario_path = joinpath(@__DIR__, "..", "examples", "scenarios", "cheatsheet_example.yaml")
      run_scenario([scenario_path, "--outdir", dir, "--only-tag", "smoke"])

      csv_path = joinpath(dir, "cheatsheet_demo_scenario_results.csv")
      @test isfile(csv_path)
      csv = read(csv_path, String)
      @test occursin("markov_alias_keys,markov_chain,success", csv)
      @test occursin("queue_alias_keys,wait_time,success", csv)
      @test occursin("secretary_canonical_keys,unknown,skipped", csv)
      @test occursin("disabled_example,unknown,skipped", csv)
    end
  end

@testset "Scenario DSL Matrix TagMode DryRun" begin
    mktempdir() do dir
        scenario_path = joinpath(dir, "matrix_tagmode_dryrun.yaml")
        write(
            scenario_path,
            """
scenario:
  name: growth_features_case
  defaults:
    output:
      name_prefix: matrixdemo
    behavior:
      dry_run: true
  runs:
    - id: matrix_wait
      theorem: queue
      tags: [smoke, fast]
      matrix:
        max_n: [10, 12]
        servers: [1, 2]
      params:
        lambda: 3.2
        mu: 4.5
    - id: tag_all_candidate
      theorem: markov
      tags: [smoke, nightly]
      params:
        p01: 0.08
        p10: 0.20
        start_p1: 0.10
        n_steps: 10
        n_paths: 120
""",
        )

        run_scenario([
            scenario_path,
            "--outdir",
            dir,
            "--only-tag",
            "smoke",
            "--only-tag",
            "nightly",
            "--tag-mode",
            "all",
        ])

        csv_path = joinpath(dir, "growth_features_case_scenario_results.csv")
        summary_path = joinpath(dir, "growth_features_case_scenario_summary.txt")

        @test isfile(csv_path)
        @test isfile(summary_path)

        csv = read(csv_path, String)
        summary = read(summary_path, String)

        @test occursin("matrix_wait__max_n_10__servers_1,unknown,skipped", csv)
        @test occursin("matrix_wait__max_n_10__servers_2,unknown,skipped", csv)
        @test occursin("matrix_wait__max_n_12__servers_1,unknown,skipped", csv)
        @test occursin("matrix_wait__max_n_12__servers_2,unknown,skipped", csv)
        @test occursin("tag_all_candidate,markov_chain,planned,matrixdemo_tag_all_candidate,dry-run", csv)

        @test occursin("Skipped: 4", summary)
        @test occursin("Planned: 1", summary)
        @test occursin("Tag mode: all", summary)
        @test occursin("Dry run: true", summary)
    end
end

@testset "Scenario DSL Templates" begin
    mktempdir() do dir
        scenario_path = joinpath(dir, "templates_case.yaml")
        write(
            scenario_path,
            """
scenario:
  name: template_case
  defaults:
    output:
      name_prefix: template_case
  templates:
    markov_base:
      theorem: markov
      tags: [smoke, templated]
      params:
        p01: 0.08
        p10: 0.20
        start_p1: 0.10
        n_steps: 20
        n_paths: 300
    markov_fast:
      use: markov_base
      params:
        n_steps: 10
  runs:
    - id: inherited_run
      use: markov_fast
    - id: overridden_run
      use: markov_base
      params:
        n_paths: 120
""",
        )

        run_scenario([scenario_path, "--outdir", dir, "--dry-run"])

        csv_path = joinpath(dir, "template_case_scenario_results.csv")
        @test isfile(csv_path)
        csv = read(csv_path, String)

        @test occursin("inherited_run,markov_chain,planned", csv)
        @test occursin("overridden_run,markov_chain,planned", csv)
    end
end

@testset "Scenario DSL Expressions" begin
    mktempdir() do dir
        scenario_path = joinpath(dir, "expressions_case.yaml")
        write(
            scenario_path,
            """
scenario:
  name: expression_case
  defaults:
    output:
      name_prefix: expression_case
  runs:
    - id: bootstrap
      theorem: markov
      let:
        vars.batch_size: "=max(600, 100)"
        params.n_steps: "=6 * 2"
      params:
        p01: 0.08
        p10: 0.20
        start_p1: 0.10
        n_paths: 300
    - id: conditional_followup
      theorem: markov
      when: '=(success("bootstrap") || planned("bootstrap")) && var("batch_size", 0) >= 600'
      let:
        params.n_paths: '=var("batch_size") + 100'
      params:
        p01: 0.08
        p10: 0.20
        start_p1: 0.10
        n_steps: 12
    - id: should_skip
      theorem: markov
      when: '=failed("bootstrap")'
      params:
        p01: 0.08
        p10: 0.20
        start_p1: 0.10
        n_steps: 12
        n_paths: 100
""",
        )

        run_scenario([scenario_path, "--outdir", dir, "--dry-run"])

        csv_path = joinpath(dir, "expression_case_scenario_results.csv")
        @test isfile(csv_path)
        csv = read(csv_path, String)

        @test occursin("bootstrap,markov_chain,planned", csv)
        @test occursin("conditional_followup,markov_chain,planned", csv)
        @test occursin("should_skip,markov_chain,skipped", csv)
        @test occursin("when condition is false", csv)
    end
end

@testset "Scenario DSL Multiverse Halton" begin
    mktempdir() do dir
        scenario_path = joinpath(dir, "multiverse_case.yaml")
        write(
            scenario_path,
            """
scenario:
  name: multiverse_case
  defaults:
    output:
      name_prefix: multiverse_case
  runs:
    - id: baseline_mv
      theorem: markov
      multiverse:
        universes: 4
        strategy: halton
        seed: 9
        jitter:
          p01: 0.02
          p10: 0.03
      params:
        p01: 0.08
        p10: 0.20
        start_p1: 0.10
        n_steps: 12
        n_paths: 240
""",
        )

        run_scenario([scenario_path, "--outdir", dir, "--dry-run"])

        csv_path = joinpath(dir, "multiverse_case_scenario_results.csv")
        summary_path = joinpath(dir, "multiverse_case_scenario_summary.txt")
        @test isfile(csv_path)
        @test isfile(summary_path)

        csv = read(csv_path, String)
        summary = read(summary_path, String)

        @test occursin("baseline_mv__u1,markov_chain,planned", csv)
        @test occursin("baseline_mv__u2,markov_chain,planned", csv)
        @test occursin("baseline_mv__u3,markov_chain,planned", csv)
        @test occursin("baseline_mv__u4,markov_chain,planned", csv)
        @test occursin("Planned: 4", summary)
    end
end

@testset "Scenario DSL Microcode Logic Gates" begin
    mktempdir() do dir
        scenario_path = joinpath(dir, "microcode_case.yaml")
        write(
            scenario_path,
            """
scenario:
  name: microcode_case
  defaults:
    output:
      name_prefix: microcode_case
  runs:
    - id: gate_bootstrap
      theorem: markov
      microcode:
        word_bits: 12
        registers:
          R0: "0b101010101010"
          R1: "0x3F"
        program:
          - "MOV R11 3"
          - "MOV R5 0"
          - "LOOP:"
          - "XOR R5 R5 1"
          - "DJNZ R11 LOOP"
          - "NAND R2 R0 R1"
          - "NOR R3 R0 R1"
          - "XNOR R4 R2 R3"
          - "JZ R5 COLD"
          - "POPCNT R12 R0"
          - "JMP DONE"
          - "COLD:"
          - "MOV R12 0"
          - "DONE:"
          - "CLZ R13 R0"
          - "CTZ R14 R1"
          - "OR R6 R12 R14"
          - "ROL R7 R6 3"
          - "SHR R8 R7 2"
          - "BUF R9 R8"
        exports:
          vars.gate_word: R9
          vars.gate_ok: R6
          params.n_paths: R8
      params:
        p01: 0.08
        p10: 0.20
        start_p1: 0.10
        n_steps: 20
        n_paths: 200

    - id: gate_followup
      theorem: markov
      when: '=var("gate_ok", 0) > 0 && (planned("gate_bootstrap") || success("gate_bootstrap"))'
      params:
        p01: 0.08
        p10: 0.20
        start_p1: 0.10
        n_steps: 20
        n_paths: 180
""",
        )

        run_scenario([scenario_path, "--outdir", dir, "--dry-run"])

        csv_path = joinpath(dir, "microcode_case_scenario_results.csv")
        @test isfile(csv_path)
        csv = read(csv_path, String)

        @test occursin("gate_bootstrap,markov_chain,planned", csv)
        @test occursin("gate_followup,markov_chain,planned", csv)
    end
end

@testset "Scenario DSL Microcode 15 Exotic Opcodes" begin
    mktempdir() do dir
        scenario_path = joinpath(dir, "microcode_15_exotic.yaml")
        write(
            scenario_path,
            """
scenario:
  name: microcode_15_exotic
  defaults:
    output:
      name_prefix: microcode_15
  runs:
    - id: exotic_bootstrap
      theorem: markov
      microcode:
        word_bits: 16
        max_steps: 400
        registers:
          R0: "0x00F3"
          R1: "0x0A5C"
        program:
          - "MUL R2 R0 3"
          - "DIV R3 R2 2"
          - "MOD R4 R3 7"
          - "MIN R5 R0 R1"
          - "MAX R6 R0 R1"
          - "SATADD R7 R6 0xFFFF"
          - "SATSUB R8 R7 0x200"
          - "BITSET R9 R8 5"
          - "BITCLR R10 R9 1"
          - "BITTGL R11 R10 3"
          - "BITTEST R12 R11 3"
          - "BSWAP R13 R11"
          - "REVBIT R14 R13"
          - "LFSR R15 R14 0xB400 5"
          - "CMOVNZ R16 R12 R15"
        exports:
          vars.exotic_signal: R16
          params.n_paths: R16
      params:
        p01: 0.08
        p10: 0.20
        start_p1: 0.10
        n_steps: 12
        n_paths: 150

    - id: exotic_followup
      theorem: markov
      when: '=var("exotic_signal", 0) >= 0 && (planned("exotic_bootstrap") || success("exotic_bootstrap"))'
      params:
        p01: 0.08
        p10: 0.20
        start_p1: 0.10
        n_steps: 12
        n_paths: 150
""",
        )

        run_scenario([scenario_path, "--outdir", dir, "--dry-run"])

        csv_path = joinpath(dir, "microcode_15_exotic_scenario_results.csv")
        @test isfile(csv_path)
        csv = read(csv_path, String)

        @test occursin("exotic_bootstrap,markov_chain,planned", csv)
        @test occursin("exotic_followup,markov_chain,planned", csv)
    end
end

@testset "Scenario DSL High-Level Expression Helpers" begin
    mktempdir() do dir
        scenario_path = joinpath(dir, "expr_helpers_case.yaml")
        write(
            scenario_path,
            """
scenario:
  name: expr_helpers_case
  defaults:
    output:
      name_prefix: expr_helpers
  runs:
    - id: prep
      theorem: markov
      let:
        vars.a: "=42"
        vars.mean_hint: "=avg(2, 4, 6, 8)"
      params:
        p01: 0.08
        p10: 0.20
        start_p1: 0.10
        n_steps: 12
        n_paths: 120

    - id: helper_driven
      theorem: markov
      when: '=(all_ok("prep") && any_ok("prep") && none_failed("prep") && between(ok_rate(), 0.0, 1.0) && has_var("a"))'
      let:
        params.n_paths: '=clamp(sumv(var("a", 0), 50), 100, 500)'
        vars.pick: '=coalesce(var("missing", nothing), var("a", 0), 7)'
      params:
        p01: 0.08
        p10: 0.20
        start_p1: 0.10
        n_steps: 12
        n_paths: 100
""",
        )

        run_scenario([scenario_path, "--outdir", dir, "--dry-run"])

        csv_path = joinpath(dir, "expr_helpers_case_scenario_results.csv")
        @test isfile(csv_path)
        csv = read(csv_path, String)

        @test occursin("prep,markov_chain,planned", csv)
        @test occursin("helper_driven,markov_chain,planned", csv)
    end
end

@testset "Scenario DSL Tri-State System" begin
    mktempdir() do dir
        scenario_path = joinpath(dir, "tri_state_case.yaml")
        write(
            scenario_path,
            """
scenario:
  name: tri_state_case
  defaults:
    output:
      name_prefix: tri_state_case
  runs:
    - id: tri_probe
      theorem: markov
      microcode:
        word_bits: 8
        program:
          - "TRICMP R1 15 10 20"
        exports:
          vars.temp_code: R1
      let:
        vars.temp_state: '=int_to_tri(var("temp_code", 1))'
      params:
        p01: 0.08
        p10: 0.20
        start_p1: 0.10
        n_steps: 12
        n_paths: 120

    - id: middle_path
      theorem: markov
      when: '=(tri_is_middle(15, 10, 20) && var("temp_state", "low") == "middle")'
      let:
        vars.middle_ok: '=tri_to_int(tri_state(15, 10, 20))'
      params:
        p01: 0.08
        p10: 0.20
        start_p1: 0.10
        n_steps: 12
        n_paths: 120

    - id: high_path
      theorem: markov
      when: '=tri_is_high(15, 10, 20)'
      params:
        p01: 0.08
        p10: 0.20
        start_p1: 0.10
        n_steps: 12
        n_paths: 120
""",
        )

        run_scenario([scenario_path, "--outdir", dir, "--dry-run"])

        csv_path = joinpath(dir, "tri_state_case_scenario_results.csv")
        @test isfile(csv_path)
        csv = read(csv_path, String)

        @test occursin("tri_probe,markov_chain,planned", csv)
        @test occursin("middle_path,markov_chain,planned", csv)
        @test occursin("high_path,markov_chain,skipped", csv)
    end
end
