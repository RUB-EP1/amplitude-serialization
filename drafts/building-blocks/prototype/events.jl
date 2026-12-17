# cspell:disable
# Random events. Expects `rng`. Vectors are [E, px, py, pz].
const mp, mK, mπ = 0.938, 0.494, 0.140
fv(p) = FourVector(p[2], p[3], p[4]; E = p[1])
at_rest(m) = [m, 0.0, 0.0, 0.0]
beta(P) = P[2:4] ./ P[1]
boost(p, b) = (b2 = dot(b, b); b2 == 0 ? float.(p) : (γ = 1/sqrt(1-b2); bp = dot(b, p[2:4]); vcat(γ*(p[1]+bp), p[2:4] .+ ((γ-1)/b2*bp + γ*p[1]) .* b)))
"P → a + b, isotropic in the rest frame of P"
function split2(P, a, b)
    M = sqrt(msq(P)); k = sqrt((M^2-(a+b)^2)*(M^2-(a-b)^2))/2M; n = k*normalize(randn(rng, 3))
    boost(vcat(sqrt(a^2+k^2), n), beta(P)), boost(vcat(sqrt(b^2+k^2), -n), beta(P))
end
"Sequential random decay; not weighted to flat phase space."
function decay(P, ms)
    length(ms) == 2 && return collect(split2(P, ms...))
    lo = sum(ms[1:end-1]); m = lo + (0.05+0.9rand(rng))*(sqrt(msq(P))-ms[end]-lo); Q, p = split2(P, m, ms[end]); [decay(Q, ms[1:end-1])..., p]
end
"Random rotation and boost"
function lorentz()
    b = 0.7rand(rng)*normalize(randn(rng, 3)); O = Matrix(qr(randn(rng, 3, 3)).Q); det(O) < 0 && (O[:, 1] .*= -1)
    p -> boost(vcat(p[1], O*p[2:4]), b)
end
"Beam on a fixed target, A + B → X + recoil, with pT of X between 0.2 and 0.6 GeV; returns (decay products of X, pA, pB)"
function scatter(mbeam, mtarget, pb, mX, mrec, ms)
    pA = [hypot(pb, mbeam), 0, 0, pb]; pB = at_rest(mtarget); S = pA + pB
    M = sqrt(msq(S)); k = sqrt((M^2-(mX+mrec)^2)*(M^2-(mX-mrec)^2))/2M; pT = 0.2+0.4rand(rng); φ = 2π*rand(rng)
    X = boost([hypot(k, mX), pT*cos(φ), pT*sin(φ), sqrt(k^2-pT^2)], beta(S)); (decay(X, ms), pA, pB)
end
"As `scatter`, with given mass and t' of X"
function scatter_at(mbeam, mtarget, pb, mX, tp, mrec, ms)
    pA = [hypot(pb, mbeam), 0, 0, pb]; pB = at_rest(mtarget); S = pA + pB; M = sqrt(msq(S))
    k = sqrt((M^2-(mX+mrec)^2)*(M^2-(mX-mrec)^2))/2M; a = sqrt((M^2-(mbeam+mtarget)^2)*(M^2-(mbeam-mtarget)^2))/2M; c = 1 - tp/(2a*k); φ = 2π*rand(rng)
    X = boost([hypot(k, mX), k*sqrt(1-c^2)*cos(φ), k*sqrt(1-c^2)*sin(φ), k*c], beta(S)); (decay(X, ms), pA, pB)
end
