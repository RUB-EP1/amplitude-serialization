# cspell:disable
"""Merges examples/*.json with the samples of sample.jl: python make_models.py <samples.json> <output folder>"""
import json, pathlib, sys
SRC = pathlib.Path(__file__).parent.parent / "examples"; samples = json.loads(pathlib.Path(sys.argv[1]).read_text()); OUT = pathlib.Path(sys.argv[2])
HEADER = "Simplified version of a real model, introduced to demonstrate the building blocks in docs/building-blocks.md. Couplings and lineshape parameters are illustrative, not fitted to data. Not for physics use."
ABOUT = {
    "b2pipipi": ("B- -> pi- pi+ pi-", "Interfering rho(770) and f0(980) in both pi+pi- pairs. Default axes."),
    "lc2ppik": ("Lambda_c+ -> p pi+ K-", "Unpolarized decay through Lambda(1520) and K*(892), two interfering topologies. Default axes."),
    "pin2pin": ("pi N -> pi N", "Partial waves S11, P33 and D13 at one energy, coherent sum over the total spin J. Axes: z along the beam."),
    "pp2ppkk": ("p p -> p p K+ K-", "Initial states 3P0 and 3P2, final state Lambda(1520) K+ p. The symmetry of identical protons is not imposed. Axes: z along the beam."),
    "pip2x3pi_bin": ("pi- p -> (pi- pi+ pi-) p", "Partial-wave analysis in one bin of m(3pi) and t': waves 1++0+, 1++1+, 1++1- (rho pi S), 2++1+ (rho pi D) and a flat wave, one complex number per wave. Reflectivity is built from +M and -M. Axes: Gottfried-Jackson frame."),
    "pip2x3pi_full": ("pi- p -> (pi- pi+ pi-) p", "The waves of pip2x3pi_bin with a1(1260) and a2(1320) lineshapes in m(3pi) and a t' dependence. Axes: Gottfried-Jackson frame."),
    "gp2x3pi": ("gamma p -> (pi+ pi- pi+) n", "Linearly polarized photon beam, J = 1 and J = 2 waves in rho pi. Phi is the angle between the polarization and the production plane. Axes: helicity frame."),
    "gp2etapi": ("gamma p -> (eta pi0) p", "Linearly polarized photon beam, waves S0+, D1+, D2+ and P1- in the reflectivity basis. Phi is the angle between the polarization and the production plane. Axes: helicity frame."),
    "pp2lambda": ("p p -> Lambda X, Lambda -> p pi-", "Lambda polarization along the normal to the production plane, production itself is not modelled. Axes: helicity frame."),
    "xib2lckpi": ("Xi_b- -> Lambda_c+ K- pi-, Lambda_c+ -> p K- pi+", "Two chained blocks with a sum over the Lambda_c helicity; Lambda(1520) in the Lambda_c decay. Axes: default, then the helicity frame of the Lambda_c."),
}
assert set(ABOUT) == set(samples) == {f.stem for f in SRC.glob("*.json")}
for name, (reaction, about) in ABOUT.items():
    m = json.loads((SRC / f"{name}.json").read_text()); s = samples[name]; points = [f"validation_point{i + 1}" for i in range(len(s["pdf"]))]
    model = {
        "metadata": {"description": f"{HEADER} Reaction: {reaction}. {about}"},
        "distributions": [{"name": "pdf", "type": "density_function_dist", "function": "intensity", "normalization": {"type": "explicit_sample", "data": "normalization_sample"}}],
        "functions": m["functions"], "domains": [d for d in m["domains"] if d["axes"]],
        "data": [{"name": "normalization_sample", "type": "unbinned", "axes": [{"name": n} for n in s["names"]], "entries": s["entries"], "weights": s["weights"]}],
        "parameter_points": [{"name": p, "parameters": [{"name": n, "value": v} for n, v in zip(s["names"], e)]} for p, e in zip(points, s["entries"])],
        "misc": {"amplitude_model_checksums": [{"function": "intensity", "point": p, "value": v} for p, v in zip(points, s["intensity"])] + [{"distribution": "pdf", "point": p, "value": v} for p, v in zip(points, s["pdf"])]},
    }
    if not model["domains"]: del model["domains"]
    (OUT / f"{name}.json").write_text(json.dumps(model, indent=2) + "\n")
