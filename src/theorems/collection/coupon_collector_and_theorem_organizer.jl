# ================================================================
# Coupon Collector + Theorem File Organizer (Beginner-Friendly)
# ================================================================
# This script has two independent parts:
#   Part 1) A fun Monte Carlo simulation of the Coupon Collector problem.
#   Part 2) A practical file organizer for theorem-related files.
#
# You can run either function separately, or run both from the "Fun Zone"
# at the bottom of this file.

using Random
using Statistics

# ----------------------------------------------------------------
# Part 1: Coupon Collector Simulation
# ----------------------------------------------------------------
# Problem idea:
# You are collecting a set of unique items (cards, stickers, etc.).
# Each draw gives exactly one random item from 1..total_items.
#
# Question:
# How many draws do we need (on average) to collect ALL unique items?

"""
    simulate_coupon_collector(total_items, simulations=10_000)

Run `simulations` Monte Carlo trials of the coupon collector process
for a collection with `total_items` unique item types.

Returns a named tuple with summary statistics.
"""
function simulate_coupon_collector(total_items::Integer, simulations::Integer = 10_000)
    # Basic validation so beginners get helpful errors early.
    total_items > 0 || throw(ArgumentError("total_items must be greater than 0."))
    simulations > 0 || throw(ArgumentError("simulations must be greater than 0."))

    draws_needed = Vector{Int}(undef, simulations)

    # Run many independent experiments.
    for sim in 1:simulations
        # We track collected item types with a Bool vector.
        # collected[i] = true means item i has been seen already.
        collected = falses(total_items)
        unique_collected = 0
        draws = 0

        # Keep drawing until we have every item type.
        while unique_collected < total_items
            draws += 1
            item = rand(1:total_items)

            # If this is a new item type, mark it as collected.
            if !collected[item]
                collected[item] = true
                unique_collected += 1
            end
        end

        draws_needed[sim] = draws
    end

    avg_draws = mean(draws_needed)
    min_draws = minimum(draws_needed)
    max_draws = maximum(draws_needed)
    median_draws = median(draws_needed)

    # Fun, easy-to-read summary for the console.
    println("\n================ Coupon Collector: Fun Simulation ================")
    println("Running $(simulations) simulations...")
    println("On average, you need to buy $(round(avg_draws, digits=2)) packs to collect all $(total_items) items!")
    println("Quick stats: min=$(min_draws), median=$(round(median_draws, digits=2)), max=$(max_draws)")
    println("=================================================================\n")

    return (
        total_items = Int(total_items),
        simulations = Int(simulations),
        average_draws = avg_draws,
        minimum_draws = min_draws,
        median_draws = median_draws,
        maximum_draws = max_draws,
        draws_needed = draws_needed,
    )
end

# ----------------------------------------------------------------
# Part 2: Theorem File Organizer
# ----------------------------------------------------------------
# This function scans a target folder and moves files into concept
# folders based on keywords in file names.
#
# Example keyword -> destination folder:
#   birthday -> Birthday_Paradox
#   coupon   -> Coupon_Collector
#   gambler  -> Gambler_Ruin
#   bayes    -> Bayes_Theorem
#   markov   -> Markov_Chains

"""
    organize_theorem_files(target_directory=".")

Scan `target_directory` for files with theorem-related keywords in their
names, create concept folders when needed, and move files safely.

Returns a named tuple with movement details.
"""
function organize_theorem_files(target_directory::AbstractString = ".")
    # Resolve to an absolute path so logs are clear and predictable.
    root = abspath(target_directory)
    isdir(root) || throw(ArgumentError("Target directory does not exist: $(root)"))

    # Keyword routing table: first matching keyword decides destination.
    keyword_to_folder = [
        ("birthday", "Birthday_Paradox"),
        ("coupon", "Coupon_Collector"),
        ("gambler", "Gambler_Ruin"),
        ("bayes", "Bayes_Theorem"),
        ("markov", "Markov_Chains"),
    ]

    # Safety list: never move the launcher/script and core project files.
    protected_files = Set([
        basename(@__FILE__),
        "start.jl",
        "Project.toml",
        "Manifest.toml",
        ".gitignore",
    ])

    moved_files = NamedTuple[]

    # Read all entries in the target directory (non-recursive).
    entries = readdir(root)

    for entry in entries
        source_path = joinpath(root, entry)

        # Skip directories; only organize files.
        isfile(source_path) || continue

        # Skip protected files to avoid moving essential project files.
        entry in protected_files && continue

        # Match by lowercase filename for case-insensitive behavior.
        lower_name = lowercase(entry)

        destination_folder = nothing
        matched_keyword = nothing

        for (keyword, folder_name) in keyword_to_folder
            if occursin(keyword, lower_name)
                destination_folder = folder_name
                matched_keyword = keyword
                break
            end
        end

        # No theorem keyword found -> leave file where it is.
        isnothing(destination_folder) && continue

        destination_dir = joinpath(root, destination_folder)

        # Create concept folder if it doesn't exist yet.
        if !isdir(destination_dir)
            mkpath(destination_dir)
        end

        destination_path = joinpath(destination_dir, entry)

        # Safe move rule:
        # If destination filename already exists, create a unique name
        # like file_1.txt, file_2.txt, etc. to avoid overwriting.
        if isfile(destination_path)
            base, ext = splitext(entry)
            counter = 1
            while isfile(destination_path)
                candidate_name = "$(base)_$(counter)$(ext)"
                destination_path = joinpath(destination_dir, candidate_name)
                counter += 1
            end
        end

        # Move file now that destination is safe.
        mv(source_path, destination_path)

        push!(
            moved_files,
            (
                file = entry,
                keyword = matched_keyword,
                to_folder = destination_folder,
                new_path = destination_path,
            ),
        )
    end

    # Print a clean summary for the user.
    println("\n================ Theorem File Organizer =================")
    println("Scanned folder: $(root)")

    if isempty(moved_files)
        println("No matching theorem files were found. Nothing moved.")
    else
        println("Moved $(length(moved_files)) file(s):")
        for info in moved_files
            println(" - $(info.file)  ->  $(info.to_folder)  (keyword: $(info.keyword))")
        end
    end
    println("========================================================\n")

    return (
        target_directory = root,
        moved_count = length(moved_files),
        moved_files = moved_files,
    )
end

# ----------------------------------------------------------------
# Fun Zone (edit these values!)
# ----------------------------------------------------------------
# Set RUN_DEMO = true if you want this file to automatically run both parts
# when you execute:
#   julia --project=. src/theorems/collection/coupon_collector_and_theorem_organizer.jl

const RUN_DEMO = false

# Example scenario: collecting 50 distinct Pokemon cards.
const total_items = 50
const simulations = 10_000

# Folder to organize in Part 2 ("." means current folder).
const target_directory = "."

if abspath(PROGRAM_FILE) == (@__FILE__) && RUN_DEMO
    # Part 1 demo run
    simulate_coupon_collector(total_items, simulations)

    # Part 2 demo run
    organize_theorem_files(target_directory)
end

# ----------------------------------------------------------------
# How to run (quick guide)
# ----------------------------------------------------------------
# 1) Run both parts from this file:
#    julia --project=. src/theorems/collection/coupon_collector_and_theorem_organizer.jl
#
# 2) Run only Part 1 from command line:
#    julia --project=. -e "include(\"src/theorems/collection/coupon_collector_and_theorem_organizer.jl\"); simulate_coupon_collector(50, 10_000)"
#
# 3) Run only Part 2 from command line:
#    julia --project=. -e "include(\"src/theorems/collection/coupon_collector_and_theorem_organizer.jl\"); organize_theorem_files(\".\")"
