# cspell:disable
# The weighted 3-body sample against a direct integral over the Dalitz plot (flat in s12, s23).
ARGS_ = ["/dev/null"]; src = read(joinpath(@__DIR__, "sample.jl"), String); include_string(Main, split(src, "models = [")[1], joinpath(@__DIR__, "sample.jl"))
let M = 2.286, ms = (mp, mπ, mK), f = (s12, s23) -> abs2(1/(1.5195^2 - s12 - 1im*1.5195*0.1)) + s23^2
    gen = [flat(at_rest(M), ms) for _ in 1:400_000]; v = [f(msq(p[1]+p[2]), msq(p[2]+p[3])) for (p, _) in gen]; w = last.(gen)
    mean = sum(w .* v)/sum(w); err = sqrt(sum((w .* (v .- mean)).^2))/sum(w)
    λ(a, b, c) = a^2+b^2+c^2-2a*b-2b*c-2c*a; num = den = 0.0; m1, m2, m3 = ms; n = 2000; lo, hi = (m1+m2)^2, (M-m3)^2
    for i in 1:n; s = lo + (i-0.5)/n*(hi-lo); e2, e3 = (s-m1^2+m2^2)/2sqrt(s), (M^2-s-m3^2)/2sqrt(s); p2, p3 = sqrt(e2^2-m2^2), sqrt(e3^2-m3^2); a, b = (e2+e3)^2-(p2+p3)^2, (e2+e3)^2-(p2-p3)^2
        for j in 1:200; num += (b-a)*f(s, a+(j-0.5)/200*(b-a)); den += b-a; end; end
    @printf("sample %.5f +- %.5f   Dalitz integral %.5f   pull %.2f\n", mean, err, num/den, (mean-num/den)/err)
end
