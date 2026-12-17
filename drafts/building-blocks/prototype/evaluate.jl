# cspell:disable
# Evaluates the JSON examples. Only `spin_amplitude` knows about spin; it calls the elementary function.
using JSON
two(s) = (r = split(s, "/"); length(r) == 2 ? parse(Int, r[1]) : 2parse(Int, r[1]))
tup(t) = t isa Integer ? Int(t) : Tuple(tup.(t))
number(x) = x isa AbstractDict ? complex(x["re"], x["im"]) : x

struct Model; functions::Dict{String,Any}; categories::Dict{String,Vector{String}}; compiled::Dict{String,Any}; end
load_model(file) = (m = JSON.parsefile(file); Model(Dict(f["name"] => f for f in m["functions"]), Dict(a["name"] => a["categories"] for d in get(m, "domains", []) for a in d["axes"] if haskey(a, "categories")), Dict()))

final(f) = sort(f["final"]; by = p -> p["index"])
function block(f)
    pos = Dict(p["index"] => k for (k, p) in enumerate(final(f))); at(t) = t isa Integer ? pos[t] : Tuple(at.(t))
    vertex(v) = v["type"] == "ls" ? RecouplingLS((two(v["l"]), two(v["s"]))) : v["type"] == "helicity" ? NoRecoupling(two.(v["helicities"])...) :
                ParityRecoupling(two.(v["helicities"])..., v["parity_factor"] == "+")
    SpinAmplitude(; two_J = two(f["total_spin"]), two_js = Tuple(two(p["spin"]) for p in final(f)), topology = at(f["topology"]), reference = at(get(f, "reference_topology", f["topology"])),
        intermediate = Tuple(at(i["node"]) => two(i["spin"]) for i in f["intermediate"]), vertices = Tuple(at(v["node"]) => vertex(v) for v in f["vertices"]))
end
"Axes from the indices of the particles; the default is z: 1, y: [2, 1]"
function frame(f, ev)
    all_ = vcat(f["final"], get(f, "initial", [])); allunique(p["index"] for p in all_) || error("indices must be unique"); v = Dict(p["index"] => ev(f["momenta"][p["index"]]) for p in all_)
    z, y = haskey(f, "frame") ? (f["frame"]["z"], get(f["frame"], "y", nothing)) : (1, length(f["final"]) == 2 ? nothing : [2, 1])
    Axes(sign(z)*v[abs(z)], y === nothing ? nothing : (v[y[1]], v[y[2]]))
end
names_in(e) = e isa Symbol ? [String(e)] : e isa Expr ? reduce(vcat, names_in.(e.args); init = String[]) : String[]

"Value of the function `name`; `variables` are real numbers, `index` assigns a category to each free discrete index."
function evaluate(m::Model, name, variables; index = Dict{String,String}())
    cache = Dict{String,Any}()
    ev(x, i = index) = x isa AbstractString ? (haskey(variables, x) ? variables[x] : fn(m.functions[x], i)) : number(x)
    function fn(f, i)
        t = f["type"]
        t == "four_vector" && return Float64[ev(c) for c in f["components"]]
        t == "mass_squared" && return msq(ev(f["vector"]))
        t == "product" && return prod(ev(x, i) for x in f["factors"])
        t == "sum" && return sum(ev(x, i) for x in f["summands"])
        t == "abs2" && return abs2(ev(f["argument"], i))
        t == "integral" && return sum(ev(f["integrand"], merge(i, Dict(zip(f["variables"], k)))) for k in Iterators.product((m.categories[x] for x in f["variables"])...))      # categorical variables only
        t == "categorical" && return ev(only(c["function"] for c in f["components"] if c["key"] == [i[x] for x in f["categorical_variable"]]), i)
        if t == "generic"      # only for the files of this draft: the expression is compiled as Julia code
            vars, g = get!(m.compiled, f["name"]) do
                e = Meta.parse(f["expression"]); v = unique(filter(n -> haskey(variables, n) || haskey(m.functions, n), names_in(e))); (v, eval(Expr(:->, Expr(:tuple, Symbol.(v)...), e)))
            end
            return Base.invokelatest(g, (ev(v, i) for v in vars)...)
        end
        t == "spin_amplitude" || error("unknown function type $t")
        A = get!(cache, f["name"]) do; T = get!(() -> block(f), m.compiled, f["name"]); Base.invokelatest(T, [ev(f["momenta"][p["index"]]) for p in final(f)]; frame = frame(f, ev)); end
        at(j, h) = h === nothing ? (two(j) == 0 ? 1 : error("a helicity index is missing in $(f["name"])")) : div(two(j) + two(h isa AbstractString ? i[h] : h["value"]), 2) + 1      # a named index, or a fixed value
        return A[(at(p["spin"], f["categorical_variable"][p["index"]+1]) for p in final(f))..., at(f["total_spin"], f["categorical_variable"][1])]
    end
    return fn(m.functions[name], index)
end
"Flat list of real variables p_E, p_px, p_py, p_pz from named four-vectors"
flatten(event; kw...) = merge(Dict("$(n)_$c" => p[k] for (n, p) in event for (k, c) in enumerate(("E", "px", "py", "pz"))), Dict(String(k) => v for (k, v) in kw))
