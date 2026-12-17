# cspell:disable
# Recalculates the checksums of the model files.
# julia --project=<CascadeDecays.jl>/docs verify.jl
include("SpinAmplitudes.jl"); using .SpinAmplitudes, FourVectors, LinearAlgebra, Printf
include("evaluate.jl")
const W = joinpath(@__DIR__, "..", "..", "..", "models", "building-blocks")
for file in filter(endswith(".json"), readdir(W; join = true))
    j = JSON.parsefile(file); haskey(j, "domains") || (j["domains"] = [])
    tmp = tempname(); write(tmp, JSON.json(j)); m = load_model(tmp)
    s = only(d for d in j["data"] if d["name"] == j["distributions"][1]["normalization"]["data"]); names = [a["name"] for a in s["axes"]]
    N = sum(w*evaluate(m, j["distributions"][1]["function"], Dict(zip(names, e))) for (w, e) in zip(s["weights"], s["entries"]))/sum(s["weights"])
    pts = Dict(p["name"] => Dict(String(q["name"]) => q["value"] for q in p["parameters"]) for p in j["parameter_points"])
    d = [abs((v = evaluate(m, "intensity", pts[c["point"]]); haskey(c, "distribution") ? v/N : v)/c["value"] - 1) for c in j["misc"]["amplitude_model_checksums"]]
    defined = Set(f["name"] for f in j["functions"]); @printf("%-20s %d checksums, max deviation %.1e, %d functions, unique names %s\n", basename(file), length(d), maximum(d), length(j["functions"]), length(defined) == length(j["functions"]))
end
