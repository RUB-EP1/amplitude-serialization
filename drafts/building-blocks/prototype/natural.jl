# cspell:disable
# The same reactions, each in the formulation of its own field. No use of SpinAmplitudes here,
# and no Wigner D-functions except inside ThreeBodyDecays.
using PartialWaveFunctions: clebschgordan_doublearg as CG
import ThreeBodyDecays as DPD
bw(s, m, Γ) = 1/(m^2 - s - 1im*m*Γ)
"Spherical harmonic (Condon-Shortley phase) along the unit vector n"
function Ylm(l, m, n)
    m < 0 && return (-1)^m * conj(Ylm(l, -m, n))
    x, s = n[3], hypot(n[1], n[2]); φ = atan(n[2], n[1]); a = prod(1:2:2m-1; init = 1.0)*(-s)^m; b = x*(2m+1)*a
    P = l == m ? a : l == m+1 ? b : (for k in m+2:l; a, b = b, ((2k-1)*x*b - (k+m-1)*a)/(k-m); end; b)
    sqrt((2l+1)/4π*factorial(l-m)/factorial(l+m)) * P * cis(m*φ)
end
"""
Canonical (spin-orbit) partial waves with spherical harmonics: each subsystem is reached by a pure boost, spins are
quantized along the z axis of the overall rest frame. Returns Dict(M => Dict(final projections => amplitude)), doubled.
`node` = leaf => (two_j, p)  or  (two_J, 2l, 2s, child1, child2); momenta are given in the rest frame of the node.
"""
total(x) = length(x) == 2 ? x[2] : total(x[4]) + total(x[5])
shift(x, b) = length(x) == 2 ? (x[1], boost(x[2], -b)) : (x[1], x[2], x[3], shift(x[4], b), shift(x[5], b))
function canonical(x)
    length(x) == 2 && return Dict(m => Dict((m,) => 1.0+0im) for m in -x[1]:2:x[1])
    J, L, S, a, b = x; pa, pb = total(a), total(b); n = normalize(pa[2:4]); A, B = canonical(shift(a, beta(pa))), canonical(shift(b, beta(pb)))
    out = Dict(M => Dict{Any,ComplexF64}() for M in -J:2:J)
    for M in -J:2:J, (ma, fa) in A, (mb, fb) in B
        mL = M-ma-mb; (abs(mL) > L || abs(ma+mb) > S) && continue
        c = CG(a[1], ma, b[1], mb, S, ma+mb)*CG(L, mL, S, ma+mb, J, M)*sqrt(4π)*Ylm(L÷2, mL÷2, n); c == 0 && continue
        for (ka, va) in fa, (kb, vb) in fb; k = (ka..., kb...); out[M][k] = get(out[M], k, 0.0im) + c*va*vb; end
    end
    return out
end
"Components in the rest frame of P along explicitly given axes: z direction, y direction"
function along(ps, P, z, y); ez, ey = normalize(z), normalize(y); ex = cross(ey, ez); map(p -> (q = boost(p, -beta(P)); [q[1], dot(q[2:4], ex), dot(q[2:4], ey), dot(q[2:4], ez)]), ps); end
v3(p, P) = boost(p, -beta(P))[2:4]

# B → π⁻π⁺π⁻: Zemach. ρ: cosine between a pion of the ρ and the spectator in the ρ rest frame
function zemach(p1, p2, p3)
    sum(((p1, p3), (p3, p1))) do (a, c)
        R = a+p2; s = msq(R); cosθ = dot(normalize(v3(a, R)), normalize(v3(c, R))); bw(s, 0.775, 0.149)*sqrt(3)*cosθ + (0.5+0.8im)*bw(s, 0.98, 0.07)
    end |> abs2
end
# Λc → pπK: Dalitz-plot decomposition
function dalitz(p, π, K, m0)
    ms = DPD.ThreeBodyMasses(mp, mπ, mK; m0); tbs = DPD.ThreeBodySystem(ms, DPD.ThreeBodySpins(1, 0, 0; two_h0 = 1)); V(l, s) = DPD.Vertex(DPD.RecouplingLS((l, s)))
    c1 = DPD.DecayChain(; k = 2, two_j = 3, Xlineshape = s -> bw(s, 1.5195, 0.0156), HRk = V(2, 3), Hij = V(4, 1), tbs); c2 = DPD.DecayChain(; k = 1, two_j = 2, Xlineshape = s -> bw(s, 0.892, 0.051), HRk = V(0, 1), Hij = V(2, 0), tbs)
    DPD.unpolarized_intensity(DPD.ThreeBodyDecay(["a", "b"] .=> zip([1.0+0im, 0.4-0.7im], [c1, c2]); reference_k = 2), DPD.Invariants(msq(π+K), msq(K+p), msq(p+π)))
end
# πN → πN: spin-non-flip f(θ) and spin-flip g(θ) with partial waves f_{l±}
function fg(q, pA, P)
    x = dot(normalize(v3(q, P)), normalize(v3(pA, P))); S11, P33, D13 = 0.3+0.2im, 0.9+0.4im, -0.25+0.35im
    f = S11 + 2P33*x + 2D13*(3x^2-1)/2; g = P33 - D13*3x; abs2(f) + (1-x^2)*abs2(g)
end
# pp → (p1 K⁻)(p2 K⁺) in spin-orbit partial waves ³P₀, ³P₂ → ³P
function pp_partial_waves(p, pA, P)
    z = v3(pA, P); q = along(p, P, z, cross([0.3, 0.5, 0.7], z)); R = msq(p[1]+p[4])
    waves = [(c, canonical((J, 2, 2, (3, 4, 1, (1, q[1]), (0, q[4])), (1, 0, 1, (1, q[2]), (0, q[3])))), J) for (c, J) in ((1.0, 0), (0.6+0.5im, 4))]
    abs2(bw(R, 1.5195, 0.0156))*sum(abs2(sum(c*sqrt(3)*CG(1, ma, 1, mb, 2, ma+mb)*CG(2, 0, 2, ma+mb, J, ma+mb)*W[ma+mb][k] for (c, W, J) in waves if abs(ma+mb) <= J)) for ma in (-1, 1), mb in (-1, 1), k in keys(waves[2][2][0]))
end
# Bose-symmetrized 3π waves J^P(ρπ, L) in given axes
function psi(J, L, q)
    function wave(a, c)
        A = canonical((2J, 2L, 2, (2, 2, 0, (0, q[a]), (0, q[2])), (0, q[c])))
        Dict(M÷2 => bw(msq(q[a]+q[2]), 0.775, 0.149)*only(values(d)) for (M, d) in A)
    end
    x, y = wave(1, 3), wave(3, 1)
    Dict(M => x[M]+y[M] for M in keys(x))
end
"t' from the scattering angle in the center-of-mass frame"
function t_prime(p, pA, pB); P = pA+pB; a, x = v3(pA, P), v3(p, P); 2norm(a)*norm(x)*(1 - dot(a, x)/norm(a)/norm(x)); end
# π p → X p, COMPASS: GJ frame, reflectivity basis ψ^ε_M
function compass(p, pA, pB; bin = nothing)          # bin = (m, t') fixes the production part at the center of a bin
    X = sum(p); q = along(p, X, v3(pA, X), cross(v3(pB, X), v3(pA, X))); a1, a2 = psi(1, 0, q), psi(2, 2, q)
    m, tp = bin === nothing ? (sqrt(msq(X)), t_prime(X, pA, pB)) : bin
    refl(ψ, J, P, M, ε) = M == 0 ? (1-ε*P*(-1)^J)/2*ψ[0] : (ψ[M] - ε*P*(-1)^(J-M)*ψ[-M])/sqrt(2)
    f0, f1, A1, A2 = exp(-6tp), sqrt(tp)*exp(-4tp), bw(m^2, 1.30, 0.38), bw(m^2, 1.318, 0.107)
    plus = f0*A1*refl(a1, 1, +1, 0, +1) + (0.3-0.4im)*f1*A1*refl(a1, 1, +1, 1, +1) + (0.5+0.6im)*f1*A2*refl(a2, 2, +1, 1, +1)
    minus = (-0.6+0.2im)*f1*A1*refl(a1, 1, +1, 1, -1)
    abs2(plus) + abs2(minus) + 0.05
end
helicity_axes(X, pA, pB) = (z = -v3(pB+pA-X, X); (z, cross(v3(pA, X), z)))      # z opposite to the recoil, y normal to the production plane
# γ p → X p: Schilling decomposition W = W0 - P cos2Φ W1 - P sin2Φ W2
function schilling(p, pA, pB, Φ, P)
    X = sum(p); q = along(p, X, helicity_axes(X, pA, pB)...); a1, a2 = psi(1, 0, q), psi(2, 2, q); r = bw(msq(X), 1.318, 0.107)
    T = Dict(+1 => 0.8a1[1] + (0.1+0.3im)*a1[0] + r*((0.5+0.6im)*a2[1] + 0.4a2[2] - 0.2im*a2[0]), -1 => 0.8a1[-1] - (0.1+0.3im)*a1[0] + r*(-(0.5+0.6im)*a2[-1] + 0.4a2[-2] - 0.2im*a2[0]))
    W0 = sum(abs2(T[l]) for l in (1, -1))/2; W1 = sum(T[-l]*conj(T[l]) for l in (1, -1))/2; W2 = 1im*sum(l*T[-l]*conj(T[l]) for l in (1, -1))/2
    real(W0 - P*cos(2Φ)*W1 - P*sin(2Φ)*W2)
end
# γ p → η π⁰ p: reflectivity waves [l]^ε_m with Z = Y_lm e^{-iΦ}
function reflectivity_Z(η, π, pA, pB, Φ, P)
    X = η+π; n = normalize(along([η], X, helicity_axes(X, pA, pB)...)[1][2:4]); Z(l, m) = Ylm(l, m, n)*cis(-Φ)
    pos = ((1.0, 0, 0), (0.5+0.6im, 2, 1), (-0.3+0.5im, 2, 2)); neg = ((0.2-0.7im, 1, 1),); S(w, part) = abs2(sum(c*part(Z(l, m)) for (c, l, m) in w))
    (1-P)*(S(neg, real) + S(pos, imag)) + (1+P)*(S(pos, real) + S(neg, imag))
end
# Λ → pπ⁻: weak-decay asymmetry along the normal to the production plane
function asymmetry(p, π, pA, pB); C = pA+pB; L = p+π; n = normalize(cross(v3(pA, C), v3(L, C))); 1 + 0.75*0.3*dot(n, normalize(boost(boost(p, -beta(C)), -beta(boost(L, -beta(C))))[2:4])); end
# Ξb → Λc K π, Λc → p K π as one five-body decay in spin-orbit waves
function five_body(p)
    q = along(p, sum(p), [0.2, 0.4, 1.0], cross([1.0, 0.3, 0.1], [0.2, 0.4, 1.0])); L = (1, 2, 3, (3, 4, 1, (1, q[1]), (0, q[2])), (0, q[3]))
    A = canonical((1, 2, 3, (3, 4, 1, L, (0, q[4])), (0, q[5]))); abs2(bw(msq(p[1]+p[2]), 1.5195, 0.0156))*sum(abs2, v for d in values(A) for v in values(d))
end
