module DataIngestor

using JSON3
using EzXML

include(joinpath(@__DIR__, "ReportWriter.jl"))

export IngestParams, run_handler, validate

struct IngestParams
    input_path::String
    format::String
end

function validate(params::IngestParams)::Nothing
    isfile(params.input_path) || throw(ArgumentError("Input file not found: $(params.input_path)"))
    lowercase(params.format) in ("auto", "json", "xml", "csv", "tsv", "txt") || throw(ArgumentError("Unsupported format. Use auto, json, xml, csv, tsv, or txt."))
    return nothing
end

function infer_format(path::String)::String
    ext = lowercase(splitext(path)[2])
    if ext == ".json"
        return "json"
    elseif ext == ".xml"
        return "xml"
    elseif ext == ".csv"
        return "csv"
    elseif ext == ".tsv"
        return "tsv"
    else
        return "txt"
    end
end

function _stringify(v)::String
    if v === nothing
        return ""
    end
    return string(v)
end

function _csv_escape(v::String)::String
    if occursin(',', v) || occursin('"', v) || occursin('\n', v)
        return "\"" * replace(v, "\"" => "\"\"") * "\""
    end
    return v
end

function _rows_from_json(path::String)::Tuple{Vector{String}, Vector{Dict{String,String}}}
    obj = JSON3.read(read(path, String))
    rows = Vector{Dict{String, String}}()

    if obj isa AbstractVector
        for item in obj
            if item isa AbstractDict
                row = Dict{String, String}()
                for (k, v) in pairs(item)
                    row[string(k)] = _stringify(v)
                end
                push!(rows, row)
            else
                push!(rows, Dict("value" => _stringify(item)))
            end
        end
    elseif obj isa AbstractDict
        row = Dict{String, String}()
        for (k, v) in pairs(obj)
            row[string(k)] = _stringify(v)
        end
        push!(rows, row)
    else
        push!(rows, Dict("value" => _stringify(obj)))
    end

    headers = sort!(collect(Set(vcat([collect(keys(r)) for r in rows]...))))
    return headers, rows
end

function _rows_from_xml(path::String)::Tuple{Vector{String}, Vector{Dict{String,String}}}
    doc = EzXML.readxml(path)
    root = EzXML.root(doc)
    rows = Vector{Dict{String, String}}()

    children = [n for n in EzXML.eachelement(root)]
    if isempty(children)
        push!(rows, Dict("value" => strip(EzXML.nodecontent(root))))
    else
        for child in children
            row = Dict{String, String}()
            has_sub_elements = false
            for sub in EzXML.eachelement(child)
                has_sub_elements = true
                row[string(EzXML.nodename(sub))] = strip(EzXML.nodecontent(sub))
            end
            if !has_sub_elements
                row[string(EzXML.nodename(child))] = strip(EzXML.nodecontent(child))
            end
            push!(rows, row)
        end
    end

    headers = sort!(collect(Set(vcat([collect(keys(r)) for r in rows]...))))
    return headers, rows
end

function _rows_from_delimited(path::String, delimiter::Char)::Tuple{Vector{String}, Vector{Dict{String,String}}}
    lines = readlines(path)
    isempty(lines) && return String[], Vector{Dict{String,String}}()

    headers = split(lines[1], delimiter)
    rows = Vector{Dict{String, String}}(undef, max(length(lines) - 1, 0))
    idx = 1
    for line in lines[2:end]
        parts = split(line, delimiter)
        row = Dict{String, String}()
        for i in eachindex(headers)
            row[strip(headers[i])] = i <= length(parts) ? strip(parts[i]) : ""
        end
        rows[idx] = row
        idx += 1
    end

    return headers, rows
end

function _rows_from_txt(path::String)::Tuple{Vector{String}, Vector{Dict{String,String}}}
    lines = readlines(path)
    rows = Vector{Dict{String, String}}(undef, length(lines))
    for i in eachindex(lines)
        rows[i] = Dict("line_number" => string(i), "text" => lines[i])
    end
    return ["line_number", "text"], rows
end

function _write_normalized_csv(path::String, headers::Vector{String}, rows::Vector{Dict{String,String}})::Nothing
    open(path, "w") do io
        println(io, join(headers, ","))
        for row in rows
            values = [_csv_escape(get(row, h, "")) for h in headers]
            println(io, join(values, ","))
        end
    end
end

function run_handler(
    params::IngestParams;
    outdir::String = "output",
    base_filename::String = "data_ingest",
    save_summary::Bool = true,
    save_data::Bool = true,
    save_report::Bool = true,
)
    validate(params)
    mkpath(outdir)

    detected_format = lowercase(params.format) == "auto" ? infer_format(params.input_path) : lowercase(params.format)

    headers = String[]
    rows = Vector{Dict{String, String}}()

    if detected_format == "json"
        headers, rows = _rows_from_json(params.input_path)
    elseif detected_format == "xml"
        headers, rows = _rows_from_xml(params.input_path)
    elseif detected_format == "csv"
        headers, rows = _rows_from_delimited(params.input_path, ',')
    elseif detected_format == "tsv"
        headers, rows = _rows_from_delimited(params.input_path, '\t')
    else
        headers, rows = _rows_from_txt(params.input_path)
    end

    n_rows = length(rows)
    n_cols = length(headers)

    data_path = joinpath(outdir, base_filename * "_normalized.csv")
    if save_data
        _write_normalized_csv(data_path, headers, rows)
    end

    summary_lines = [
        "=== Data Ingest Handler: Results ===",
        "Input file: $(params.input_path)",
        "Detected format: $(detected_format)",
        "Rows parsed: $(n_rows)",
        "Columns detected: $(n_cols)",
        "Normalized CSV: $(data_path)",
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

    report_path = joinpath(outdir, base_filename * "_report.html")
    if save_report
        ReportWriter.write_html_report(
            report_path,
            "Data Ingest Report",
            "Normalized structured data from external files",
            [
                ("Detected format", detected_format),
                ("Rows", string(n_rows)),
                ("Columns", string(n_cols)),
                ("Input file", params.input_path),
            ],
            [
                ("Summary text", summary_path),
                ("Normalized CSV", data_path),
            ],
            "",
        )
        println("Saved report file: $(report_path)")
    end

    return (
        rows = n_rows,
        columns = n_cols,
        png_path = "",
        svg_path = "",
        summary_path = summary_path,
        data_path = data_path,
        report_path = report_path,
    )
end

end