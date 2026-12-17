# cspell:disable
# Phase-space samples, validation points and checksums for the example models; make_models.py merges them into the files.
# julia --project=<CascadeDecays.jl>/docs sample.jl <output.json>
include("SpinAmplitudes.jl"); using .SpinAmplitudes, FourVectors, LinearAlgebra, Random, Printf
const rng = MersenneTwister(111); include("events.jl"); include("evaluate.jl")
"Flat n-body phase space with a weight: masses uniform, weight = product of (breakup momentum * mass range)"
function flat(P, ms)
    M = sqrt(msq(P)); k(a, b) = sqrt((M^2-(a+b)^2)*(M^2-(a-b)^2))/2M
    length(ms) == 2 && return (collect(split2(P, ms...)), k(ms...))
    lo, hi = sum(ms[1:end-1]), M-ms[end]; m = lo + (hi-lo)*rand(rng); Q, p = split2(P, m, ms[end]); q, w = flat(Q, ms[1:end-1])
    [q..., p], w*(hi-lo)*k(m, ms[end])
end
uni(a, b) = a + (b-a)*rand(rng)
decays(M, names, ms) = () -> ((p, w) = flat(at_rest(M), ms); (zip(names, p), (;), w))
cm(ma, mb, k) = [hypot(k, ma), 0, 0, k], [hypot(k, mb), 0, 0, -k]
formation(ma, mb, k, names, ms) = () -> ((A, B) = cm(ma, mb, k); (p, w) = flat(A+B, ms); (zip((names..., "pA"), (p..., A)), (;), w))
function production(mbeam, pb, mX, tp, mrec, names, ms; photon = false)
    () -> begin
        (_, A, B) = scatter_at(mbeam, mp, pb, 1.0, 0.1, mrec, (0.1, 0.1)); m = uni(mX...); X = sum(scatter_at(mbeam, mp, pb, m, uni(tp...), mrec, ms)[1])
        (p, w) = flat(X, ms); (zip((names..., "pA", "pB"), (p..., A, B)), photon ? (; Phi = uni(0, 2π)) : (;), w)
    end
end
three, pis = ("p1", "p2", "p3"), (mπ, mπ, mπ)
models = [
    "b2pipipi" => decays(5.28, three, pis), "lc2ppik" => decays(2.286, ("p_p", "p_pi", "p_K"), (mp, mπ, mK)), "pin2pin" => formation(mπ, mp, 0.5, ("q_pi", "q_N"), (mπ, mp)),
    "pp2ppkk" => formation(mp, mp, 1.5, ("p1", "p2", "p3", "p4"), (mp, mp, mK, mK)),
    "pip2x3pi_bin" => production(mπ, 190.0, (1.30, 1.32), (0.100, 0.113), mp, three, pis), "pip2x3pi_full" => production(mπ, 190.0, (0.5, 2.5), (0.1, 1.0), mp, three, pis),
    "gp2x3pi" => production(0.0, 8.5, (0.5, 2.0), (0.1, 0.5), mp, three, pis; photon = true), "gp2etapi" => production(0.0, 8.5, (0.7, 2.0), (0.1, 0.5), mp, ("p_eta", "p_pi"), (0.548, 0.135); photon = true),
    "pp2lambda" => production(mp, 400.0, (1.1157, 1.1157), (0.1, 1.0), 5.0, ("p_p", "p_pi"), (mp, mπ)), "xib2lckpi" => () -> begin
        (q, w) = flat(at_rest(5.797), (2.286, mK, mπ)); (p, v) = flat(q[1], (mp, mK, mπ)); (zip(("p1", "p2", "p3", "p4", "p5"), (p..., q[2], q[3])), (;), w*v) end]
out = Dict{String,Any}()
for (name, gen) in models
    m = load_model(joinpath(@__DIR__, "..", "examples", name*".json")); names = String[]; rows = Vector{Float64}[]; weights = Float64[]
    for _ in 1:20
        e, extra, w = gen(); ev = [(n, p) for (n, p) in e]
        names = [["$(n)_$c" for (n, _) in ev for c in ("E", "px", "py", "pz")]; String.(collect(keys(extra)))]
        push!(rows, round.([reduce(vcat, [p for (_, p) in ev]); collect(values(extra))]; digits = 10)); push!(weights, w)
    end
    weights = round.(weights ./ maximum(weights); digits = 10)
    I = [evaluate(m, "intensity", Dict(zip(names, r))) for r in rows]; N = sum(weights .* I)/sum(weights)
    out[name] = Dict("names" => names, "entries" => rows, "weights" => weights, "intensity" => I[1:2], "pdf" => I[1:2] ./ N)
    @printf("%-14s N = %.6g   sample mean of the pdf - 1 = %.1e   effective events %.1f of 20\n", name, N, sum(weights .* I ./ N)/sum(weights) - 1, sum(weights .* I)^2/sum((weights .* I).^2))
end
write(ARGS[1], JSON.json(out))
