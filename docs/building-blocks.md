# Building blocks for amplitudes

:::{.callout-note}
This page is a proposal. It describes a way to write amplitude models as [HS³](https://github.com/hep-statistics-serialization-standard/hep-statistics-serialization-standard) functions. It does not change the format in the [format description](description.md).
:::

## Idea

A hadronic amplitude is a sum of products. In each product, only one factor knows about spin:

$$
A_{\lambda}(p) = \sum_i c_i \, g_i(\text{invariants}) \, T_i(p;\lambda).
$$

- $c_i$ is a complex number.
- $g_i$ is a product of scalar functions: lineshapes, form factors, $t$-dependence. Their arguments are invariants computed from the four-vectors.
- $T_i$ is the **amplitude block**: a function of momenta and discrete indices. It has no parameters, no masses and no lineshapes.

The amplitude block is the only part that is specific to hadron physics. It is the cascade chain of the current format, with its lineshapes, form factors and weight moved into $g_i$ and $c_i$. The only addition is the [frame](#the-frame), which gives the spin axes of the decaying system in terms of the momenta. For production, the momenta of beam and target are passed in addition. This makes the same block work for decays, for production, and for chains of decays.

Everything else is done with generic operations:

| Function type    | Meaning                                                   | In HS³                                                                                                                                                 |
| ---------------- | --------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `spin_amplitude` | the amplitude block $T$                                   | new                                                                                                                                                    |
| `abs2`           | squared modulus of a complex function                     | new                                                                                                                                                    |
| `four_vector`    | four-vector from four real variables                      | new                                                                                                                                                    |
| `mass_squared`   | $E^2-\vec p^{\,2}$ of a four-vector                       | new                                                                                                                                                    |
| `categorical`    | one value for each category                               | proposed in [HS³ PR 147](https://github.com/hep-statistics-serialization-standard/hep-statistics-serialization-standard/pull/147), for parameters only |
| `integral`       | over categorical variables: the sum over discrete indices | yes, categorical variables are not mentioned explicitly                                                                                                |
| `sum`, `product` | as in HS³, also for complex values and four-vectors       | yes, for real values                                                                                                                                   |
| `generic`        | as in HS³, with `1im` for the imaginary unit              | yes, for real values                                                                                                                                   |

## The amplitude block

$$
T\big(\underbrace{p_1,\dots,p_n}_{\text{momenta}};\ \underbrace{\lambda_0,\lambda_1,\dots,\lambda_n}_{\text{discrete indices}};\ \text{frame}\big)
$$

| What                        | Role                                                                                                                          |
| --------------------------- | ----------------------------------------------------------------------------------------------------------------------------- |
| $p_1,\dots,p_n$             | Final-state four-vectors, all in one common frame, whichever it is. Any $p_k$ may be a sum of vectors.                        |
| $\lambda_0$                 | Spin projection of the decaying system $X$ on its $z$ axis: $-J,\dots,J$                                                      |
| $\lambda_1,\dots,\lambda_n$ | Helicities of the final-state particles                                                                                       |
| frame                       | The directions of the $z$ and $y$ axes of $X$                                                                                 |
| _fixed for each block_      | Total spin $J$, final-state spins, topology, reference topology, spins of the intermediate particles, one coupling per vertex |

The momentum of $X$ is $P=\sum_k p_k$. It is never passed separately, and neither is a recoil.

For a chain whose topology is the reference topology,

$$
T_{\lambda_0;\lambda_1\dots\lambda_n} = \sum_{\lambda_{\mathrm{int}}} \prod_{v:\,0\to 1+2} \sqrt{2J_v+1}\;
D^{J_v*}_{\lambda_{v},\,\lambda_{v1}-\lambda_{v2}}(\phi_v,\theta_v,0)\;
h^{v}_{\lambda_{v1}\lambda_{v2}}\,(-1)^{j_{v2}-\lambda_{v2}} .
$$

Here $(\theta_v,\phi_v)$ are the angles of child 1 in the rest frame of the parent of vertex $v$. The recoupling $h$ is `ls`, `parity` or `helicity`, as in the [format description](description.md). Any other topology is rotated to the reference topology by Wigner rotations, also as described there.

The product includes $\sqrt{2J+1}$ for $X$ itself, which the current format does not. Chained blocks then multiply without extra factors.

```json
{
  "name": "T_Lc",
  "type": "spin_amplitude",
  "momenta": ["p1", "p2", "p3", "p_LcK", "p_Xib"],
  "categorical_variable": ["lambda_Lc", "lambda_p", null, null],
  "initial": [
    {
      "index": 4,
      "name": "Lambda_c+ K-"
    },
    {
      "index": 5,
      "name": "Xi_b-",
      "spin": "1/2"
    }
  ],
  "final": [
    {
      "index": 1,
      "name": "p",
      "spin": "1/2"
    },
    {
      "index": 2,
      "name": "K-",
      "spin": "0"
    },
    {
      "index": 3,
      "name": "pi+",
      "spin": "0"
    }
  ],
  "frame": {
    "z": -4,
    "y": [5, 4]
  },
  "total_spin": "1/2",
  "topology": [[1, 2], 3],
  "intermediate": [
    {
      "node": [1, 2],
      "spin": "3/2"
    }
  ],
  "vertices": [
    {
      "node": [[1, 2], 3],
      "type": "ls",
      "l": "1",
      "s": "3/2"
    },
    {
      "node": [1, 2],
      "type": "ls",
      "l": "2",
      "s": "1/2"
    }
  ]
}
```

The arguments of the function are arrays:

- `momenta` are the names of the four-vectors. The vector at position $i$ belongs to the particle with index $i$, counted from 1. A vector may be a sum of other vectors.
- `categorical_variable` are the names of the categorical variables for $\lambda_0,\lambda_1,\dots,\lambda_n$: first the projection of `total_spin`, then the helicities of the final-state particles in the order of their indices. The field has the same name and meaning as in the `categorical` function. The variables are declared as categorical axes in a domain, with categories from $-j$ to $+j$, such as `"-1/2"` and `"+1/2"`. An entry can also be a fixed value, as in `{ "value": "+1" }`. For spin 0 it is `null`, or a variable with the single category `"0"`.

The rest describes the reaction:

- `total_spin` is the spin $J$ of the decaying system $X$.
- `final` lists the final-state particles, and `initial` the particles or systems that exist before $X$, such as the beam, the target, or the system that $X$ comes from. They have an `index`, a `name` and a `spin`, as in the [format description](description.md). The topology and the frame refer to the indices.
- `initial` only sets the axes. It can be omitted, and the `spin` is optional there, because $T$ does not depend on it.
- `reference_topology` is optional and equal to `topology` by default.

## The frame

The frame gives the axes of $X$ explicitly, from the three-momenta of the particles in the rest frame of $X$:

```json
"frame": { "z": -4, "y": [5, 4] }
```

- `"z": 4` is the direction of particle 4, and `"z": -4` is the opposite direction.
- `"y": [5, 4]` is the direction of the cross product $\vec p_5\times\vec p_4$. One of the two must be the particle of `z`, so that $y$ is perpendicular to $z$.
- The $x$ axis follows from $\hat x=\hat y\times\hat z$.
- Without `y`, any direction perpendicular to $z$ can be used.
- Without `frame`, the axes are `"z": 1, "y": [2, 1]`. In a two-body decay $\vec p_2\times\vec p_1=0$, and $y$ is then free.

Only directions matter, so the momenta can be given in any common frame.

### Common choices

In the text, $p_A$ is the beam, $p_B$ the target, and $P$ the momentum of the system that $X$ comes from. In the files they are indices.

| Use                                         | $z$   | $y$             |
| ------------------------------------------- | ----- | --------------- |
| unpolarized decay (default)                 | $p_1$ | $p_2\times p_1$ |
| $A+B\to X$                                  | $p_A$ | free            |
| $A+B\to X+\text{recoil}$, Gottfried–Jackson | $p_A$ | $p_B\times p_A$ |
| $A+B\to X+\text{recoil}$, helicity          | $-P$  | $P\times p_A$   |
| $X$ from another block, as child 1          | $-P$  | $P\times w$     |
| $X$ from another block, as child 2          | $-P$  | $w\times P$     |

For production in the helicity frame, $P=p_A+p_B$. For a chain, $P$ is read from the reference topology of the previous block, and $w$ is a vector along the $z$ axis of $P$. If this axis is $-w$ instead, the two factors of $y$ are exchanged.

### What may interfere

- **Unpolarized decay:** only the sum over $\lambda_0$ of $|\dots|^2$ with equal weights is meaningful. The default axes are a convention, and the result does not depend on them. Different $J$ do not interfere.
- **$y$ is free:** another choice multiplies $T$ by $e^{i\lambda_0\varphi}$. Different $J$ interfere, different $\lambda_0$ must not.
- **$z$ and $y$ are set by the production:** all $\lambda_0$ may interfere.

Amplitudes that are added must have the same axes. An index should therefore mean the same particle in all of them. For identical particles, exchange the indices in the topology, `[[1, 2], 3]` and `[[3, 2], 1]`, and not the momenta.

:::{.callout-important}

## A particle on the $z$ axis

With the default axes, particle 1 lies exactly on the $z$ axis, where its azimuthal angle is not defined. If rounding errors decide the angle, and different parts of the calculation obtain different values, the interference between topologies is wrong. One safe way is to calculate all amplitudes of a sum with other axes, and then to rotate $\lambda_0$:

$$
T'_{\lambda_0'}=\sum_{\lambda_0}T_{\lambda_0}\,D^J_{\lambda_0\lambda_0'}(R),
$$

where $R$ rotates the axes used in the calculation to the axes of the frame. All amplitudes of the sum must use the same $R$, because the sign of $D^J$ for half-integer $J$ depends on how $R$ is written.

:::

## Operations

### Four-vectors and invariants

HS³ variables are real numbers, so a four-vector is built from four of them. Components may be data columns or fixed numbers. Sums of four-vectors and their products with a number are four-vectors.

```json
[
  {
    "name": "pA",
    "type": "four_vector",
    "components": ["pA_E", "pA_px", "pA_py", "pA_pz"]
  },
  { "name": "p_pK", "type": "sum", "summands": ["p_p", "p_K"] },
  { "name": "s_pK", "type": "mass_squared", "vector": "p_pK" }
]
```

The masses of the particles are not part of the functions: they come with the four-vectors.

### Complex values

Functions may have complex values. A complex number is written as `{ "re": 0.4, "im": -0.7 }`. A string would be ambiguous here, because in `summands` and `factors` it is the name of another object.

### Squares and sums over discrete indices

`abs2` is the squared modulus of its `argument`. Discrete indices are categorical axes, and a sum over them is the `integral` function of HS³. HS³ uses the counting measure as the reference for discrete distributions. With the same measure, the integral over a categorical variable is the sum over its categories:

$$
\int f(\lambda)\,d\lambda = \sum_{\lambda} f(\lambda).
$$

The `domain` is the one that declares the categorical axes. The order of `abs2` and `integral` then shows which sums are coherent and which are not:

```json
[
  { "name": "A", "type": "sum", "summands": ["term_L1520", "term_Kstar"] },
  { "name": "A2", "type": "abs2", "argument": "A" },
  {
    "name": "intensity",
    "type": "integral",
    "integrand": "A2",
    "variables": ["lambda_Lc", "lambda_p"],
    "domain": "indices"
  }
]
```

**Rule for sums:** add amplitudes only if they have the same free indices with the same meaning, that is, the same axes and the same reference topology. The reference topology does not matter if all final-state particles have spin 0.

**Chaining** is a sum over a shared helicity. If $X\to C+\dots$ and then $C\to 1+2+3$,

$$
A_{\lambda_0;\lambda_1} = \sum_{\lambda_C} T^{X}(\dots;\lambda_0,\lambda_C)\; g(m_C^2)\; T^{C}(p_1,p_2,p_3;\lambda_C,\lambda_1;\text{frame}).
$$

### From intensity to PDF: `explicit_sample` {#explicit-sample}

The intensity $I(x)$ is not normalized. The distribution `density_function_dist` of HS³ turns it into a PDF, by default with an integral over all variates. For four-vectors this integral is not practical, and the natural measure is phase space, possibly with acceptance. The field `normalization` therefore names a weighted data set of the same document:

```json
{
  "name": "pdf",
  "type": "density_function_dist",
  "function": "intensity",
  "normalization": { "type": "explicit_sample", "data": "normalization_sample" }
}
```

With the points $x_k$ and weights $w_k$ of the sample,

$$
\mathrm{pdf}(x)=\frac{I(x)}{\mathcal N},\qquad \mathcal N=\frac{\sum_k w_k\,I(x_k)}{\sum_k w_k}.
$$

- The sample is an `unbinned` data set of HS³. Without `weights`, all weights are 1.
- The sample defines the reference measure: the PDF is a density with respect to the distribution of the sample. For a phase-space sample this is phase space. For simulated events after reconstruction it includes the acceptance.
- Every implementation obtains the same number, because the points are part of the model.
- The size of the sample sets the precision of $\mathcal N$. The samples in the examples have 20 events. They show the structure and fix the checksums, but they are far too small for a fit.

## Examples

These models are **simplified versions of real models**. They are introduced to demonstrate the building blocks. The couplings and lineshape parameters are illustrative and not fitted to data.

| Model                                                                                                                     | Reaction                                                    | Axes              | What it shows                                |
| ------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------- | ----------------- | -------------------------------------------- |
| [`b2pipipi`](https://github.com/RUB-EP1/amplitude-serialization/blob/main/models/building-blocks/b2pipipi.json)           | $B^-\to\pi^-\pi^+\pi^-$                                     | default           | identical particles                          |
| [`lc2ppik`](https://github.com/RUB-EP1/amplitude-serialization/blob/main/models/building-blocks/lc2ppik.json)             | $\Lambda_c^+\to p\pi^+K^-$                                  | default           | two topologies with spin                     |
| [`pin2pin`](https://github.com/RUB-EP1/amplitude-serialization/blob/main/models/building-blocks/pin2pin.json)             | $\pi N\to\pi N$                                             | $z=p_A$           | coherent sum over $J$                        |
| [`pp2ppkk`](https://github.com/RUB-EP1/amplitude-serialization/blob/main/models/building-blocks/pp2ppkk.json)             | $pp\to ppK^+K^-$                                            | $z=p_A$           | spins in the initial state                   |
| [`pip2x3pi_bin`](https://github.com/RUB-EP1/amplitude-serialization/blob/main/models/building-blocks/pip2x3pi_bin.json)   | $\pi^-p\to(\pi^-\pi^+\pi^-)p$                               | Gottfried–Jackson | reflectivity, one bin of $m_{3\pi}$ and $t'$ |
| [`pip2x3pi_full`](https://github.com/RUB-EP1/amplitude-serialization/blob/main/models/building-blocks/pip2x3pi_full.json) | the same                                                    | Gottfried–Jackson | dependence on $m_{3\pi}$ and $t'$            |
| [`gp2x3pi`](https://github.com/RUB-EP1/amplitude-serialization/blob/main/models/building-blocks/gp2x3pi.json)             | $\gamma p\to(\pi^+\pi^-\pi^+)n$                             | helicity          | polarized beam                               |
| [`gp2etapi`](https://github.com/RUB-EP1/amplitude-serialization/blob/main/models/building-blocks/gp2etapi.json)           | $\gamma p\to(\eta\pi^0)p$                                   | helicity          | polarized beam, reflectivity waves           |
| [`pp2lambda`](https://github.com/RUB-EP1/amplitude-serialization/blob/main/models/building-blocks/pp2lambda.json)         | $pp\to\Lambda X$, $\Lambda\to p\pi^-$                       | helicity          | polarization from production                 |
| [`xib2lckpi`](https://github.com/RUB-EP1/amplitude-serialization/blob/main/models/building-blocks/xib2lckpi.json)         | $\Xi_b^-\to\Lambda_c^+K^-\pi^-$, $\Lambda_c^+\to pK^-\pi^+$ | default, helicity | two chained blocks                           |

Each file has checksums of the intensity and of the PDF for two validation points. Its structure is given by [`schema-building-blocks.json`](https://github.com/RUB-EP1/amplitude-serialization/blob/main/schema-building-blocks.json).

### Decays

For $B\to3\pi$ and $\Lambda_c\to p\pi K$, the amplitudes of all chains are added and squared, and the squares are added over the helicities:

$$
I=\sum_{\lambda_0,\lambda_p}\Big|\sum_i c_i\,g_i\,T_i\Big|^2 .
$$

For $\Xi_b\to\Lambda_cK\pi$ with $\Lambda_c\to pK\pi$, the sum over the $\Lambda_c$ helicity is inside the square:

$$
I=\sum_{\lambda_0,\lambda_p}\Big|\sum_{\lambda_{\Lambda_c}}T^{\Xi_b}_{\lambda_0\lambda_{\Lambda_c}}\;g\;T^{\Lambda_c}_{\lambda_{\Lambda_c}\lambda_p}\Big|^2 .
$$

### Two particles to a resonance

For $\pi N\to\pi N$ and $pp\to ppK^+K^-$ the total $J$ is summed coherently. The production coefficients $c^J$ carry the spins of the incoming particles, as a `categorical` function:

$$
I=\sum_{\lambda_a\lambda_b}\sum_{\lambda_f}\Big|\sum_{J,M} c^J_{\lambda_a\lambda_b;M}\;g\;T^J_{M;\lambda_f}\Big|^2 .
$$

### Diffractive production of three pions

_Reflectivity_ is not an index of the block. The block is used twice, with $+M$ and $-M$, and the two amplitudes are added with a fixed sign that is written in the file:

$$
\psi^{\epsilon}_{i}=\sum_{(1\leftrightarrow3)} g_i(m_{\pi\pi})\,\tfrac{1}{\sqrt2}\Big[T_i(M)-\epsilon P(-1)^{J-M}\,T_i(-M)\Big]\quad(M>0).
$$

For $M=0$, $\psi_i$ is the single block $T_i(0)$, and the wave exists only if $\epsilon P(-1)^J=-1$.

_In one bin_ of $m_{3\pi}$ and $t'$, each wave has one complex number. Waves with the same $\epsilon$ interfere, the two reflectivities do not:

$$
I=\sum_{\epsilon}\Big|\sum_i c_i\,\psi^\epsilon_i\Big|^2+I_{\mathrm{flat}} .
$$

The angles and $m_{\pi\pi}$ come from the four-vectors of each event, with its own $m_{3\pi}$ and $t'$. The bin is only a range in `domains`.

_In the full model_, the same $\psi_i$ are multiplied by functions, $c_i\to c_i\,f_i(t')\,X_i(m_{3\pi})$. Here $t'$ is computed from the beam, the target and the three pions. The factor $f_i$ contains $(t')^{|M|/2}$, so waves with $M=1$ vanish in the forward direction. In `pip2x3pi_bin`, each number is the value of these functions at the center of the bin.

### Photoproduction

A partially polarized beam is two incoherent pure states $r$ with weights $(1\pm P_\gamma)/2$:

$$
I=\sum_{r=\parallel,\perp}\ \sum_{\lambda_N}\Big|\sum_{\lambda_\gamma}\gamma^{r}_{\lambda_\gamma}(\Phi)\sum_{i,M}V^i_{\lambda_N\lambda_\gamma M}\,g_i\,T^i_M\Big|^2 .
$$

The angle $\Phi$ between the polarization and the production plane is an extra variable of the event. It enters only through $\gamma^{r}_{\pm}\propto e^{\mp i\Phi}$, never through $T$. In the reflectivity basis, the sum over the nucleon helicities $\lambda_N$ must be explicit, because it removes the interference between opposite reflectivities.

### Polarized hyperon

Production is not modelled. A polarization $\mathcal P$ along the normal to the production plane is two incoherent terms $r=\pm$:

$$
I=\sum_{r,\lambda_p}\Big|\sum_{\lambda_0}C^{r}_{\lambda_0}A_{\lambda_0\lambda_p}\Big|^2,\qquad C^{\pm}=\sqrt{\tfrac{1\pm\mathcal P}{2}}\;\tfrac{1}{\sqrt2}\,(1,\pm i)\ \text{ for }\lambda_0=(+\tfrac12,-\tfrac12).
$$

## Open points

1. **HS³.** The new functions, complex values, four-vectors and `explicit_sample` need a proposal there, and `categorical` would have to accept variables that are integrated over. The text on `integral` should say that the integral over a categorical variable is a sum. Categories are plain labels in HS³, so the block must define that `"+1/2"` means one half. The example files follow the structure of HS³ but do not conform to a released version. They therefore have no `hs3_version`.
2. **Undefined axes.** If the two momenta of `y` are parallel, for example when $X$ is produced exactly forward, the axes do not exist. An implementation needs a rule for this case.
3. **Massless particles** have no rest frame. Their final helicities need a separate alignment rule, as in $\Lambda_b\to pK\gamma$.
4. **Sign of half-integer spins.** Axes fix a rotation only up to $2\pi$. Wigner rotations between topologies must be composed along the decay path, not read off from the axes.
5. **Orbital momentum appears twice**, in $T$ and in the barrier factor inside $g$. The format should say who checks that they agree.
6. **Resonances that include the recoil**, such as $\Delta\to p\pi$ in $\pi p\to(3\pi)p$, do not fit with $X=3\pi$. The recoil must then become one of the final-state momenta.
7. **Relation to the current format.** The `decay_description` could stay as a short form that expands into these blocks.
