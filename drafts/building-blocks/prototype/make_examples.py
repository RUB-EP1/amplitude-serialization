# cspell:disable
# editorconfig-checker-disable
"""Writes examples/*.json. Run: python make_examples.py"""
import copy, json, pathlib, re
OUT = pathlib.Path(__file__).parent.parent / "examples"
half, three, five = ["-1/2", "+1/2"], ["-1", "0", "+1"], ["-2", "-1", "0", "+1", "+2"]
C = lambda re, im: {"re": re, "im": im}
vec = lambda n: {"name": n, "type": "four_vector", "components": [f"{n}_{c}" for c in ("E", "px", "py", "pz")]}
prod = lambda n, *f: {"name": n, "type": "product", "factors": list(f)}
summ = lambda n, *f: {"name": n, "type": "sum", "summands": list(f)}
over = lambda n, f, *i: {"name": n, "type": "integral", "integrand": f, "variables": list(i), "domain": "indices"}
ab = lambda n, f: {"name": n, "type": "abs2", "argument": f}
m2 = lambda n, x: {"name": n, "type": "mass_squared", "vector": x}
gen = lambda n, e: {"name": n, "type": "generic", "expression": e}
bw = lambda n, x, m, g: gen(n, f"1/({m}^2 - {x} - 1im*{m}*{g})")
cat = lambda n, v, comp: {"name": n, "type": "categorical", "categorical_variable": v, "components": [{"key": k, "function": f} for k, f in comp]}
ls = lambda node, l, s: {"node": node, "type": "ls", "l": l, "s": s}
hel = lambda node, *h: {"node": node, "type": "helicity", "helicities": list(h)}
def T(name, momenta, frame, spin, finals, h0, hf, topology, inter, vertices, ref=None):
    """`momenta` are given in the order used in `topology`; particles p1, p2, ... keep their own number as index"""
    order = sorted(momenta) if all(re.fullmatch(r"p\d", m) for m in momenta) else momenta
    number = [order.index(m) + 1 for m in momenta]; at = lambda t: number[t - 1] if isinstance(t, int) else [at(x) for x in t]
    final = sorted(({"index": i, "name": m, "spin": s} for i, m, s in zip(number, momenta, finals)), key=lambda p: p["index"])
    initial, z, y = frame or ((), None, None); n = len(momenta)
    d = {"name": name, "type": "spin_amplitude", "momenta": list(order) + list(initial), "categorical_variable": [h0] + [h for _, h in sorted(zip(number, hf), key=lambda x: x[0])]}
    if frame: d["initial"] = [{"index": n + 1 + k, "name": m} for k, m in enumerate(initial)]
    d["final"] = final
    if frame: d["frame"] = {"z": z * (n + 1)} | ({"y": [n + k for k in y]} if y else {})
    d["total_spin"] = spin
    d["topology"] = at(topology)
    if ref: d["reference_topology"] = at(ref)
    return d | {"intermediate": [{"node": at(n), "spin": j} for n, j in inter], "vertices": [v | {"node": at(v["node"])} for v in vertices]}
# particle names and the spins of the initial particles; keys are the names of the four-vectors
def particles(**k): return {v: (x if isinstance(x, tuple) else (x, None)) for v, x in k.items()}
PARTICLES = {
    "b2pipipi.json": particles(p1="pi-", p2="pi+", p3="pi-"), "lc2ppik.json": particles(p_p="p", p_pi="pi+", p_K="K-"),
    "pin2pin.json": particles(q_pi="pi", q_N="N", pA=("pi", "0")), "pp2ppkk.json": particles(p1="p", p2="p", p3="K+", p4="K-", pA=("p", "1/2")),
    "pip2x3pi_full.json": (x := particles(p1="pi-", p2="pi+", p3="pi-", pA=("pi-", "0"), pB=("p", "1/2"))), "pip2x3pi_bin.json": x,
    "gp2x3pi.json": particles(p1="pi+", p2="pi-", p3="pi+", p_total="gamma p", pA=("gamma", "1")), "gp2etapi.json": particles(p_eta="eta", p_pi="pi0", p_total="gamma p", pA=("gamma", "1")),
    "pp2lambda.json": particles(p_p="p", p_pi="pi-", p_total="p p", pA=("p", "1/2")),
    "xib2lckpi.json": particles(p_Lc="Lambda_c+", p1="p", p2="K-", p3="pi+", p4="K-", p5="pi-", p_LcK="Lambda_c+ K-", p_Xib=("Xi_b-", "1/2"))}
def dump(name, vectors, indices, functions, variables=()):
    functions = copy.deepcopy(functions)
    for f in functions:
        if f["type"] == "spin_amplitude":
            if "fix" in f: f["categorical_variable"][0] = {"value": f.pop("fix")}
            for p in f["final"] + f.get("initial", []):
                if "spin" in p: p["name"] = PARTICLES[name][p["name"]][0]
                else:
                    p["name"], s = PARTICLES[name][p["name"]]
                    if s: p["spin"] = s
    axes = [{"name": n, "categories": c} for n, c in indices]
    m = {"domains": [{"name": "indices", "type": "product_domain", "axes": axes}], "functions": [vec(v) for v in vectors] + functions}
    (OUT / name).write_text(json.dumps(m, indent=2) + "\n")
# frames: (vectors, sign of z along the first of them, y = cross product of these two); None is the default z: 1, y: [2, 1]
none = None; GJ = (("pA", "pB"), 1, (2, 1))
HX = (("p_total", "pA"), -1, (1, 2)); s2 = 2**-0.5

# B -> pi- pi+ pi-
f = []
for a, c in ((1, 3), (3, 1)):
    mom, top = [f"p{a}", "p2", f"p{c}"], [[1, 2], 3]
    f += [summ(f"p{a}2", f"p{a}", "p2"), m2(f"s{a}2", f"p{a}2"), bw(f"rho{a}", f"s{a}2", 0.775, 0.149), bw(f"f0{a}", f"s{a}2", 0.98, 0.07),
          T(f"T_rho{a}", mom, none, "0", ["0"]*3, None, [None]*3, top, [([1, 2], "1")], [ls(top, "1", "1"), ls([1, 2], "1", "0")]),
          T(f"T_f0{a}", mom, none, "0", ["0"]*3, None, [None]*3, top, [([1, 2], "0")], [ls(top, "0", "0"), ls([1, 2], "0", "0")]),
          prod(f"term_rho{a}", f"rho{a}", f"T_rho{a}"), prod(f"term_f0{a}", C(0.5, 0.8), f"f0{a}", f"T_f0{a}")]
dump("b2pipipi.json", ["p1", "p2", "p3"], [], f + [summ("A", "term_rho1", "term_f01", "term_rho3", "term_f03"), ab("intensity", "A")])

# Lc -> p pi K
mom, ref = ["p_p", "p_pi", "p_K"], [[3, 1], 2]
dump("lc2ppik.json", mom, [("lambda_Lc", half), ("lambda_p", half)], [
    summ("p_pK", "p_p", "p_K"), summ("p_Kpi", "p_K", "p_pi"), m2("s_pK", "p_pK"), m2("s_Kpi", "p_Kpi"), bw("BW_L1520", "s_pK", 1.5195, 0.0156), bw("BW_Kstar", "s_Kpi", 0.892, 0.051),
    T("T_L1520", mom, none, "1/2", ["1/2", "0", "0"], "lambda_Lc", ["lambda_p", None, None], ref, [([3, 1], "3/2")], [ls(ref, "1", "3/2"), ls([3, 1], "2", "1/2")]),
    T("T_Kstar", mom, none, "1/2", ["1/2", "0", "0"], "lambda_Lc", ["lambda_p", None, None], [[2, 3], 1], [([2, 3], "1")], [ls([[2, 3], 1], "0", "1/2"), ls([2, 3], "1", "0")], ref),
    prod("term_L1520", "BW_L1520", "T_L1520"), prod("term_Kstar", C(0.4, -0.7), "BW_Kstar", "T_Kstar"),
    summ("A", "term_L1520", "term_Kstar"), ab("A2", "A"), over("intensity", "A2", "lambda_Lc", "lambda_p")])

# pi N -> pi N through S11, P33, D13
beam = (("pA",), 1, None); f = []; terms = []
cg = {"S11": 1.0, "P33": 2**.5, "D13": 2**.5}  # sqrt(2l+1) <l 0; 1/2 M | J M> = 1, sqrt(2), -+ sqrt(2)
w = {"S11": ("1/2", "0", C(0.3, 0.2)), "P33": ("3/2", "1", C(0.9, 0.4)), "D13": ("3/2", "2", C(-0.25, 0.35))}
for n, (J, l, c) in w.items():
    hel_ = half if J == "1/2" else ["-3/2", "-1/2", "+1/2", "+3/2"]
    f += [T(f"T_{n}", ["q_pi", "q_N"], beam, J, ["0", "1/2"], f"M_{n}", [None, "lambda_out"], [1, 2], [], [ls([1, 2], l, "1/2")]),
          cat(f"in_{n}", ["m_in", f"M_{n}"], [([a, b], (cg[n] * (-1 if n == "D13" and a == "+1/2" else 1)) if a == b else 0) for a in half for b in hel_]),
          prod(f"p_{n}", f"in_{n}", f"T_{n}"), over(f"s_{n}", f"p_{n}", f"M_{n}"), prod(f"w_{n}", c, f"s_{n}")]; terms.append(f"w_{n}")
dump("pin2pin.json", ["q_pi", "q_N", "pA"], [("m_in", half), ("lambda_out", half)] + [(f"M_{n}", half if w[n][0] == "1/2" else ["-3/2", "-1/2", "+1/2", "+3/2"]) for n in w],
     f + [summ("A", *terms), ab("A2", "A"), over("intensity", "A2", "m_in", "lambda_out")])

# p p -> J -> (p1 K-)(p2 K+), J = 0, 2 from 3P0, 3P2
mom, top = ["p1", "p2", "p3", "p4"], [[1, 4], [2, 3]]
TJ = lambda n, J, h: T(n, mom, beam, J, ["1/2", "1/2", "0", "0"], h, ["lambda_1", "lambda_2", None, None], top, [([1, 4], "3/2"), ([2, 3], "1/2")], [ls(top, "1", "1"), ls([1, 4], "2", "1/2"), ls([2, 3], "0", "1/2")])
M = {("+1/2", "+1/2"): "0", ("-1/2", "-1/2"): "0", ("+1/2", "-1/2"): "+1", ("-1/2", "+1/2"): "-1"}
v0 = {("+1/2", "+1/2"): -s2, ("-1/2", "-1/2"): s2}; v2 = {("+1/2", "+1/2"): 1.0, ("-1/2", "-1/2"): -1.0, ("+1/2", "-1/2"): -1.5**.5, ("-1/2", "+1/2"): 1.5**.5}
dump("pp2ppkk.json", mom + ["pA"], [("lambda_a", half), ("lambda_b", half), ("lambda_1", half), ("lambda_2", half), ("M2", five)], [
    TJ("T_J0", "0", None), TJ("T_J2", "2", "M2"), summ("p_pK", "p1", "p4"), m2("s_pK", "p_pK"), bw("BW_L1520", "s_pK", 1.5195, 0.0156),
    cat("in_J0", ["lambda_a", "lambda_b"], [([a, b], v0.get((a, b), 0)) for a in half for b in half]),
    cat("in_J2", ["lambda_a", "lambda_b", "M2"], [([a, b, q], v2[(a, b)] if M[(a, b)] == q else 0) for a in half for b in half for q in five]),
    prod("wave_J0", "in_J0", "T_J0"), prod("term_J2", "in_J2", "T_J2"), over("sum_J2", "term_J2", "M2"), prod("wave_J2", C(0.6, 0.5), "sum_J2"),
    summ("waves", "wave_J0", "wave_J2"), prod("A", "BW_L1520", "waves"), ab("A2", "A"), over("intensity", "A2", "lambda_a", "lambda_b", "lambda_1", "lambda_2")])

# pi p -> X p, X -> 3 pi (COMPASS): a1 waves 1++0+, 1++1+, 1++1- (rho pi S), a2 wave 2++1+ (rho pi D), flat wave
def three_pi(n, J, h, l, mom, frame): return T(n, mom, frame, J, ["0"]*3, h, [None]*3, [[1, 2], 3], [([1, 2], "1")], [ls([[1, 2], 3], l, "1"), ls([1, 2], "1", "0")])
def symmetrized(frame):
    f = [summ("X", "p1", "p2", "p3"), m2("s_X", "X")]
    for a, c in ((1, 3), (3, 1)):
        m = [f"p{a}", "p2", f"p{c}"]
        f += [summ(f"p{a}2", f"p{a}", "p2"), m2(f"s{a}2", f"p{a}2"), bw(f"rho{a}", f"s{a}2", 0.775, 0.149), three_pi(f"T_a1_{a}", "1", "M1", "0", m, frame), three_pi(f"T_a2_{a}", "2", "M2", "2", m, frame),
              prod(f"a1_{a}", f"rho{a}", f"T_a1_{a}"), prod(f"a2_{a}", f"rho{a}", f"T_a2_{a}")]
    return f + [summ("a1", "a1_1", "a1_3"), summ("a2", "a2_1", "a2_3")]
sym = lambda n, wave, M, sign: [f for a in (1, 3) for f in (          # [T(+M) + sign T(-M)] / sqrt(2), or T(0)
    [three_pi(f"T_{n}_{a}", *wave, [f"p{a}", "p2", f"p{4-a}"], GJ) | {"fix": "0"}, prod(f"{n}_{a}", f"rho{a}", f"T_{n}_{a}")] if M == 0 else
    [three_pi(f"T_{n}_{a}_{x}", *wave, [f"p{a}", "p2", f"p{4-a}"], GJ) | {"fix": v} for x, v in (("plusM", f"+{M}"), ("minusM", f"-{M}"))] +
    [prod(f"{n}_{a}_plusM", s2, f"rho{a}", f"T_{n}_{a}_plusM"), prod(f"{n}_{a}_minusM", sign*s2, f"rho{a}", f"T_{n}_{a}_minusM"), summ(f"{n}_{a}", f"{n}_{a}_plusM", f"{n}_{a}_minusM")])] + [summ(f"psi_{n}", f"{n}_1", f"{n}_3")]
t_prime = [prod("minus_X", -1, "X"), summ("q", "pA", "minus_X"), m2("t", "q"), summ("p_total", "pA", "pB"), summ("recoil", "p_total", "minus_X"), m2("s", "p_total"), m2("m2_A", "pA"), m2("m2_B", "pB"), m2("m2_R", "recoil"),
    gen("E_A", "(s + m2_A - m2_B)/(2*sqrt(s))"), gen("E_X", "(s + s_X - m2_R)/(2*sqrt(s))"), gen("t_forward", "m2_A + s_X - 2*(E_A*E_X - sqrt(E_A^2 - m2_A)*sqrt(E_X^2 - s_X))"), gen("t_prime", "t_forward - t")]
kin = [x for x in symmetrized(GJ) if x["type"] in ("mass_squared", "generic") or x["name"] == "X" or x["name"] in ("p12", "p32")]
# sign of the -M term: -eps P (-1)^(J-M)
psi_waves = sym("1pp0p", ("1", None, "0"), 0, 1) + sym("1pp1p", ("1", None, "0"), 1, -1) + sym("2pp1p", ("2", None, "2"), 1, 1) + sym("1pp1m", ("1", None, "0"), 1, 1)
intensity = [summ("A_plus", "wave_1pp0p", "wave_1pp1p", "wave_2pp1p"), ab("I_plus", "A_plus"), ab("I_minus", "wave_1pp1m"), summ("intensity", "I_plus", "I_minus", 0.05)]
def dump_bins(name, m, t, f):
    dump(name, ["p1", "p2", "p3", "pA", "pB"], [], kin + t_prime + [gen("m_3pi", "sqrt(s_X)")] + psi_waves + f + intensity)
    x = json.loads((OUT / name).read_text()); x["domains"] = [{"name": "selection", "type": "product_domain", "axes": [{"name": "m_3pi", "min": m[0], "max": m[1]}, {"name": "t_prime", "min": t[0], "max": t[1]}]}]
    (OUT / name).write_text(json.dumps(x, indent=2) + "\n")
# full amplitude: coupling * t' dependence * 3pi lineshape * psi
w3 = {"1pp0p": (1.0, "ff_0", "X_a1"), "1pp1p": (C(0.3, -0.4), "ff_1", "X_a1"), "2pp1p": (C(0.5, 0.6), "ff_1", "X_a2"), "1pp1m": (C(-0.6, 0.2), "ff_1", "X_a1")}
dump_bins("pip2x3pi_full.json", (0.5, 2.5), (0.1, 1.0), [bw("X_a1", "s_X", 1.30, 0.38), bw("X_a2", "s_X", 1.318, 0.107), gen("ff_0", "exp(-6.0*t_prime)"), gen("ff_1", "sqrt(t_prime)*exp(-4.0*t_prime)")] +
    [prod(f"wave_{n}", *c, f"psi_{n}") for n, c in w3.items()])
# one bin: every coupling * t' dependence * lineshape is one complex number, here its value at the center of the bin
from math import exp, sqrt
m0, t0 = 1.31, 0.1065; val = {"ff_0": exp(-6*t0), "ff_1": sqrt(t0)*exp(-4*t0), "X_a1": 1/(1.30**2 - m0**2 - 1j*1.30*0.38), "X_a2": 1/(1.318**2 - m0**2 - 1j*1.318*0.107)}
cz = lambda z: complex(z["re"], z["im"]) if isinstance(z, dict) else complex(z)
number = {n: cz(c)*val[f]*val[x] for n, (c, f, x) in w3.items()}
dump_bins("pip2x3pi_bin.json", (1.30, 1.32), (0.100, 0.113), [prod(f"wave_{n}", C(z.real, z.imag), f"psi_{n}") for n, z in number.items()])

# linearly polarized photons: the two pure polarization states r, with weights (1 +- P)/2
P = 0.35; g = ["+1", "-1"]; a, b = ((1 + P) / 4)**.5, ((1 - P) / 4)**.5
photon = [gen("cosPhi", "cos(Phi)"), gen("sinPhi", "sin(Phi)"), prod("i_sin", C(0, 1), "sinPhi"), prod("minus_i_sin", C(0, -1), "sinPhi"), summ("e_plus", "cosPhi", "i_sin"), summ("e_minus", "cosPhi", "minus_i_sin"),
          prod("par_p", -a, "e_minus"), prod("par_m", a, "e_plus"), prod("perp_p", C(0, b), "e_minus"), prod("perp_m", C(0, b), "e_plus"),
          cat("photon", ["r", "lambda_g"], [(["par", "+1"], "par_p"), (["par", "-1"], "par_m"), (["perp", "+1"], "perp_p"), (["perp", "-1"], "perp_m")])]
# gamma p -> X p, X -> 3 pi (GlueX)
V1 = {("+1", "+1"): 0.8, ("-1", "-1"): 0.8, ("+1", "0"): C(0.1, 0.3), ("-1", "0"): C(-0.1, -0.3)}
V2 = {("+1", "+1"): C(0.5, 0.6), ("-1", "-1"): C(-0.5, -0.6), ("+1", "+2"): 0.4, ("-1", "-2"): 0.4, ("+1", "0"): C(0, -0.2), ("-1", "0"): C(0, -0.2)}
V = lambda n, v, cats, val: cat(n, ["lambda_g", v], [([x, m], val.get((x, m), 0)) for x in g for m in cats])
dump("gp2x3pi.json", ["p1", "p2", "p3", "pA", "pB"], [("r", ["par", "perp"]), ("lambda_g", g), ("M1", three), ("M2", five)], [summ("p_total", "pA", "pB")] + symmetrized(HX) + photon + [
    bw("BW_a2", "s_X", 1.318, 0.107), V("V1", "M1", three, V1), V("V2", "M2", five, V2), prod("u1", "V1", "a1"), prod("u2", "BW_a2", "V2", "a2"), over("w1", "u1", "M1"), over("w2", "u2", "M2"),
    summ("w", "w1", "w2"), prod("pw", "photon", "w"), over("A", "pw", "lambda_g"), ab("A2", "A"), over("intensity", "A2", "r")])
# gamma p -> eta pi0 p (GlueX), reflectivity waves S0+, D1+, D2+, P1-. By parity, the two nucleon helicity
# configurations lambda_N have the relative sign e; without summing over them, e = + and e = - would interfere.
W = {("0", 0, 1): 1.0, ("2", 1, 1): C(0.5, 0.6), ("2", 2, 1): C(-0.3, 0.5), ("1", 1, -1): C(0.2, -0.7)}
cx = lambda z: z if isinstance(z, float) else complex(z["re"], z["im"])
sg = lambda m: f"{m:+d}" if m else "0"; cats = {"0": ["0"], "1": three, "2": five}; f = []
for l in "012":
    val = {(n, x, m): 0j for n in half for x in g for m in cats[l]}
    for (ll, m, e), z in W.items():   # T(+1, m) = [l]^e_m,  T(-1, -m) = -e (-1)^m [l]^e_m
        if ll == l:
            for n, parity in (("+1/2", 1), ("-1/2", e)): val[(n, "+1", sg(m))] += parity * cx(z); val[(n, "-1", sg(-m))] += -parity * e * (-1)**m * cx(z)
    h = f"M_{l}"; f += [T(f"T_{l}", ["p_eta", "p_pi"], HX, l, ["0", "0"], h, [None, None], [1, 2], [], [ls([1, 2], l, "0")]),
          cat(f"V_{l}", ["lambda_N", "lambda_g", h], [(list(k), C(z.real, z.imag)) for k, z in val.items()]), prod(f"u_{l}", f"V_{l}", f"T_{l}"), over(f"w_{l}", f"u_{l}", h)]
dump("gp2etapi.json", ["p_eta", "p_pi", "pA", "pB"], [("r", ["par", "perp"]), ("lambda_N", half), ("lambda_g", g)] + [(f"M_{l}", cats[l]) for l in "012"], [summ("p_total", "pA", "pB")] + photon + f + [
    summ("w", "w_0", "w_1", "w_2"), prod("pw", "photon", "w"), over("A", "pw", "lambda_g"), ab("A2", "A"), over("intensity", "A2", "r", "lambda_N")])

# p p' -> Lambda X, Lambda -> p pi, polarization 0.3 along the normal, alpha = 0.75
u, d = (1.3 / 4)**.5, (0.7 / 4)**.5
dump("pp2lambda.json", ["p_p", "p_pi", "pA", "pB"], [("lambda_L", half), ("lambda_p", half), ("r", ["up", "down"])], [summ("p_total", "pA", "pB")] + [
    T(f"T_{n}", ["p_p", "p_pi"], HX, "1/2", ["1/2", "0"], "lambda_L", ["lambda_p", None], [1, 2], [], [hel([1, 2], h, "0")]) for n, h in (("plus", "1/2"), ("minus", "-1/2"))] + [
    cat("polarization", ["r", "lambda_L"], [(["up", "+1/2"], u), (["up", "-1/2"], C(0, u)), (["down", "+1/2"], d), (["down", "-1/2"], C(0, -d))]),
    prod("H_plus", 0.875**.5, "T_plus"), prod("H_minus", 0.125**.5, "T_minus"), summ("decay", "H_plus", "H_minus"), prod("summand", "polarization", "decay"),
    over("A", "summand", "lambda_L"), ab("A2", "A"), over("intensity", "A2", "r", "lambda_p")])

# Xib -> Lc K pi, Lc -> p K pi
top = [[1, 2], 3]; v = [ls(top, "1", "3/2"), ls([1, 2], "2", "1/2")]
dump("xib2lckpi.json", ["p1", "p2", "p3", "p4", "p5"], [("lambda_Xib", half), ("lambda_Lc", half), ("lambda_p", half)], [
    summ("p_Lc", "p1", "p2", "p3"), summ("p_LcK", "p_Lc", "p4"), summ("p_Xib", "p_LcK", "p5"), summ("p_pK", "p1", "p2"), m2("s_pK", "p_pK"), bw("BW_L1520", "s_pK", 1.5195, 0.0156),
    T("T_Xib", ["p_Lc", "p4", "p5"], none, "1/2", ["1/2", "0", "0"], "lambda_Xib", ["lambda_Lc", None, None], top, [([1, 2], "3/2")], v),
    T("T_Lc", ["p1", "p2", "p3"], (("p_LcK", "p_Xib"), -1, (2, 1)), "1/2", ["1/2", "0", "0"], "lambda_Lc", ["lambda_p", None, None], top, [([1, 2], "3/2")], v),
    prod("summand", "T_Xib", "BW_L1520", "T_Lc"), over("A", "summand", "lambda_Lc"), ab("A2", "A"), over("intensity", "A2", "lambda_Xib", "lambda_p")])
