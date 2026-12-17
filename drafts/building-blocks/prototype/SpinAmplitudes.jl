# cspell:disable
"""
The elementary building block T(p1,...,pn; λ1,...,λn,λ0; frame), built on CascadeDecays.jl.

Vectors are `[E, px, py, pz]`, all given in one common frame, whichever it is. Spins are doubled integers.
"""
module SpinAmplitudes

using CascadeDecays, FourVectors, HadronicLineshapes, LinearAlgebra
using CascadeDecays: wignerD_doublearg
using ThreeBodyDecays: RecouplingLS, NoRecoupling, ParityRecoupling

export SpinAmplitude, Axes, NoFrame, Beam, GottfriedJackson, Helicity, child_frame, rest_frame, msq
export RecouplingLS, NoRecoupling, ParityRecoupling

msq(p) = p[1]^2 - sum(abs2, p[2:4])

# ---------------------------------------------------------------- the four flavors of the frame
abstract type Frame end
"Unpolarized decay: no vectors. Only the equal-weight sum over λ0 is meaningful."
struct NoFrame <: Frame end
"A + B → X: z along the beam. Different λ0 must not interfere."
struct Beam <: Frame; beam::Vector{Float64}; end
"A + B → X + recoil: z along the beam, the target in the xz plane with px < 0."
struct GottfriedJackson <: Frame; beam::Vector{Float64}; target::Vector{Float64}; end
"X comes from `parent`: z opposite to the parent, `plane` in the xz plane with px of the given sign."
struct Helicity <: Frame; parent::Vector{Float64}; plane::Vector{Float64}; px::Int; end
Helicity(parent, plane) = Helicity(parent, plane, -1)

"z along `z`, y along the cross product of the two vectors `y`, one of which is z up to a sign; `nothing` leaves y free."
struct Axes <: Frame; z::Vector{Float64}; y::Union{Nothing,NTuple{2,Vector{Float64}}}; end

const ANY_Z, ANY_X = [1.0, 0.3, -0.5, 0.8], [1.0, 0.9, 0.2, 0.1]     # arbitrary directions: must drop out

"(vector along z, vector in the xz plane, sign of its px)"
directions(::NoFrame) = (ANY_Z, ANY_X, -1)
function directions(f::Axes)
    f.y === nothing && return (f.z, ANY_X, -1)
    a, b = f.y
    b == f.z && return (f.z, a, -1)        # y = w × z
    b == -f.z && return (f.z, a, +1)       # y = w × (-z)
    a == f.z && return (f.z, b, +1)        # y = z × w
    a == -f.z && return (f.z, b, -1)       # y = (-z) × w
    error("y must contain the vector of z")
end
directions(f::Beam) = (f.beam, ANY_X, -1)
directions(f::GottfriedJackson) = (f.beam, f.target, -1)
directions(f::Helicity) = (-f.parent, f.plane, f.px)

"Boost to the rest frame of P"
function to_rest(P)
    m = sqrt(msq(P)); energy(v) = (v[1]*P[1] - dot(v[2:4], P[2:4])) / m
    return energy, v -> v[2:4] .- P[2:4] .* ((v[1] + energy(v)) / (P[1] + m))
end
"The axes x, y, z as the columns of a matrix"
function axes_of(P, frame::Frame)
    _, space = to_rest(P); z, w, sign_px = directions(frame)
    unit(v, scale) = (n = norm(v); n > 1e-9scale || error("the axes are undefined for this momentum configuration"); v ./ n)
    ez = unit(space(z), abs(z[1]))
    ey = unit(-sign_px .* cross(unit(space(w), abs(w[1])), ez), 1.0)        # y = w × z for px(w) < 0
    return [cross(ey, ez) ey ez]
end
"Components of the momenta `ps` in the rest frame of `P`, along the axes of `frame`."
function rest_frame(ps, P, frame::Frame)
    energy, space = to_rest(P); R = axes_of(P, frame)
    return map(p -> [energy(p); R' * space(p)], ps)
end

# ---------------------------------------------------------------- the block
struct SpinAmplitude{C,T}
    chain::C
    task::T
    topology
    reference
    two_J::Int
end

"""
    SpinAmplitude(; two_J, two_js, topology, intermediate, vertices, reference = topology)

Everything that is fixed: spins, topology and one coupling per vertex. No masses, lineshapes or parameters.
"""
function SpinAmplitude(; two_J, two_js, topology, intermediate = (), vertices, reference = topology)
    one_ = ConstantLineshape(1.0 + 0im); top = DecayTopology(topology)
    chain = DecayChain(top, SystemSpins(two_js...; two_h0 = two_J);
        propagators = Tuple(n => Propagator(j, one_) for (n, j) in intermediate),
        vertices = Tuple(n => Vertex(h) for (n, h) in vertices))
    task = KinematicTask((top,); reference_topology = DecayTopology(reference),
        wigner_finals = Tuple(findall(>(0), collect(two_js))), initial_frame = CurrentFrame())
    return SpinAmplitude(chain, task, topology, reference, two_J)
end

"T(p; frame) returns the array over helicities [λ1, ..., λn, λ0], each running from -j to +j."
function (T::SpinAmplitude)(ps; frame::Frame = NoFrame())
    q = collect(rest_frame(ps, sum(ps), frame))
    # Particles on the z axis have no azimuth: use other axes and rotate λ0 exactly. For half-integer J the two ways
    # can differ by a sign, so the choice depends only on the momenta, and is the same for all blocks of a coherent sum.
    subsets = (filter(i -> isodd(c >> (i-1)), eachindex(q)) for c in 1:2^length(q)-2)
    on_axis(c) = (k = sum(q[c]); hypot(k[2], k[3]) < 1e-2norm(k[2:4]))
    if !(frame isa NoFrame) && any(on_axis, subsets)
        P = sum(ps); other = NoFrame(); R = axes_of(P, other)' * axes_of(P, frame)
        α, cosβ, γ = atan(R[2, 3], R[1, 3]), clamp(R[3, 3], -1, 1), atan(R[3, 2], -R[3, 1])
        A = T(ps; frame = other); m = -T.two_J:2:T.two_J; D = [wignerD_doublearg(T.two_J, a, b, α, cosβ, γ) for a in m, b in m]
        return reshape(reshape(A, :, length(m)) * D, size(A))                # T'(λ0') = Σ T(λ0) D(λ0, λ0')
    end
    point = KinematicPoint(T.task, Tuple(FourVector(k[2], k[3], k[4]; E = k[1]) for k in q))
    top = T.chain.topology
    A = length(ps) == 2 ?
        CascadeDecays._permute_external(CascadeDecays.line_amplitude_tensor(T.chain, kinematics_at(point, top)), CascadeDecays._external_axis_line_inds(top)) :
        amplitude(T.chain, point)
    return sqrt(T.two_J + 1) .* A
end

# ---------------------------------------------------------------- chaining
leaves(t) = t isa Integer ? (t,) : (leaves(t[1])..., leaves(t[2])...)

"""
    child_frame(frame, ps, topology, node)

Frame in which the subsystem `node` decays, when it is produced by a block with the given frame,
momenta and (reference) topology. This is the frame to pass to the next block.
"""
function child_frame(frame::Frame, ps, topology, node)
    z, here = directions(frame)[1], topology
    out = frame
    while here != node
        c = issubset(leaves(node), leaves(here[1])) ? 1 : 2
        P = sum(ps[i] for i in leaves(here))
        out = Helicity(P, z, c == 1 ? -1 : +1)
        z, here = -P, here[c]
    end
    return out
end

end
