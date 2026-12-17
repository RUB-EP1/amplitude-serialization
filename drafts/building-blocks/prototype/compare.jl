# cspell:disable
# Each reaction twice: as HS3-style JSON built on the block, and in the formulation of its own field.
# julia --project=<CascadeDecays.jl>/docs compare.jl
include("SpinAmplitudes.jl"); using .SpinAmplitudes, FourVectors, LinearAlgebra, Random, Printf
const MODELS = joinpath(@__DIR__, "..", "..", "..", "models", "building-blocks")
const rng = MersenneTwister(2026); include("events.jl"); include("evaluate.jl"); include("natural.jl")
d3(x) = x[1]
ev3(m) = (g = lorentz(); g.(decay(at_rest(m), (mπ, mπ, mπ))))
in_lab(r) = (g = lorentz(); (g.(r[1]), g(r[2]), g(r[3])))
cm(ma, mb, k) = ([hypot(k, ma), 0, 0, k], [hypot(k, mb), 0, 0, -k]); P = 0.35
three = ("p1","p2","p3","pA","pB")
cases = [
  ("b2pipipi", "Zemach angular factors", () -> (p = ev3(5.28); (flatten(zip(("p1","p2","p3"), p)), zemach(p...)))),
  ("lc2ppik", "Dalitz-plot decomposition", () -> (p = lorentz().(decay(at_rest(2.286), (mp, mπ, mK))); (flatten(zip(("p_p","p_pi","p_K"), p)), dalitz(p..., 2.286)))),
  ("pin2pin", "f(θ), g(θ) with f_{l±}", () -> (a = cm(mπ, mp, 0.5); (q, A, _) = in_lab((decay(sum(a), (mπ, mp)), a...)); (flatten(zip(("q_pi","q_N","pA"), (q..., A))), fg(q[1], A, sum(q))))),
  ("pp2ppkk", "spin-orbit partial waves", () -> (a = cm(mp, mp, 1.5); (p, A, _) = in_lab((decay(sum(a), (mp, mp, mK, mK)), a...)); (flatten(zip(("p1","p2","p3","p4","pA"), (p..., A))), pp_partial_waves(p, A, sum(p))))),
  ("pip2x3pi_bin", "COMPASS in one (m, t') bin", () -> ((p, A, B) = in_lab(scatter_at(mπ, mp, 190.0, 1.30+0.02rand(rng), 0.100+0.013rand(rng), mp, (mπ, mπ, mπ))); (flatten(zip(three, (p..., A, B))), compass(p, A, B; bin = (1.31, 0.1065))))),
  ("pip2x3pi_full", "COMPASS, full m and t' dependence", () -> ((p, A, B) = in_lab(scatter_at(mπ, mp, 190.0, 0.8+1.4rand(rng), 0.1+0.9rand(rng), mp, (mπ, mπ, mπ))); (flatten(zip(three, (p..., A, B))), compass(p, A, B)))),
  ("gp2x3pi", "GlueX: Schilling W0, W1, W2", () -> ((p, A, B) = in_lab(scatter(0.0, mp, 8.5, 0.9+rand(rng), mp, (mπ, mπ, mπ))); Φ = 2π*rand(rng); (flatten(zip(("p1","p2","p3","pA","pB"), (p..., A, B)); Phi = Φ), schilling(p, A, B, Φ, P)))),
  ("gp2etapi", "GlueX: Re Z, Im Z of reflectivity waves", () -> ((p, A, B) = in_lab(scatter(0.0, mp, 8.5, 0.9+rand(rng), mp, (0.548, 0.135))); Φ = 2π*rand(rng); (flatten(zip(("p_eta","p_pi","pA","pB"), (p..., A, B)); Phi = Φ), reflectivity_Z(p..., A, B, Φ, P)))),
  ("pp2lambda", "1 + αP cosθ", () -> ((p, A, B) = in_lab(scatter(mp, mp, 400.0, 1.1157, 5.0, (mp, mπ))); (flatten(zip(("p_p","p_pi","pA","pB"), (p..., A, B))), asymmetry(p..., A, B)))),
  ("xib2lckpi", "one five-body spin-orbit decay", () -> (q = decay(at_rest(5.797), (2.286, mK, mπ)); p = lorentz().([decay(q[1], (mp, mK, mπ))..., q[2], q[3]]); (flatten(zip(("p1","p2","p3","p4","p5"), p)), five_body(p))))]
@printf("%-14s %-42s %10s %12s %10s\n", "example", "compared with", "ratio", "spread", "max/min I")
for (name, what, gen) in cases
    m = load_model(joinpath(MODELS, name*".json")); r = Float64[]; I = Float64[]
    for _ in 1:100; v, n = gen(); x = evaluate(m, "intensity", v); push!(r, x/n); push!(I, x); end
    @printf("%-14s %-42s %10.5f %12.1e %10.1f\n", name, what, r[1], maximum(abs.(r ./ r[1] .- 1)), maximum(I)/minimum(I))
end

# COMPASS: the binned and the full amplitude on the same events
let b = load_model(joinpath(MODELS, "pip2x3pi_bin.json")), f = load_model(joinpath(MODELS, "pip2x3pi_full.json"))
    dev(m, t, n) = [(e = in_lab(scatter_at(mπ, mp, 190.0, m(), t(), mp, (mπ, mπ, mπ))); v = flatten(zip(three, (e[1]..., e[2], e[3]))); evaluate(b, "intensity", v)/evaluate(f, "intensity", v) - 1) for _ in 1:n]
    @printf("\nbinned/full - 1 at the center of the bin: %.1e\n", maximum(abs, dev(() -> 1.31, () -> 0.1065, 50)))
    d = sort(abs.(dev(() -> 1.30+0.02rand(rng), () -> 0.100+0.013rand(rng), 400))); @printf("inside the bin 1.30-1.32 GeV, t' 0.100-0.113 GeV^2: median %.1f%%, 95%% of events below %.1f%%\n", 100d[200], 100d[380])
    tp = [(x = 10.0^(-4rand(rng)); e = in_lab(scatter_at(mπ, mp, 190.0, 1.3, x, mp, (mπ, mπ, mπ))); evaluate(f, "t_prime", flatten(zip(three, (e[1]..., e[2], e[3]))))/x - 1) for _ in 1:50]; @printf("t' recovered from the four-vectors: %.1e\n", maximum(abs, tp))
end
