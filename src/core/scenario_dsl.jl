using YAML

const SCENARIO_DEFAULT_SEED = Int64(20260320)
const SUPPORTED_SCENARIO_THEOREMS = (
    "random_walk",
    "viral_trend",
    "wait_time",
    "markov_chain",
    "branching_process",
    "bayesian_update",
    "secretary_theorem",
)

const SCENARIO_THEOREM_ALIASES = Dict(
    "gamblers_ruin" => "random_walk",
    "randomwalk" => "random_walk",
    "sir" => "viral_trend",
    "sir_model" => "viral_trend",
    "queue" => "wait_time",
    "queueing" => "wait_time",
    "markov" => "markov_chain",
    "branching" => "branching_process",
    "bayesian" => "bayesian_update",
    "secretary" => "secretary_theorem",
)

const SCENARIO_ALLOWED_SPEC_KEYS = Set(["name", "description", "defaults", "templates", "runs"])
const SCENARIO_ALLOWED_RUN_INPUT_KEYS = Set(["id", "use", "theorem", "params", "output", "enabled", "tags", "matrix", "multiverse", "microcode", "when", "let"])
const SCENARIO_ALLOWED_RUN_KEYS = Set(["id", "theorem", "params", "output", "enabled", "tags", "matrix", "multiverse", "microcode", "when", "let"])
const SCENARIO_ALLOWED_OUTPUT_KEYS = Set(["directory", "name"])
const SCENARIO_ALLOWED_DEFAULTS_KEYS = Set(["output", "behavior"])
const SCENARIO_ALLOWED_DEFAULTS_OUTPUT_KEYS = Set(["directory", "name_prefix"])
const SCENARIO_ALLOWED_DEFAULTS_BEHAVIOR_KEYS = Set(["continue_on_error", "tag_mode", "dry_run"])
const SCENARIO_ALLOWED_TEMPLATE_KEYS = Set(["use", "theorem", "params", "output", "enabled", "tags", "matrix", "multiverse", "microcode", "when", "let"])
const SCENARIO_ALLOWED_MULTIVERSE_KEYS = Set(["universes", "strategy", "seed", "jitter"])
const SCENARIO_ALLOWED_MICROCODE_KEYS = Set(["word_bits", "registers", "program", "exports", "max_steps"])

const SCENARIO_PARAM_ALIASES = Dict{String, Dict{String, Vector{String}}}(
    "random_walk" => Dict(
        "initial_level" => ["initial_level", "start_level"],
        "target_level" => ["target_level", "goal_level"],
        "up_step_probability" => ["up_step_probability", "p_win"],
        "number_of_simulations" => ["number_of_simulations", "n_paths"],
        "max_steps_per_simulation" => ["max_steps_per_simulation", "max_steps"],
        "random_seed" => ["random_seed", "rng_seed", "seed"],
    ),
    "viral_trend" => Dict(
        "spread_rate" => ["spread_rate", "beta"],
        "recovery_rate" => ["recovery_rate", "gamma"],
        "start_susceptible" => ["start_susceptible", "s0"],
        "start_infected" => ["start_infected", "i0"],
        "start_recovered" => ["start_recovered", "r0"],
        "days_to_simulate" => ["days_to_simulate", "tmax"],
        "time_step_days" => ["time_step_days", "dt"],
    ),
    "wait_time" => Dict(
        "arrivals_per_time_unit" => ["arrivals_per_time_unit", "arrival_rate", "lambda"],
        "service_per_server_per_time_unit" => ["service_per_server_per_time_unit", "service_rate", "mu"],
        "number_of_servers" => ["number_of_servers", "servers"],
        "max_people_to_plot" => ["max_people_to_plot", "max_n"],
    ),
    "markov_chain" => Dict(
        "p01" => ["p01"],
        "p10" => ["p10"],
        "start_state1_probability" => ["start_state1_probability", "start_p1"],
        "number_of_steps" => ["number_of_steps", "n_steps"],
        "number_of_paths" => ["number_of_paths", "n_paths"],
        "random_seed" => ["random_seed", "rng_seed", "seed"],
    ),
    "branching_process" => Dict(
        "offspring_mean" => ["offspring_mean"],
        "start_population" => ["start_population"],
        "number_of_generations" => ["number_of_generations", "n_generations"],
        "number_of_lineages" => ["number_of_lineages", "n_lineages"],
        "random_seed" => ["random_seed", "rng_seed", "seed"],
    ),
    "bayesian_update" => Dict(
        "prior_alpha" => ["prior_alpha"],
        "prior_beta" => ["prior_beta"],
        "observed_successes" => ["observed_successes"],
        "observed_failures" => ["observed_failures"],
        "posterior_samples" => ["posterior_samples"],
        "random_seed" => ["random_seed", "rng_seed", "seed"],
    ),
    "secretary_theorem" => Dict(
        "number_of_candidates" => ["number_of_candidates", "n_candidates"],
        "number_of_trials" => ["number_of_trials", "n_trials"],
        "random_seed" => ["random_seed", "rng_seed", "seed"],
    ),
)

function _scenario_error(msg::AbstractString)
    throw(ArgumentError("Scenario DSL error: " * String(msg)))
end

function _validate_allowed_keys(dict::Dict{String, Any}, allowed::Set{String}, context::AbstractString)::Nothing
    extras = sort([k for k in keys(dict) if !(k in allowed)])
    if !isempty(extras)
        _scenario_error("$(context) has unknown field(s): $(join(extras, ", ")).")
    end
    return nothing
end

function _collect_aliases(alias_map::Dict{String, Vector{String}})::Set{String}
    out = Set{String}()
    for values in values(alias_map)
        for key in values
            push!(out, key)
        end
    end
    return out
end

function _validate_no_unknown_params(theorem::String, params_dict::Dict{String, Any}, context::AbstractString)::Nothing
    alias_map = get(SCENARIO_PARAM_ALIASES, theorem, Dict{String, Vector{String}}())
    allowed_keys = _collect_aliases(alias_map)
    extras = sort([k for k in keys(params_dict) if !(k in allowed_keys)])
    if !isempty(extras)
        _scenario_error("$(context) contains unknown parameter(s) for theorem '$(theorem)': $(join(extras, ", ")).")
    end
    return nothing
end

function _csv_escape(value::AbstractString)::String
    if occursin(',', value) || occursin('"', value) || occursin('\n', value)
        return string('"', replace(value, '"' => "\"\""), '"')
    end
    return value
end

function _as_dict(value, context::AbstractString)::Dict{String, Any}
    value isa Dict || _scenario_error("$(context) must be a mapping/object.")
    out = Dict{String, Any}()
    for (k, v) in value
        out[string(k)] = v
    end
    return out
end

function _as_vector(value, context::AbstractString)::Vector{Any}
    value isa AbstractVector || _scenario_error("$(context) must be a list/array.")
    return collect(value)
end

function _get_with_aliases(dict::Dict{String, Any}, aliases::Vector{String}, context::AbstractString; required::Bool = true, default = nothing)
    for key in aliases
        if haskey(dict, key)
            return dict[key]
        end
    end
    if required
        _scenario_error("$(context) is missing required field. Expected one of: $(join(aliases, ", ")).")
    end
    return default
end

function _to_string(value, context::AbstractString)::String
    value isa AbstractString || _scenario_error("$(context) must be a string.")
    return strip(String(value))
end

function _to_int64(value, context::AbstractString)::Int64
    if value isa Int64
        return value
    elseif value isa Integer
        return Int64(value)
    elseif value isa AbstractFloat
        isfinite(value) || _scenario_error("$(context) must be finite.")
        round(value) == value || _scenario_error("$(context) must be a whole number.")
        return Int64(round(value))
    elseif value isa AbstractString
        try
            return parse(Int64, strip(value))
        catch
            _scenario_error("$(context) must be a whole number.")
        end
    else
        _scenario_error("$(context) must be a whole number.")
    end
end

function _to_float64(value, context::AbstractString)::Float64
    if value isa Float64
        return value
    elseif value isa AbstractFloat
        return Float64(value)
    elseif value isa Integer
        return Float64(value)
    elseif value isa AbstractString
        try
            return parse(Float64, strip(value))
        catch
            _scenario_error("$(context) must be a decimal number.")
        end
    else
        _scenario_error("$(context) must be a decimal number.")
    end
end

function _to_bool(value, context::AbstractString)::Bool
    if value isa Bool
        return value
    elseif value isa AbstractString
        normalized = lowercase(strip(value))
        normalized in ("true", "yes", "1", "on") && return true
        normalized in ("false", "no", "0", "off") && return false
    end
    _scenario_error("$(context) must be a boolean value.")
end

function _to_string_vector(value, context::AbstractString)::Vector{String}
    items = _as_vector(value, context)
    return [_to_string(item, context) for item in items]
end

function _normalize_tag_mode(value::String, context::AbstractString)::String
    mode = lowercase(strip(value))
    mode in ("any", "all") || _scenario_error("$(context) must be 'any' or 'all'.")
    return mode
end

function _normalize_theorem_name(raw::String)::String
    normalized = lowercase(strip(raw))
    return get(SCENARIO_THEOREM_ALIASES, normalized, normalized)
end

function _sanitize_fragment(value)::String
    raw = lowercase(string(value))
    cooked = replace(raw, r"[^a-z0-9]+" => "_")
    cooked = strip(cooked, '_')
    return isempty(cooked) ? "value" : cooked
end

function _halton(index::Int, base::Int)::Float64
    i = index
    f = 1.0
    r = 0.0
    while i > 0
        f /= base
        r += f * (i % base)
        i = i ÷ base
    end
    return r
end

function _normalize_register_name(raw, context::AbstractString)::String
    name = uppercase(_to_string(raw, context))
    isempty(name) && _scenario_error("$(context) register name cannot be empty.")
    startswith(name, "R") || _scenario_error("$(context) register names must start with R.")
    return name
end

function _parse_int_literal(text::String, context::AbstractString)::Int64
    s = strip(text)
    isempty(s) && _scenario_error("$(context) integer literal cannot be empty.")
    sign = Int64(1)
    if startswith(s, "+")
        s = s[2:end]
    elseif startswith(s, "-")
        sign = Int64(-1)
        s = s[2:end]
    end
    isempty(s) && _scenario_error("$(context) integer literal is invalid.")
    if startswith(lowercase(s), "0x")
        return sign * Int64(parse(UInt64, s[3:end]; base = 16))
    elseif startswith(lowercase(s), "0b")
        return sign * Int64(parse(UInt64, s[3:end]; base = 2))
    else
        return parse(Int64, s)
    end
end

function _mask_value(value::Int64, mask::UInt64)::Int64
    return Int64(reinterpret(Int64, reinterpret(UInt64, value) & mask))
end

function _tokenize_instruction(raw::String, context::AbstractString)::Vector{String}
    line = strip(raw)
    isempty(line) && return String[]
    startswith(line, "#") && return String[]
    cleaned = replace(line, "," => " ")
    tokens = split(cleaned)
    isempty(tokens) && _scenario_error("$(context) has invalid instruction syntax.")
    return tokens
end

function _run_microcode!(
    run_dict::Dict{String, Any},
    run_context::AbstractString,
    params_dict::Dict{String, Any},
    vars_by_name::Dict{String, Any},
)::Nothing
    haskey(run_dict, "microcode") || return nothing

    mc = _as_dict(run_dict["microcode"], "$(run_context).microcode")
    _validate_allowed_keys(mc, SCENARIO_ALLOWED_MICROCODE_KEYS, "$(run_context).microcode")

    word_bits = haskey(mc, "word_bits") ? _to_int64(mc["word_bits"], "$(run_context).microcode.word_bits") : Int64(16)
    (1 <= word_bits <= 63) || _scenario_error("$(run_context).microcode.word_bits must be in [1, 63].")
    mask = (UInt64(1) << word_bits) - UInt64(1)

    regs = Dict{String, Int64}()
    if haskey(mc, "registers")
        reg_init = _as_dict(mc["registers"], "$(run_context).microcode.registers")
        for (k, v) in reg_init
            reg_name = _normalize_register_name(k, "$(run_context).microcode.registers key")
            regs[reg_name] = _mask_value(_to_int64(v, "$(run_context).microcode.registers.$(reg_name)"), mask)
        end
    end

    getv(token::String, ctx::String)::Int64 = begin
        up = uppercase(token)
        if haskey(regs, up)
            regs[up]
        else
            _mask_value(_parse_int_literal(token, ctx), mask)
        end
    end

    setr(name::String, value::Int64, ctx::String)::Nothing = begin
        reg_name = _normalize_register_name(name, ctx)
        regs[reg_name] = _mask_value(value, mask)
        nothing
    end

    reverse_bits_word(v::UInt64)::UInt64 = begin
        out = UInt64(0)
        for i in 0:(Int(word_bits) - 1)
            bit = (v >> i) & UInt64(1)
            out |= (bit << (Int(word_bits) - 1 - i))
        end
        out & mask
    end

    bswap_word(v::UInt64)::UInt64 = begin
        nbytes = Int(cld(word_bits, Int64(8)))
        out = UInt64(0)
        for i in 0:(nbytes - 1)
            byte = (v >> (8 * i)) & UInt64(0xff)
            out |= (byte << (8 * (nbytes - 1 - i)))
        end
        out & mask
    end

    program = _as_vector(get(mc, "program", Any[]), "$(run_context).microcode.program")
    isempty(program) && _scenario_error("$(run_context).microcode.program cannot be empty.")
    length(program) <= 4096 || _scenario_error("$(run_context).microcode.program exceeds max instructions (4096).")

    compiled = Vector{Tuple{Int, Vector{String}}}()
    labels = Dict{String, Int}()

    for (line_no, ins_any) in enumerate(program)
        ins = _to_string(ins_any, "$(run_context).microcode.program[$(line_no)]")
        tokens = _tokenize_instruction(ins, "$(run_context).microcode.program[$(line_no)]")
        isempty(tokens) && continue

        local_tokens = tokens
        while !isempty(local_tokens) && endswith(local_tokens[1], ":")
            label = uppercase(strip(chop(local_tokens[1], tail = 1)))
            isempty(label) && _scenario_error("$(run_context).microcode.program[$(line_no)] has empty label.")
            haskey(labels, label) && _scenario_error("$(run_context).microcode.program[$(line_no)] duplicates label $(label).")
            labels[label] = length(compiled) + 1
            local_tokens = local_tokens[2:end]
        end

        isempty(local_tokens) && continue
        push!(compiled, (line_no, local_tokens))
    end

    isempty(compiled) && _scenario_error("$(run_context).microcode.program has no executable instructions.")
    default_max_steps = Int64(max(1024, length(compiled) * 64))
    max_steps = haskey(mc, "max_steps") ? _to_int64(mc["max_steps"], "$(run_context).microcode.max_steps") : default_max_steps
    max_steps >= 1 || _scenario_error("$(run_context).microcode.max_steps must be >= 1.")

    ip = 1
    steps = Int64(0)
    while 1 <= ip <= length(compiled)
        steps += 1
        steps <= max_steps || _scenario_error("$(run_context).microcode exceeded max_steps=$(max_steps).")

        (line_no, tokens) = compiled[ip]
        ctx = "$(run_context).microcode.program[$(line_no)]"
        op = uppercase(tokens[1])

        if op == "MOV"
            length(tokens) == 3 || _scenario_error("$(ctx) MOV expects 2 operands.")
            setr(tokens[2], getv(tokens[3], ctx), ctx)
            ip += 1
        elseif op == "AND" || op == "OR" || op == "XOR" || op == "NAND" || op == "NOR" || op == "XNOR" || op == "ADD" || op == "SUB" || op == "MUL" || op == "DIV" || op == "MOD" || op == "MIN" || op == "MAX" || op == "SATADD" || op == "SATSUB"
            length(tokens) == 4 || _scenario_error("$(ctx) $(op) expects 3 operands.")
            a = getv(tokens[3], ctx)
            b = getv(tokens[4], ctx)
            result = if op == "AND"
                a & b
            elseif op == "OR"
                a | b
            elseif op == "XOR"
                xor(a, b)
            elseif op == "NAND"
                ~(a & b)
            elseif op == "NOR"
                ~(a | b)
            elseif op == "XNOR"
                ~xor(a, b)
            elseif op == "ADD"
                a + b
            elseif op == "MUL"
                a * b
            elseif op == "DIV"
                b == 0 && _scenario_error("$(ctx) DIV by zero.")
                a ÷ b
            elseif op == "MOD"
                b == 0 && _scenario_error("$(ctx) MOD by zero.")
                rem(a, b)
            elseif op == "MIN"
                min(a, b)
            elseif op == "MAX"
                max(a, b)
            elseif op == "SATADD"
                max_word = Int64(mask)
                min(max_word, max(0, a + b))
            elseif op == "SATSUB"
                max_word = Int64(mask)
                min(max_word, max(0, a - b))
            else
                a - b
            end
            setr(tokens[2], result, ctx)
            ip += 1
        elseif op == "NOT" || op == "BUF" || op == "POPCNT" || op == "CLZ" || op == "CTZ" || op == "BSWAP" || op == "REVBIT"
            length(tokens) == 3 || _scenario_error("$(ctx) $(op) expects 2 operands.")
            a = getv(tokens[3], ctx)
            au = reinterpret(UInt64, a) & mask
            result = if op == "NOT"
                ~a
            elseif op == "BUF"
                a
            elseif op == "POPCNT"
                Int64(count_ones(au))
            elseif op == "CLZ"
                au == 0 ? Int64(word_bits) : Int64(leading_zeros(au) - (64 - Int(word_bits)))
            elseif op == "BSWAP"
                Int64(reinterpret(Int64, bswap_word(au)))
            elseif op == "REVBIT"
                Int64(reinterpret(Int64, reverse_bits_word(au)))
            else
                au == 0 ? Int64(word_bits) : Int64(trailing_zeros(au))
            end
            setr(tokens[2], result, ctx)
            ip += 1
        elseif op == "BITSET" || op == "BITCLR" || op == "BITTGL" || op == "BITTEST"
            length(tokens) == 4 || _scenario_error("$(ctx) $(op) expects 3 operands.")
            a = reinterpret(UInt64, getv(tokens[3], ctx)) & mask
            bit = Int(mod(getv(tokens[4], ctx), word_bits))
            bitmask = (UInt64(1) << bit)
            result_u = if op == "BITSET"
                a | bitmask
            elseif op == "BITCLR"
                a & ~bitmask
            elseif op == "BITTGL"
                xor(a, bitmask)
            else
                ((a & bitmask) == 0) ? UInt64(0) : UInt64(1)
            end
            setr(tokens[2], reinterpret(Int64, result_u), ctx)
            ip += 1
        elseif op == "LFSR"
            length(tokens) == 5 || _scenario_error("$(ctx) LFSR expects 4 operands.")
            state = reinterpret(UInt64, getv(tokens[3], ctx)) & mask
            taps = reinterpret(UInt64, getv(tokens[4], ctx)) & mask
            rounds = Int(max(0, getv(tokens[5], ctx)))
            for _ in 1:rounds
                parity = isodd(count_ones(state & taps)) ? UInt64(1) : UInt64(0)
                state = ((state >> 1) | (parity << (Int(word_bits) - 1))) & mask
            end
            setr(tokens[2], reinterpret(Int64, state), ctx)
            ip += 1
        elseif op == "TRICMP"
            length(tokens) == 5 || _scenario_error("$(ctx) TRICMP expects 4 operands.")
            value = getv(tokens[3], ctx)
            low_cut = getv(tokens[4], ctx)
            high_cut = getv(tokens[5], ctx)
            high_cut >= low_cut || _scenario_error("$(ctx) TRICMP requires high_cut >= low_cut.")
            tri = if value < low_cut
                Int64(0)
            elseif value > high_cut
                Int64(2)
            else
                Int64(1)
            end
            setr(tokens[2], tri, ctx)
            ip += 1
        elseif op == "CMOVNZ"
            length(tokens) == 4 || _scenario_error("$(ctx) CMOVNZ expects 3 operands.")
            dst = _normalize_register_name(tokens[2], ctx)
            cond = getv(tokens[3], ctx)
            src = getv(tokens[4], ctx)
            if cond != 0
                regs[dst] = _mask_value(src, mask)
            elseif !haskey(regs, dst)
                regs[dst] = Int64(0)
            end
            ip += 1
        elseif op == "SHL" || op == "SHR" || op == "ROL" || op == "ROR"
            length(tokens) == 4 || _scenario_error("$(ctx) $(op) expects 3 operands.")
            a = getv(tokens[3], ctx)
            s = Int(mod(getv(tokens[4], ctx), word_bits))
            au = reinterpret(UInt64, a) & mask
            result_u = if op == "SHL"
                (au << s) & mask
            elseif op == "SHR"
                (au >> s) & mask
            elseif op == "ROL"
                ((au << s) | (au >> (word_bits - s))) & mask
            else
                ((au >> s) | (au << (word_bits - s))) & mask
            end
            setr(tokens[2], reinterpret(Int64, result_u), ctx)
            ip += 1
        elseif op == "JMP"
            length(tokens) == 2 || _scenario_error("$(ctx) JMP expects 1 operand.")
            label = uppercase(tokens[2])
            haskey(labels, label) || _scenario_error("$(ctx) JMP unknown label $(label).")
            ip = labels[label]
        elseif op == "JZ" || op == "JNZ"
            length(tokens) == 3 || _scenario_error("$(ctx) $(op) expects 2 operands.")
            value = getv(tokens[2], ctx)
            label = uppercase(tokens[3])
            haskey(labels, label) || _scenario_error("$(ctx) $(op) unknown label $(label).")
            do_jump = op == "JZ" ? value == 0 : value != 0
            ip = do_jump ? labels[label] : ip + 1
        elseif op == "DJNZ"
            length(tokens) == 3 || _scenario_error("$(ctx) DJNZ expects 2 operands.")
            reg = _normalize_register_name(tokens[2], ctx)
            haskey(regs, reg) || _scenario_error("$(ctx) DJNZ register $(reg) is not initialized.")
            regs[reg] = _mask_value(regs[reg] - 1, mask)
            label = uppercase(tokens[3])
            haskey(labels, label) || _scenario_error("$(ctx) DJNZ unknown label $(label).")
            ip = regs[reg] != 0 ? labels[label] : ip + 1
        else
            _scenario_error("$(ctx) has unknown opcode: $(op)")
        end
    end

    exports = _as_dict(get(mc, "exports", Dict{String, Any}()), "$(run_context).microcode.exports")
    for (target_raw, source_raw) in exports
        target = _to_string(target_raw, "$(run_context).microcode.exports target")
        source = _normalize_register_name(source_raw, "$(run_context).microcode.exports.$(target)")
        haskey(regs, source) || _scenario_error("$(run_context).microcode.exports.$(target) references unknown register $(source).")
        value = regs[source]

        if startswith(target, "vars.")
            name = target[6:end]
            isempty(name) && _scenario_error("$(run_context).microcode.exports target 'vars.' must include name.")
            vars_by_name[name] = value
        elseif startswith(target, "params.")
            name = target[8:end]
            isempty(name) && _scenario_error("$(run_context).microcode.exports target 'params.' must include key.")
            params_dict[name] = value
        else
            params_dict[target] = value
        end
    end
    return nothing
end

function _expand_multiverse(run_dict::Dict{String, Any}, run_context::AbstractString)::Vector{Dict{String, Any}}
    if !haskey(run_dict, "multiverse")
        return [run_dict]
    end

    multiverse = _as_dict(run_dict["multiverse"], "$(run_context).multiverse")
    _validate_allowed_keys(multiverse, SCENARIO_ALLOWED_MULTIVERSE_KEYS, "$(run_context).multiverse")

    universes = haskey(multiverse, "universes") ? _to_int64(multiverse["universes"], "$(run_context).multiverse.universes") : Int64(3)
    universes >= 1 || _scenario_error("$(run_context).multiverse.universes must be >= 1.")

    strategy = haskey(multiverse, "strategy") ? lowercase(_to_string(multiverse["strategy"], "$(run_context).multiverse.strategy")) : "halton"
    strategy == "halton" || _scenario_error("$(run_context).multiverse.strategy only supports 'halton' in v1.")

    seed = haskey(multiverse, "seed") ? _to_int64(multiverse["seed"], "$(run_context).multiverse.seed") : Int64(17)
    seed >= 0 || _scenario_error("$(run_context).multiverse.seed must be >= 0.")

    jitter = haskey(multiverse, "jitter") ? _as_dict(multiverse["jitter"], "$(run_context).multiverse.jitter") : Dict{String, Any}()

    amp_by_key = Dict{String, Float64}()
    for (k, v) in jitter
        key = _to_string(k, "$(run_context).multiverse.jitter key")
        amp = _to_float64(v, "$(run_context).multiverse.jitter.$(key)")
        amp >= 0.0 || _scenario_error("$(run_context).multiverse.jitter.$(key) must be >= 0.")
        amp_by_key[key] = amp
    end

    base_run = Dict{String, Any}(run_dict)
    delete!(base_run, "multiverse")

    base_id = haskey(base_run, "id") ? _to_string(base_run["id"], "$(run_context).id") : "multiverse_run"
    jitter_keys = sort(collect(keys(amp_by_key)))
    primes = [2, 3, 5, 7, 11, 13, 17, 19, 23, 29]

    expanded = Dict{String, Any}[]
    for u in 1:universes
        u_run = Dict{String, Any}(base_run)
        params = haskey(u_run, "params") ? _as_dict(u_run["params"], "$(run_context).params") : Dict{String, Any}()
        params_copy = Dict{String, Any}(params)

        for (dim, key) in enumerate(jitter_keys)
            haskey(params_copy, key) || _scenario_error("$(run_context).multiverse.jitter.$(key) requires params.$(key) to exist in the run.")
            base_value = _to_float64(params_copy[key], "$(run_context).params.$(key)")
            amp = amp_by_key[key]
            seq = _halton(Int(u + seed), primes[1 + ((dim - 1) % length(primes))])
            centered = 2.0 * seq - 1.0
            params_copy[key] = base_value + centered * amp
        end

        u_run["params"] = params_copy
        u_run["id"] = string(base_id, "__u", u)
        push!(expanded, u_run)
    end

    return expanded
end

function _validate_expr_safety(expr::AbstractString, context::AbstractString)::Nothing
    expr_s = String(expr)
    isempty(strip(expr_s)) && _scenario_error("$(context) expression cannot be empty.")

    # Guard against obvious code-injection constructs; this runtime only supports expression-style logic.
    disallowed = [
        "@", ";", "[", "]", "{", "}", "begin", "end", "quote", "module", "baremodule",
        "import", "using", "include", "eval", "ccall", "global", "local", "let", "while", "for", "try",
    ]

    lowered = lowercase(expr_s)
    for token in disallowed
        occursin(token, lowered) && _scenario_error("$(context) contains disallowed token: $(token)")
    end

    # Block dotted module/function access like Base.xxx or Main.xxx.
    occursin(r"[A-Za-z_][A-Za-z0-9_]*\.", expr_s) && _scenario_error("$(context) cannot use dotted access.")
    return nothing
end

function _to_expr_text(value, context::AbstractString)::String
    if value isa AbstractString
        raw = strip(String(value))
        if startswith(raw, "=")
            expr = strip(raw[2:end])
            _validate_expr_safety(expr, context)
            return expr
        end
        return repr(raw)
    elseif value isa Number || value isa Bool
        return string(value)
    else
        _scenario_error("$(context) must be a string, number, or boolean.")
    end
end

function _build_expr_module(
    status_by_id::Dict{String, String},
    vars_by_name::Dict{String, Any},
    current_run_id::String,
)::Module
    m = Module(:ScenarioExprRuntime)

    Core.eval(m, :(const _status_by_id = $(status_by_id)))
    Core.eval(m, :(const _vars_by_name = $(vars_by_name)))
    Core.eval(m, :(const _current_run_id = $(current_run_id)))

    Core.eval(m, quote
        const TRI_LOW = "low"
        const TRI_MIDDLE = "middle"
        const TRI_HIGH = "high"

        status(run_id) = get(_status_by_id, String(run_id), "unknown")
        success(run_id) = status(run_id) == "success"
        failed(run_id) = status(run_id) == "failed"
        skipped(run_id) = status(run_id) == "skipped"
        planned(run_id) = status(run_id) == "planned"
        exists(run_id) = haskey(_status_by_id, String(run_id))
        ok(run_id) = (status(run_id) == "success") || (status(run_id) == "planned")

        runs_succeeded() = count(==("success"), values(_status_by_id))
        runs_failed() = count(==("failed"), values(_status_by_id))
        runs_skipped() = count(==("skipped"), values(_status_by_id))
        runs_planned() = count(==("planned"), values(_status_by_id))

        # 10 high-level helpers for scenario orchestration expressions.
        clamp(x, lo, hi) = Base.max(lo, Base.min(hi, x))
        between(x, lo, hi) = (x >= lo) && (x <= hi)
        sumv(xs...) = Base.sum(xs)
        avg(xs...) = isempty(xs) ? 0.0 : (Base.sum(xs) / length(xs))
        any_ok(ids...) = Base.any(id -> ok(id), ids)
        all_ok(ids...) = Base.all(id -> ok(id), ids)
        none_failed(ids...) = Base.all(id -> !failed(id), ids)
        ok_rate() = isempty(_status_by_id) ? 0.0 : (count(v -> v == "success" || v == "planned", values(_status_by_id)) / length(_status_by_id))
        has_var(name) = haskey(_vars_by_name, String(name))
        coalesce(xs...) = begin
            for x in xs
                if !(x === nothing)
                    return x
                end
            end
            return nothing
        end
        tri_state(x, low_cut, high_cut) = begin
            high_cut >= low_cut || error("tri_state requires high_cut >= low_cut")
            if x < low_cut
                TRI_LOW
            elseif x > high_cut
                TRI_HIGH
            else
                TRI_MIDDLE
            end
        end
        tri_is_low(x, low_cut, high_cut) = tri_state(x, low_cut, high_cut) == TRI_LOW
        tri_is_middle(x, low_cut, high_cut) = tri_state(x, low_cut, high_cut) == TRI_MIDDLE
        tri_is_high(x, low_cut, high_cut) = tri_state(x, low_cut, high_cut) == TRI_HIGH
        tri_to_int(state) = begin
            s = lowercase(String(state))
            s == TRI_LOW && return 0
            s == TRI_MIDDLE && return 1
            s == TRI_HIGH && return 2
            error("tri_to_int expects low/middle/high")
        end
        int_to_tri(code) = begin
            c = Int(code)
            c == 0 && return TRI_LOW
            c == 1 && return TRI_MIDDLE
            c == 2 && return TRI_HIGH
            error("int_to_tri expects 0/1/2")
        end
        tri_blend_max(a, b) = int_to_tri(max(tri_to_int(a), tri_to_int(b)))
        tri_blend_min(a, b) = int_to_tri(min(tri_to_int(a), tri_to_int(b)))

        var(name, default = nothing) = get(_vars_by_name, String(name), default)
        current_run() = _current_run_id

        abs(x) = Base.abs(x)
        min(x, y) = Base.min(x, y)
        max(x, y) = Base.max(x, y)
        round(x) = Base.round(x)
        floor(x) = Base.floor(x)
        ceil(x) = Base.ceil(x)
    end)

    return m
end

function _eval_expr(
    expr_text::AbstractString,
    context::AbstractString,
    status_by_id::Dict{String, String},
    vars_by_name::Dict{String, Any},
    current_run_id::String,
)
    expr_s = String(expr_text)
    _validate_expr_safety(expr_s, context)
    parsed = try
        Meta.parse(expr_s)
    catch err
        _scenario_error("$(context) parse error: $(err)")
    end

    runtime_mod = _build_expr_module(status_by_id, vars_by_name, current_run_id)
    return try
        Core.eval(runtime_mod, parsed)
    catch err
        _scenario_error("$(context) evaluation error: $(err)")
    end
end

function _apply_let_assignments!(
    run_dict::Dict{String, Any},
    params_dict::Dict{String, Any},
    run_context::AbstractString,
    status_by_id::Dict{String, String},
    vars_by_name::Dict{String, Any},
    run_id::String,
)::Nothing
    haskey(run_dict, "let") || return nothing
    let_dict = _as_dict(run_dict["let"], "$(run_context).let")

    for (target, raw_value) in let_dict
        target_name = _to_string(target, "$(run_context).let target")
        isempty(target_name) && _scenario_error("$(run_context).let has empty target key.")

        expr_text = _to_expr_text(raw_value, "$(run_context).let.$(target_name)")
        computed = _eval_expr(expr_text, "$(run_context).let.$(target_name)", status_by_id, vars_by_name, run_id)

        if startswith(target_name, "vars.")
            var_name = target_name[6:end]
            isempty(var_name) && _scenario_error("$(run_context).let target 'vars.' must include a variable name.")
            vars_by_name[var_name] = computed
        elseif startswith(target_name, "params.")
            param_name = target_name[8:end]
            isempty(param_name) && _scenario_error("$(run_context).let target 'params.' must include a parameter name.")
            params_dict[param_name] = computed
        else
            params_dict[target_name] = computed
        end
    end
    return nothing
end

function _should_run_when(
    run_dict::Dict{String, Any},
    run_context::AbstractString,
    status_by_id::Dict{String, String},
    vars_by_name::Dict{String, Any},
    run_id::String,
)::Bool
    if !haskey(run_dict, "when")
        return true
    end
    expr_text = _to_expr_text(run_dict["when"], "$(run_context).when")
    value = _eval_expr(expr_text, "$(run_context).when", status_by_id, vars_by_name, run_id)
    return _to_bool(value, "$(run_context).when")
end

function _clone_value(value)
    if value isa Dict
        out = Dict{String, Any}()
        for (k, v) in value
            out[string(k)] = _clone_value(v)
        end
        return out
    elseif value isa AbstractVector
        return [_clone_value(v) for v in value]
    else
        return value
    end
end

function _merge_maps(base::Dict{String, Any}, overlay::Dict{String, Any})::Dict{String, Any}
    merged = Dict{String, Any}()
    for (k, v) in base
        merged[k] = _clone_value(v)
    end
    for (k, v) in overlay
        if haskey(merged, k) && merged[k] isa Dict && v isa Dict
            merged[k] = _merge_maps(_as_dict(merged[k], "merge.base.$(k)"), _as_dict(v, "merge.overlay.$(k)"))
        else
            merged[k] = _clone_value(v)
        end
    end
    return merged
end

function _resolve_templates(spec::Dict{String, Any})::Dict{String, Dict{String, Any}}
    if !haskey(spec, "templates")
        return Dict{String, Dict{String, Any}}()
    end

    templates_raw = _as_dict(spec["templates"], "scenario.templates")
    isempty(templates_raw) && _scenario_error("scenario.templates cannot be empty when provided.")

    normalized = Dict{String, Dict{String, Any}}()
    for (name, body_any) in templates_raw
        template_name = _to_string(name, "scenario.templates key")
        isempty(template_name) && _scenario_error("scenario.templates keys cannot be empty.")
        body = _as_dict(body_any, "scenario.templates.$(template_name)")
        _validate_allowed_keys(body, SCENARIO_ALLOWED_TEMPLATE_KEYS, "scenario.templates.$(template_name)")
        normalized[template_name] = body
    end

    cache = Dict{String, Dict{String, Any}}()

    function resolve_one(name::String, stack::Set{String})::Dict{String, Any}
        haskey(normalized, name) || _scenario_error("Unknown template referenced: $(name)")
        if haskey(cache, name)
            return cache[name]
        end
        name in stack && _scenario_error("Template cycle detected at template '$(name)'.")

        current = normalized[name]
        push!(stack, name)

        merged = Dict{String, Any}()
        if haskey(current, "use")
            parent_name = _to_string(current["use"], "scenario.templates.$(name).use")
            merged = _merge_maps(resolve_one(parent_name, stack), Dict{String, Any}())
        end

        local_body = Dict{String, Any}(current)
        if haskey(local_body, "use")
            delete!(local_body, "use")
        end
        merged = _merge_maps(merged, local_body)

        delete!(stack, name)
        cache[name] = merged
        return merged
    end

    resolved = Dict{String, Dict{String, Any}}()
    for name in keys(normalized)
        resolved[name] = resolve_one(name, Set{String}())
    end
    return resolved
end

function _resolve_runs_with_templates(spec::Dict{String, Any}, runs::Vector{Any})::Vector{Any}
    templates = _resolve_templates(spec)
    resolved = Vector{Any}()

    for (idx, run_any) in enumerate(runs)
        context = "scenario.runs[$(idx)]"
        run_dict = _as_dict(run_any, context)
        _validate_allowed_keys(run_dict, SCENARIO_ALLOWED_RUN_INPUT_KEYS, context)

        merged = Dict{String, Any}()
        if haskey(run_dict, "use")
            template_name = _to_string(run_dict["use"], "$(context).use")
            haskey(templates, template_name) || _scenario_error("$(context).use references unknown template '$(template_name)'.")
            merged = _merge_maps(merged, templates[template_name])
        end

        run_local = Dict{String, Any}(run_dict)
        if haskey(run_local, "use")
            delete!(run_local, "use")
        end
        merged = _merge_maps(merged, run_local)
        _validate_allowed_keys(merged, SCENARIO_ALLOWED_RUN_KEYS, context)

        push!(resolved, merged)
    end

    return resolved
end

function _build_matrix_combinations(keys::Vector{String}, lists::Vector{Vector{Any}})::Vector{Vector{Any}}
    result = Vector{Vector{Any}}()
    if isempty(keys)
        push!(result, Any[])
        return result
    end

    function rec(i::Int, acc::Vector{Any})
        if i > length(keys)
            push!(result, copy(acc))
            return
        end
        for v in lists[i]
            push!(acc, v)
            rec(i + 1, acc)
            pop!(acc)
        end
    end

    rec(1, Any[])
    return result
end

function _expand_single_run(run_dict::Dict{String, Any}, run_context::AbstractString)::Vector{Dict{String, Any}}
    matrix_expanded = Dict{String, Any}[]

    if haskey(run_dict, "matrix")
        matrix_dict = _as_dict(run_dict["matrix"], "$(run_context).matrix")
        isempty(matrix_dict) && _scenario_error("$(run_context).matrix cannot be empty.")

        matrix_keys = sort(collect(keys(matrix_dict)))
        matrix_lists = Vector{Vector{Any}}(undef, length(matrix_keys))
        for i in eachindex(matrix_keys)
            values = _as_vector(matrix_dict[matrix_keys[i]], "$(run_context).matrix.$(matrix_keys[i])")
            isempty(values) && _scenario_error("$(run_context).matrix.$(matrix_keys[i]) cannot be empty.")
            matrix_lists[i] = values
        end

        combos = _build_matrix_combinations(matrix_keys, matrix_lists)

        base_run = Dict{String, Any}(run_dict)
        delete!(base_run, "matrix")
        base_id = haskey(base_run, "id") ? _to_string(base_run["id"], "$(run_context).id") : "matrix_run"

        for combo in combos
            combo_run = Dict{String, Any}(base_run)
            params = haskey(combo_run, "params") ? _as_dict(combo_run["params"], "$(run_context).params") : Dict{String, Any}()
            params_copy = Dict{String, Any}(params)

            suffix_parts = String[]
            for i in eachindex(matrix_keys)
                key = matrix_keys[i]
                value = combo[i]
                params_copy[key] = value
                push!(suffix_parts, string(key, "_", _sanitize_fragment(value)))
            end

            combo_run["params"] = params_copy
            combo_run["id"] = string(base_id, "__", join(suffix_parts, "__"))
            push!(matrix_expanded, combo_run)
        end
    else
        push!(matrix_expanded, run_dict)
    end

    final_expanded = Dict{String, Any}[]
    for base in matrix_expanded
        append!(final_expanded, _expand_multiverse(base, run_context))
    end
    return final_expanded
end

function _expand_runs(runs::Vector{Any})::Vector{Dict{String, Any}}
    expanded = Dict{String, Any}[]
    for (idx, run_any) in enumerate(runs)
        run_context = "scenario.runs[$(idx)]"
        run_dict = _as_dict(run_any, run_context)
        _validate_allowed_keys(run_dict, SCENARIO_ALLOWED_RUN_KEYS, run_context)
        append!(expanded, _expand_single_run(run_dict, run_context))
    end
    return expanded
end

function _load_scenario_spec(path::String)::Dict{String, Any}
    isfile(path) || _scenario_error("Scenario file not found: $(path)")
    root = YAML.load_file(path)
    root_dict = _as_dict(root, "Top-level scenario file")

    spec = if haskey(root_dict, "scenario")
        _validate_allowed_keys(root_dict, Set(["scenario"]), "Top-level scenario file")
        _as_dict(root_dict["scenario"], "scenario")
    else
        root_dict
    end

    _validate_allowed_keys(spec, SCENARIO_ALLOWED_SPEC_KEYS, "scenario")
    haskey(spec, "runs") || _scenario_error("Scenario must include a runs list.")
    return spec
end

function _read_scenario_defaults(spec::Dict{String, Any})::Tuple{String, Union{Nothing, String}, Bool, String, Bool}
    defaults = haskey(spec, "defaults") ? _as_dict(spec["defaults"], "scenario.defaults") : Dict{String, Any}()
    _validate_allowed_keys(defaults, SCENARIO_ALLOWED_DEFAULTS_KEYS, "scenario.defaults")

    defaults_output = haskey(defaults, "output") ? _as_dict(defaults["output"], "scenario.defaults.output") : Dict{String, Any}()
    _validate_allowed_keys(defaults_output, SCENARIO_ALLOWED_DEFAULTS_OUTPUT_KEYS, "scenario.defaults.output")

    defaults_behavior = haskey(defaults, "behavior") ? _as_dict(defaults["behavior"], "scenario.defaults.behavior") : Dict{String, Any}()
    _validate_allowed_keys(defaults_behavior, SCENARIO_ALLOWED_DEFAULTS_BEHAVIOR_KEYS, "scenario.defaults.behavior")

    defaults_outdir = haskey(defaults_output, "directory") ? _to_string(defaults_output["directory"], "scenario.defaults.output.directory") : "output"
    defaults_name_prefix = haskey(defaults_output, "name_prefix") ? _to_string(defaults_output["name_prefix"], "scenario.defaults.output.name_prefix") : nothing
    defaults_continue_on_error = haskey(defaults_behavior, "continue_on_error") ? _to_bool(defaults_behavior["continue_on_error"], "scenario.defaults.behavior.continue_on_error") : false
    defaults_tag_mode = haskey(defaults_behavior, "tag_mode") ? _normalize_tag_mode(_to_string(defaults_behavior["tag_mode"], "scenario.defaults.behavior.tag_mode"), "scenario.defaults.behavior.tag_mode") : "any"
    defaults_dry_run = haskey(defaults_behavior, "dry_run") ? _to_bool(defaults_behavior["dry_run"], "scenario.defaults.behavior.dry_run") : false

    return defaults_outdir, defaults_name_prefix, defaults_continue_on_error, defaults_tag_mode, defaults_dry_run
end

function _resolve_run_output(
    theorem::String,
    run_id::String,
    output_dict::Dict{String, Any},
    defaults_outdir::String,
    defaults_name_prefix::Union{Nothing, String},
    cli_outdir_override::Union{Nothing, String},
    cli_name_prefix::Union{Nothing, String},
)::OutputOptions
    run_outdir = haskey(output_dict, "directory") ? _to_string(output_dict["directory"], "run output directory") : defaults_outdir
    if !isnothing(cli_outdir_override)
        run_outdir = cli_outdir_override
    end

    run_name = haskey(output_dict, "name") ? _to_string(output_dict["name"], "run output name") : ""
    if isempty(run_name)
        if !isnothing(cli_name_prefix)
            run_name = string(cli_name_prefix, "_", run_id)
        elseif !isnothing(defaults_name_prefix)
            run_name = string(defaults_name_prefix, "_", run_id)
        else
            run_name = default_run_name(theorem)
        end
    end

    return OutputOptions(run_outdir, run_name)
end

function _run_random_walk(params_dict::Dict{String, Any}, options::OutputOptions)
    initial = _to_int64(_get_with_aliases(params_dict, ["initial_level", "start_level"], "random_walk.params.initial_level"), "random_walk.params.initial_level")
    target = _to_int64(_get_with_aliases(params_dict, ["target_level", "goal_level"], "random_walk.params.target_level"), "random_walk.params.target_level")
    p_win = _to_float64(_get_with_aliases(params_dict, ["up_step_probability", "p_win"], "random_walk.params.up_step_probability"), "random_walk.params.up_step_probability")
    n_paths = _to_int64(_get_with_aliases(params_dict, ["number_of_simulations", "n_paths"], "random_walk.params.number_of_simulations"), "random_walk.params.number_of_simulations")
    max_steps = _to_int64(_get_with_aliases(params_dict, ["max_steps_per_simulation", "max_steps"], "random_walk.params.max_steps_per_simulation"), "random_walk.params.max_steps_per_simulation")
    seed = _to_int64(_get_with_aliases(params_dict, ["random_seed", "rng_seed", "seed"], "random_walk.params.random_seed"; required = false, default = SCENARIO_DEFAULT_SEED), "random_walk.params.random_seed")

    load_random_walk_module()
    mod = Base.invokelatest(getfield, Main, :RandomWalkBoundary)
    ctor = Base.invokelatest(getfield, mod, :RandomWalkParams)
    run_fn = Base.invokelatest(getfield, mod, :run_simulation)
    value = Base.invokelatest(ctor, initial, target, p_win, n_paths, max_steps, seed)
    return Base.invokelatest(run_fn, value; outdir = options.outdir, base_filename = options.base_filename)
end

function _run_viral_trend(params_dict::Dict{String, Any}, options::OutputOptions)
    beta = _to_float64(_get_with_aliases(params_dict, ["spread_rate", "beta"], "viral_trend.params.spread_rate"), "viral_trend.params.spread_rate")
    gamma = _to_float64(_get_with_aliases(params_dict, ["recovery_rate", "gamma"], "viral_trend.params.recovery_rate"), "viral_trend.params.recovery_rate")
    s0 = _to_float64(_get_with_aliases(params_dict, ["start_susceptible", "s0"], "viral_trend.params.start_susceptible"), "viral_trend.params.start_susceptible")
    i0 = _to_float64(_get_with_aliases(params_dict, ["start_infected", "i0"], "viral_trend.params.start_infected"), "viral_trend.params.start_infected")
    r0 = _to_float64(_get_with_aliases(params_dict, ["start_recovered", "r0"], "viral_trend.params.start_recovered"), "viral_trend.params.start_recovered")
    tmax = _to_float64(_get_with_aliases(params_dict, ["days_to_simulate", "tmax"], "viral_trend.params.days_to_simulate"), "viral_trend.params.days_to_simulate")
    dt = _to_float64(_get_with_aliases(params_dict, ["time_step_days", "dt"], "viral_trend.params.time_step_days"; required = false, default = 0.25), "viral_trend.params.time_step_days")

    load_viral_trend_module()
    mod = Base.invokelatest(getfield, Main, :ViralTrend)
    ctor = Base.invokelatest(getfield, mod, :SIRParams)
    run_fn = Base.invokelatest(getfield, mod, :run_prediction)
    value = Base.invokelatest(ctor, beta, gamma, s0, i0, r0, tmax, dt)
    return Base.invokelatest(run_fn, value; outdir = options.outdir, base_filename = options.base_filename)
end

function _run_wait_time(params_dict::Dict{String, Any}, options::OutputOptions)
    lambda = _to_float64(_get_with_aliases(params_dict, ["arrivals_per_time_unit", "arrival_rate", "lambda"], "wait_time.params.arrivals_per_time_unit"), "wait_time.params.arrivals_per_time_unit")
    mu = _to_float64(_get_with_aliases(params_dict, ["service_per_server_per_time_unit", "service_rate", "mu"], "wait_time.params.service_per_server_per_time_unit"), "wait_time.params.service_per_server_per_time_unit")
    servers = _to_int64(_get_with_aliases(params_dict, ["number_of_servers", "servers"], "wait_time.params.number_of_servers"; required = false, default = Int64(1)), "wait_time.params.number_of_servers")
    max_n = _to_int64(_get_with_aliases(params_dict, ["max_people_to_plot", "max_n"], "wait_time.params.max_people_to_plot"; required = false, default = Int64(25)), "wait_time.params.max_people_to_plot")

    load_wait_time_module()
    mod = Base.invokelatest(getfield, Main, :WaitTimeOracle)
    ctor = Base.invokelatest(getfield, mod, :QueueParams)
    run_fn = Base.invokelatest(getfield, mod, :run_oracle)
    value = Base.invokelatest(ctor, lambda, mu, servers, max_n)
    return Base.invokelatest(run_fn, value; outdir = options.outdir, base_filename = options.base_filename)
end

function _run_markov_chain(params_dict::Dict{String, Any}, options::OutputOptions)
    p01 = _to_float64(_get_with_aliases(params_dict, ["p01"], "markov_chain.params.p01"), "markov_chain.params.p01")
    p10 = _to_float64(_get_with_aliases(params_dict, ["p10"], "markov_chain.params.p10"), "markov_chain.params.p10")
    start_p1 = _to_float64(_get_with_aliases(params_dict, ["start_state1_probability", "start_p1"], "markov_chain.params.start_state1_probability"), "markov_chain.params.start_state1_probability")
    n_steps = _to_int64(_get_with_aliases(params_dict, ["number_of_steps", "n_steps"], "markov_chain.params.number_of_steps"), "markov_chain.params.number_of_steps")
    n_paths = _to_int64(_get_with_aliases(params_dict, ["number_of_paths", "n_paths"], "markov_chain.params.number_of_paths"), "markov_chain.params.number_of_paths")
    seed = _to_int64(_get_with_aliases(params_dict, ["random_seed", "rng_seed", "seed"], "markov_chain.params.random_seed"; required = false, default = SCENARIO_DEFAULT_SEED), "markov_chain.params.random_seed")

    load_markov_chain_module()
    mod = Base.invokelatest(getfield, Main, :MarkovChainOracle)
    ctor = Base.invokelatest(getfield, mod, :MarkovParams)
    run_fn = Base.invokelatest(getfield, mod, :run_oracle)
    value = Base.invokelatest(ctor, p01, p10, start_p1, n_steps, n_paths, seed)
    return Base.invokelatest(run_fn, value; outdir = options.outdir, base_filename = options.base_filename)
end

function _run_branching_process(params_dict::Dict{String, Any}, options::OutputOptions)
    offspring_mean = _to_float64(_get_with_aliases(params_dict, ["offspring_mean"], "branching_process.params.offspring_mean"), "branching_process.params.offspring_mean")
    start_population = _to_int64(_get_with_aliases(params_dict, ["start_population"], "branching_process.params.start_population"), "branching_process.params.start_population")
    n_generations = _to_int64(_get_with_aliases(params_dict, ["number_of_generations", "n_generations"], "branching_process.params.number_of_generations"), "branching_process.params.number_of_generations")
    n_lineages = _to_int64(_get_with_aliases(params_dict, ["number_of_lineages", "n_lineages"], "branching_process.params.number_of_lineages"), "branching_process.params.number_of_lineages")
    seed = _to_int64(_get_with_aliases(params_dict, ["random_seed", "rng_seed", "seed"], "branching_process.params.random_seed"; required = false, default = SCENARIO_DEFAULT_SEED), "branching_process.params.random_seed")

    load_branching_process_module()
    mod = Base.invokelatest(getfield, Main, :BranchingProcessOracle)
    ctor = Base.invokelatest(getfield, mod, :BranchingParams)
    run_fn = Base.invokelatest(getfield, mod, :run_oracle)
    value = Base.invokelatest(ctor, offspring_mean, start_population, n_generations, n_lineages, seed)
    return Base.invokelatest(run_fn, value; outdir = options.outdir, base_filename = options.base_filename)
end

function _run_bayesian_update(params_dict::Dict{String, Any}, options::OutputOptions)
    prior_alpha = _to_float64(_get_with_aliases(params_dict, ["prior_alpha"], "bayesian_update.params.prior_alpha"), "bayesian_update.params.prior_alpha")
    prior_beta = _to_float64(_get_with_aliases(params_dict, ["prior_beta"], "bayesian_update.params.prior_beta"), "bayesian_update.params.prior_beta")
    observed_successes = _to_int64(_get_with_aliases(params_dict, ["observed_successes"], "bayesian_update.params.observed_successes"), "bayesian_update.params.observed_successes")
    observed_failures = _to_int64(_get_with_aliases(params_dict, ["observed_failures"], "bayesian_update.params.observed_failures"), "bayesian_update.params.observed_failures")
    posterior_samples = _to_int64(_get_with_aliases(params_dict, ["posterior_samples"], "bayesian_update.params.posterior_samples"; required = false, default = Int64(20000)), "bayesian_update.params.posterior_samples")
    seed = _to_int64(_get_with_aliases(params_dict, ["random_seed", "rng_seed", "seed"], "bayesian_update.params.random_seed"; required = false, default = SCENARIO_DEFAULT_SEED), "bayesian_update.params.random_seed")

    load_bayesian_update_module()
    mod = Base.invokelatest(getfield, Main, :BayesianUpdateOracle)
    ctor = Base.invokelatest(getfield, mod, :BayesianParams)
    run_fn = Base.invokelatest(getfield, mod, :run_oracle)
    value = Base.invokelatest(ctor, prior_alpha, prior_beta, observed_successes, observed_failures, posterior_samples, seed)
    return Base.invokelatest(run_fn, value; outdir = options.outdir, base_filename = options.base_filename)
end

function _run_secretary_theorem(params_dict::Dict{String, Any}, options::OutputOptions)
    n_candidates = _to_int64(_get_with_aliases(params_dict, ["number_of_candidates", "n_candidates"], "secretary_theorem.params.number_of_candidates"), "secretary_theorem.params.number_of_candidates")
    n_trials = _to_int64(_get_with_aliases(params_dict, ["number_of_trials", "n_trials"], "secretary_theorem.params.number_of_trials"; required = false, default = Int64(30000)), "secretary_theorem.params.number_of_trials")
    seed = _to_int64(_get_with_aliases(params_dict, ["random_seed", "rng_seed", "seed"], "secretary_theorem.params.random_seed"; required = false, default = SCENARIO_DEFAULT_SEED), "secretary_theorem.params.random_seed")

    load_secretary_module()
    mod = Base.invokelatest(getfield, Main, :SecretaryOracle)
    ctor = Base.invokelatest(getfield, mod, :SecretaryParams)
    run_fn = Base.invokelatest(getfield, mod, :run_oracle)
    value = Base.invokelatest(ctor, n_candidates, n_trials, seed)
    return Base.invokelatest(run_fn, value; outdir = options.outdir, base_filename = options.base_filename)
end

function _dispatch_scenario_run(theorem::String, params_dict::Dict{String, Any}, options::OutputOptions)
    theorem == "random_walk" && return _run_random_walk(params_dict, options)
    theorem == "viral_trend" && return _run_viral_trend(params_dict, options)
    theorem == "wait_time" && return _run_wait_time(params_dict, options)
    theorem == "markov_chain" && return _run_markov_chain(params_dict, options)
    theorem == "branching_process" && return _run_branching_process(params_dict, options)
    theorem == "bayesian_update" && return _run_bayesian_update(params_dict, options)
    theorem == "secretary_theorem" && return _run_secretary_theorem(params_dict, options)
    _scenario_error("Unsupported theorem '$(theorem)'. Supported: $(join(SUPPORTED_SCENARIO_THEOREMS, ", ")).")
end

function _parse_scenario_command_args(args::Vector{String})::Tuple{String, Union{Nothing, String}, Union{Nothing, String}, Union{Nothing, Bool}, Set{String}, Union{Nothing, String}, Bool}
    length(args) >= 1 || _scenario_error("Usage: scenario <scenario_file.yaml> [--outdir <folder>] [--name <prefix>] [--continue-on-error] [--only-tag <tag>] [--tag-mode <any|all>] [--dry-run]")

    scenario_file = ""
    outdir_override::Union{Nothing, String} = nothing
    name_prefix::Union{Nothing, String} = nothing
    continue_on_error::Union{Nothing, Bool} = nothing
    only_tags = Set{String}()
    cli_tag_mode::Union{Nothing, String} = nothing
    cli_dry_run = false

    i = 1
    while i <= length(args)
        token = args[i]
        if token == "--outdir"
            i < length(args) || _scenario_error("Missing value for --outdir")
            outdir_override = args[i + 1]
            i += 2
        elseif token == "--name"
            i < length(args) || _scenario_error("Missing value for --name")
            name_prefix = args[i + 1]
            i += 2
        elseif token == "--continue-on-error"
            continue_on_error = true
            i += 1
        elseif token == "--only-tag"
            i < length(args) || _scenario_error("Missing value for --only-tag")
            push!(only_tags, lowercase(strip(args[i + 1])))
            i += 2
        elseif token == "--tag-mode"
            i < length(args) || _scenario_error("Missing value for --tag-mode")
            cli_tag_mode = _normalize_tag_mode(args[i + 1], "--tag-mode")
            i += 2
        elseif token == "--dry-run"
            cli_dry_run = true
            i += 1
        elseif startswith(token, "--")
            _scenario_error("Unknown scenario option: $(token)")
        elseif isempty(scenario_file)
            scenario_file = token
            i += 1
        else
            _scenario_error("Unexpected extra argument: $(token)")
        end
    end

    isempty(scenario_file) && _scenario_error("Scenario file path is required.")
    return scenario_file, outdir_override, name_prefix, continue_on_error, only_tags, cli_tag_mode, cli_dry_run
end

function run_scenario(args::Vector{String})::Nothing
    scenario_file, outdir_override, name_prefix, cli_continue_on_error, only_tags, cli_tag_mode, cli_dry_run = _parse_scenario_command_args(args)
    spec = _load_scenario_spec(scenario_file)
    defaults_outdir, defaults_name_prefix, defaults_continue_on_error, defaults_tag_mode, defaults_dry_run = _read_scenario_defaults(spec)

    continue_on_error = isnothing(cli_continue_on_error) ? defaults_continue_on_error : cli_continue_on_error
    tag_mode = isnothing(cli_tag_mode) ? defaults_tag_mode : cli_tag_mode
    dry_run = cli_dry_run || defaults_dry_run

    scenario_name = haskey(spec, "name") ? _to_string(spec["name"], "scenario.name") : splitext(basename(scenario_file))[1]
    runs_raw = _as_vector(spec["runs"], "scenario.runs")
    isempty(runs_raw) && _scenario_error("scenario.runs cannot be empty.")
    runs_with_templates = _resolve_runs_with_templates(spec, runs_raw)
    runs = _expand_runs(runs_with_templates)

    seen_ids = Set{String}()
    seen_outputs = Set{String}()

    scenario_outdir = isnothing(outdir_override) ? defaults_outdir : outdir_override
    mkpath(scenario_outdir)
    aggregate_summary_path = joinpath(scenario_outdir, string(scenario_name, "_scenario_summary.txt"))
    aggregate_csv_path = joinpath(scenario_outdir, string(scenario_name, "_scenario_results.csv"))

    statuses = Vector{Tuple{String, String, String, String, String}}()
    status_by_id = Dict{String, String}()
    vars_by_name = Dict{String, Any}()

    open(aggregate_csv_path, "w") do io
        println(io, "run_id,theorem,status,base_filename,error_message")
        for (idx, run_dict) in enumerate(runs)
            run_id = haskey(run_dict, "id") ? _to_string(run_dict["id"], "expanded run id") : string("run_", idx)
            isempty(run_id) && _scenario_error("expanded run id cannot be empty.")
            run_id in seen_ids && _scenario_error("Duplicate run id found: $(run_id)")
            push!(seen_ids, run_id)

            enabled = haskey(run_dict, "enabled") ? _to_bool(run_dict["enabled"], "scenario.runs[$(idx)].enabled") : true
            run_tags = haskey(run_dict, "tags") ? [lowercase(x) for x in _to_string_vector(run_dict["tags"], "scenario.runs[$(idx)].tags")] : String[]
            run_tag_set = Set(run_tags)

            if !enabled
                push!(statuses, (run_id, "unknown", "skipped", string("skipped_", run_id), "run disabled"))
                status_by_id[run_id] = "skipped"
                println(io, string(_csv_escape(run_id), ",unknown,skipped,", _csv_escape(string("skipped_", run_id)), ",", _csv_escape("run disabled")))
                continue
            end

            if !isempty(only_tags)
                matched = if tag_mode == "all"
                    all(tag -> tag in run_tag_set, only_tags)
                else
                    any(tag -> tag in run_tag_set, only_tags)
                end
                if !matched
                    push!(statuses, (run_id, "unknown", "skipped", string("skipped_", run_id), "tag filter mismatch"))
                    status_by_id[run_id] = "skipped"
                    println(io, string(_csv_escape(run_id), ",unknown,skipped,", _csv_escape(string("skipped_", run_id)), ",", _csv_escape("tag filter mismatch")))
                    continue
                end
            end

            theorem = "unknown"
            base_filename = ""
            try
                theorem = _normalize_theorem_name(_to_string(_get_with_aliases(run_dict, ["theorem"], "scenario.runs[$(idx)].theorem"), "scenario.runs[$(idx)].theorem"))
                theorem in SUPPORTED_SCENARIO_THEOREMS || _scenario_error("Unsupported theorem '$(theorem)' in run id '$(run_id)'.")

                params_dict = _as_dict(_get_with_aliases(run_dict, ["params"], "scenario.runs[$(idx)].params"), "scenario.runs[$(idx)].params")
                params_dict = Dict{String, Any}(params_dict)
                _run_microcode!(run_dict, "scenario.runs[$(idx)]", params_dict, vars_by_name)

                if !_should_run_when(run_dict, "scenario.runs[$(idx)]", status_by_id, vars_by_name, run_id)
                    push!(statuses, (run_id, theorem, "skipped", string("skipped_", run_id), "when condition is false"))
                    status_by_id[run_id] = "skipped"
                    println(io, string(_csv_escape(run_id), ",", _csv_escape(theorem), ",skipped,", _csv_escape(string("skipped_", run_id)), ",", _csv_escape("when condition is false")))
                    continue
                end

                _apply_let_assignments!(run_dict, params_dict, "scenario.runs[$(idx)]", status_by_id, vars_by_name, run_id)
                output_dict = haskey(run_dict, "output") ? _as_dict(run_dict["output"], "scenario.runs[$(idx)].output") : Dict{String, Any}()
                _validate_allowed_keys(output_dict, SCENARIO_ALLOWED_OUTPUT_KEYS, "scenario.runs[$(idx)].output")
                _validate_no_unknown_params(theorem, params_dict, "scenario.runs[$(idx)].params")

                options = _resolve_run_output(theorem, run_id, output_dict, defaults_outdir, defaults_name_prefix, outdir_override, name_prefix)
                base_filename = options.base_filename

                output_key = string(options.outdir, "|", options.base_filename)
                output_key in seen_outputs && _scenario_error("Duplicate output target detected for run id '$(run_id)': $(options.outdir)/$(options.base_filename)")
                push!(seen_outputs, output_key)

                if dry_run
                    push!(statuses, (run_id, theorem, "planned", options.base_filename, "dry-run"))
                    status_by_id[run_id] = "planned"
                    println(io, string(_csv_escape(run_id), ",", _csv_escape(theorem), ",planned,", _csv_escape(options.base_filename), ",", _csv_escape("dry-run")))
                    println("Scenario plan item: id=$(run_id), theorem=$(theorem), output=$(options.base_filename)")
                    continue
                end

                result = _dispatch_scenario_run(theorem, params_dict, options)
                append_run_history(theorem, options, result)
                push!(statuses, (run_id, theorem, "success", options.base_filename, ""))
                status_by_id[run_id] = "success"
                println(io, string(_csv_escape(run_id), ",", _csv_escape(theorem), ",success,", _csv_escape(options.base_filename), ","))
                println("Scenario run completed: id=$(run_id), theorem=$(theorem), output=$(options.base_filename)")
            catch err
                err_msg = string(err)
                failed_name = isempty(base_filename) ? string("failed_", run_id) : base_filename
                push!(statuses, (run_id, theorem, "failed", failed_name, err_msg))
                status_by_id[run_id] = "failed"
                println(io, string(_csv_escape(run_id), ",", _csv_escape(theorem), ",failed,", _csv_escape(failed_name), ",", _csv_escape(err_msg)))
                if continue_on_error
                    println("Scenario run failed: id=$(run_id), theorem=$(theorem), error=$(err_msg)")
                else
                    _scenario_error("Run '$(run_id)' failed: $(err_msg)")
                end
            end
        end
    end

    open(aggregate_summary_path, "w") do io
        println(io, "=== Scenario Execution Summary ===")
        println(io, "Scenario name: $(scenario_name)")
        println(io, "Scenario file: $(scenario_file)")
        println(io, "Total runs: $(length(statuses))")
        success_count = count(x -> x[3] == "success", statuses)
        failed_count = count(x -> x[3] == "failed", statuses)
        skipped_count = count(x -> x[3] == "skipped", statuses)
        planned_count = count(x -> x[3] == "planned", statuses)
        println(io, "Succeeded: $(success_count)")
        println(io, "Failed: $(failed_count)")
        println(io, "Skipped: $(skipped_count)")
        println(io, "Planned: $(planned_count)")
        println(io, "Continue on error: $(continue_on_error)")
        println(io, "Tag mode: $(tag_mode)")
        println(io, "Dry run: $(dry_run)")
        if !isempty(only_tags)
            println(io, "Tag filter: $(join(sort(collect(only_tags)), ","))")
        end
        println(io, "")
        println(io, "run_id,theorem,status,base_filename,error_message")
        for item in statuses
            println(io, string(item[1], ",", item[2], ",", item[3], ",", item[4], ",", item[5]))
        end
        println(io, "")
        println(io, "Detailed CSV: $(aggregate_csv_path)")
    end

    println("Scenario complete. Summary: $(aggregate_summary_path)")
    println("Scenario complete. Results CSV: $(aggregate_csv_path)")
    failures = count(x -> x[3] == "failed", statuses)
    if failures > 0
        _scenario_error("Scenario completed with $(failures) failed run(s). See $(aggregate_summary_path)")
    end
    return nothing
end
