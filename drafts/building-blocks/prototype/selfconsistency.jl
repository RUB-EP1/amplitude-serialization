# cspell:disable
# Every case is built from the one elementary function and compared with a second, different construction.
# julia --project=<CascadeDecays.jl>/docs selfconsistency.jl
include("SpinAmplitudes.jl"); using .SpinAmplitudes
using .SpinAmplitudes: leaves
using CascadeDecays, FourVectors, HadronicLineshapes, LinearAlgebra, Random, Printf
using PartialWaveFunctions: wignerD_doublearg
const rng = MersenneTwister(2026)  # few trees on purpose: each new tree shape is compiled anew
include("events.jl")
relerr(a, b) = norm(a - b) / norm(b)
report(s, d) = @printf("%-74s %.1e\n", s, d)
worst(f, n = 100) = maximum(f() for _ in 1:n)
contract(A, B) = (n = size(A, 1); s = size(B); sum(reshape(selectdim(B, ndims(B), l), prod(s[1:end-1])) * transpose(vec(selectdim(A, 1, l))) for l in 1:n))
onlyvec(A) = reshape(A, :, size(A, ndims(A)))        # (all final helicities, λ0)

println("1. none: Λc → pπK, blocks with lineshapes outside vs a native CascadeDecays model")
let mΛ = 2.286, ms = (mp, mπ, mK), t1 = ((3, 1), 2), t2 = ((2, 3), 1)
    L, K = BreitWigner(1.5195, 0.0156), BreitWigner(0.892, 0.051); c = (1.0+0im, 0.4-0.7im)
    v1 = (t1 => RecouplingLS((2, 3)), (3, 1) => RecouplingLS((4, 1))); v2 = (t2 => RecouplingLS((0, 1)), (2, 3) => RecouplingLS((2, 0)))
    T1 = SpinAmplitude(; two_J = 1, two_js = (1, 0, 0), topology = t1, intermediate = ((3, 1) => 3,), vertices = v1)
    T2 = SpinAmplitude(; two_J = 1, two_js = (1, 0, 0), topology = t2, intermediate = ((2, 3) => 2,), vertices = v2, reference = t1)
    s = SystemSpins(1, 0, 0; two_h0 = 1); native(t, n, j, X, v) = DecayChain(DecayTopology(t), s; propagators = (n => Propagator(j, X),), vertices = map(p -> p[1] => Vertex(p[2]), v))
    model = CascadeDecay((native(t1, (3, 1), 3, L, v1), native(t2, (2, 3), 2, K, v2)), DecayTopology(t1); couplings = c)
    task = KinematicTask((DecayTopology(t1), DecayTopology(t2)); reference_topology = DecayTopology(t1), wigner_finals = (1,))
    report("   unpolarized intensity", worst() do
        p = lorentz().(decay(at_rest(mΛ), ms))
        I = sum(abs2, c[1]*L(msq(p[3]+p[1])) .* T1(p) .+ c[2]*K(msq(p[2]+p[3])) .* T2(p))
        relerr(2 * unpolarized_intensity(model, KinematicPoint(task, Tuple(fv.(p)))), I)      # 2 = 2J+1, the normalization of the block
    end)
end

println("2. chaining: random decay trees with random spins, cut at every intermediate particle")
function random_tree(ls); length(ls) == 1 && return ls[1]; k = rand(rng, 1:length(ls)-1); (random_tree(ls[1:k]), random_tree(ls[k+1:end])); end
nodes(t) = t isa Integer ? () : (t, nodes(t[1])..., nodes(t[2])...)
function random_decay(n)
    t = random_tree(shuffle(rng, 1:n)); j = Dict{Any,Int}(i => rand(rng, (0, 0, 1, 2)) for i in 1:n)
    for x in reverse(sort(collect(nodes(t)), by = y -> -length(leaves(y)))); j[x] = rand(rng, isodd(j[x[1]] + j[x[2]]) ? (1, 3) : (0, 2)); end
    ls = Dict(x => (s = rand(rng, abs(j[x[1]]-j[x[2]]):2:j[x[1]]+j[x[2]]); l = rand(rng, abs(j[x]-s):2:j[x]+s); (l, s)) for x in nodes(t))
    t, j, ls
end
sub(t, f) = t isa Integer ? f(t) : (sub(t[1], f), sub(t[2], f))
"Block for the subtree `t`, with the subsystem `cut` (if any) treated as one particle; also returns its particle list."
function tree_block(t, j, ls; cut = nothing)
    parts = Any[]; collapse(x) = x == cut ? (push!(parts, cut); length(parts)) : x isa Integer ? (push!(parts, x); length(parts)) : (collapse(x[1]), collapse(x[2]))
    inner = [x for x in nodes(t) if cut === nothing || !(issubset(leaves(x), leaves(cut)))]
    top = collapse(t); rel(x) = x isa Integer || x == cut ? findfirst(==(x), parts) : (rel(x[1]), rel(x[2]))
    SpinAmplitude(; two_J = j[t], two_js = Tuple(j[x] for x in parts), topology = top, intermediate = Tuple(rel(x) => j[x] for x in inner if x != t),
        vertices = Tuple(rel(x) => RecouplingLS(ls[x]) for x in inner)), parts
end
mom(p, x) = sum(p[i] for i in leaves(x))
let cuts = 0, bodies = Dict{Int,Float64}()
    for (n, trees) in ((3, 4), (4, 6), (5, 4)), _ in 1:trees
        t, j, ls = random_decay(n); full, pf = tree_block(t, j, ls)
        for frame in (f -> NoFrame(), P -> Beam(vcat(1.0, randn(rng, 3)/4)), P -> GottfriedJackson(vcat(1.0, randn(rng, 3)/4), vcat(1.0, randn(rng, 3)/4)))
            ms = [0.1 + 0.4rand(rng) for _ in 1:n]; p = lorentz().(decay(at_rest(sum(ms) + 1.5), ms)); F = frame(sum(p))
            A = full([p[x] for x in pf]; frame = F); norm(A) < 1e-8 && continue
            for cut in nodes(t)[2:end]
                outer, po = tree_block(t, j, ls; cut); inner, pi_ = tree_block(cut, j, ls)
                qo = [mom(p, x) for x in po]; k = findfirst(==(cut), po)
                Ao = outer(qo; frame = F); Ai = inner([p[x] for x in pi_]; frame = child_frame(F, p, t, cut))
                # order of final helicities in the product: (before cut, inner, after cut, λ0)
                R = zeros(ComplexF64, size(A))
                for I in CartesianIndices(A), l in 1:size(Ai, ndims(Ai))
                    a, b, c = Tuple(I)[1:k-1], Tuple(I)[k:k+length(pi_)-1], Tuple(I)[k+length(pi_):end]; R[I] += Ao[a..., l, c...] * Ai[b..., l]
                end
                bodies[n] = max(get(bodies, n, 0.0), relerr(R, A)); cuts += 1
            end
        end
    end
    for n in 3:5; report("   $n final-state particles", bodies[n]); end
    println("   $cuts cuts compared, every helicity component")
end

println("3. chaining with interference on both sides: Ξb → Λc K π, Λc → p K π, two topologies each")
let tΛ = (((1, 2), 3), (1, (2, 3))), w = (1.0+0im, 0.6-0.9im), x = (0.8+0.1im, -0.3+1.1im)
    o(C) = ((((C, 4), 5), (C, 4), 3, (2, 3), (4, 1)), ((C, (4, 5)), (4, 5), 2, (0, 1), (2, 0)))
    i(t) = t == tΛ[1] ? ((1, 2), 3, (2, 3), (4, 1)) : ((2, 3), 2, (2, 1), (2, 0))
    outer = [SpinAmplitude(; two_J = 1, two_js = (1, 0, 0), topology = t, intermediate = (n => jn,), vertices = (t => RecouplingLS(a), n => RecouplingLS(b)), reference = ((1, 2), 3)) for (t, n, jn, a, b) in
        ((((1, 2), 3), (1, 2), 3, (2, 3), (4, 1)), ((1, (2, 3)), (2, 3), 2, (0, 1), (2, 0)))]
    inner = [SpinAmplitude(; two_J = 1, two_js = (1, 0, 0), topology = t, intermediate = (i(t)[1] => i(t)[2],), vertices = (t => RecouplingLS(i(t)[3]), i(t)[1] => RecouplingLS(i(t)[4])), reference = tΛ[1]) for t in tΛ]
    ref = ((tΛ[1], 4), 5)
    full = [SpinAmplitude(; two_J = 1, two_js = (1, 0, 0, 0, 0), topology = o(t)[a][1], intermediate = (o(t)[a][2] => o(t)[a][3], t => 1, i(t)[1] => i(t)[2]), reference = ref,
        vertices = (o(t)[a][1] => RecouplingLS(o(t)[a][4]), o(t)[a][2] => RecouplingLS(o(t)[a][5]), t => RecouplingLS(i(t)[3]), i(t)[1] => RecouplingLS(i(t)[4]))) for a in 1:2, t in tΛ]
    report("   two blocks vs four interfering five-body blocks", worst() do
        q = decay(at_rest(5.797), (2.286, mK, mπ)); p = lorentz().([decay(q[1], (mp, mK, mπ))..., q[2], q[3]]); Λ = p[1]+p[2]+p[3]
        Ao = sum(w .* [T([Λ, p[4], p[5]]) for T in outer]); Ai = sum(x .* [T(p[1:3]; frame = child_frame(NoFrame(), p, ref, tΛ[1])) for T in inner])
        relerr([sum(Ao[l, 1, 1, m]*Ai[a, 1, 1, l] for l in 1:2) for a in 1:2, m in 1:2], onlyvec(sum(w[a]*x[b] .* full[a, b](p) for a in 1:2, b in 1:2)))
    end)
end

println("4. beam: A + B → X")
let t = ((1, 2), 3), T = SpinAmplitude(; two_J = 3, two_js = (1, 0, 0), topology = t, intermediate = ((1, 2) => 3,), vertices = (t => RecouplingLS((2, 3)), (1, 2) => RecouplingLS((2, 1))))
    ev() = (b = lorentz(); pA = b([hypot(1.5, mp), 0, 0, 1.5]); pB = b([hypot(1.5, mp), 0, 0, -1.5]); (b.(decay([2hypot(1.5, mp), 0, 0, 0.0], (mp, mK, mK))), pA, pB))
    report("   |T| per λ0 does not depend on the free choice of the x axis", worst() do
        p, pA, pB = ev(); A = onlyvec(T(p; frame = Beam(pA))); B = onlyvec(T(p; frame = GottfriedJackson(pA, vcat(1.0, randn(rng, 3)))))
        relerr([norm(A[:, m]) for m in 1:4], [norm(B[:, m]) for m in 1:4])
    end)
    report("   beam B instead of beam A: λ0 → -λ0", worst() do
        p, pA, pB = ev(); A = onlyvec(T(p; frame = Beam(pA))); B = onlyvec(T(p; frame = Beam(pB)))
        relerr([norm(A[:, m]) for m in 1:4], [norm(B[:, m]) for m in 4:-1:1])
    end)
end

println("5. Gottfried-Jackson and helicity: A + B → X + recoil, X(J=2) → 3 spinless")
let t = ((1, 2), 3), T = SpinAmplitude(; two_J = 4, two_js = (0, 0, 0), topology = t, intermediate = ((1, 2) => 2,), vertices = (t => RecouplingLS((4, 2)), (1, 2) => RecouplingLS((2, 0))))
    report("   the two frames differ by the rotation d^J", worst() do
        p, pA, pB = scatter(mπ, mp, 190.0, 1.0+rand(rng), mp, (mπ, mπ, mπ)); g = lorentz(); p, pA, pB = g.(p), g(pA), g(pB)
        G = vec(T(p; frame = GottfriedJackson(pA, pB))); H = vec(T(p; frame = Helicity(pA+pB, pA)))
        z = rest_frame([pA], sum(p), Helicity(pA+pB, pA))[1]; c = z[4]/norm(z[2:4])        # beam direction in the helicity frame, px < 0
        D = [wignerD_doublearg(4, a, b, 0.0, c, 0.0) for a in -4:2:4, b in -4:2:4]; min(relerr(D*G, H), relerr(transpose(D)*G, H))
    end)
end
println("   production itself as a block: A + B → (J=3/2) → X(J=1) + recoil(1/2), X → 3 spinless")
for (name, t) in (("X is child 1 of A+B", (((1, 2), 3), 4)), ("X is child 2 of A+B", (4, ((1, 2), 3))))
    X = ((1, 2), 3); c1 = t[2] == 4; v = (X => RecouplingLS((0, 2)), (1, 2) => RecouplingLS((2, 0)))
    full = SpinAmplitude(; two_J = 3, two_js = (0, 0, 0, 1), topology = t, intermediate = (X => 2, (1, 2) => 2), vertices = (t => RecouplingLS((2, 1)), v...))
    prod_ = SpinAmplitude(; two_J = 3, two_js = c1 ? (2, 1) : (1, 2), topology = (1, 2), vertices = ((1, 2) => RecouplingLS((2, 1)),))
    TX = SpinAmplitude(; two_J = 2, two_js = (0, 0, 0), topology = X, intermediate = ((1, 2) => 2,), vertices = v)
    report("   $name", worst() do
        pA, pB = [hypot(3.0, mπ), 0, 0, 3.0], [hypot(3.0, mp), 0, 0, -3.0]; q, r = split2(pA+pB, 1.3, mp); g = lorentz()
        p = g.([decay(q, (mπ, mπ, mπ))..., r]); pA, pB = g(pA), g(pB); Xp = p[1]+p[2]+p[3]
        P = prod_(c1 ? [Xp, p[4]] : [p[4], Xp]; frame = Beam(pA)); D = vec.(eachslice(TX(p[1:3]; frame = Helicity(pA+pB, pA, c1 ? -1 : +1)), dims = 4))
        relerr([sum((c1 ? P[l, s, m] : P[s, l, m]) * D[l][1] for l in 1:3) for s in 1:2, m in 1:4], onlyvec(full(p; frame = Beam(pA))))
    end)
end
