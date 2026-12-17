<!-- cspell:disable -->

# Context: building blocks for amplitudes

> **Temporary file.** It keeps what is needed to continue the discussion of [PR 116](https://github.com/RUB-EP1/amplitude-serialization/pull/116). Once the PR is merged, delete the folder `drafts/building-blocks/`. Nothing else depends on it.

Status on 17 December 2026: the PR is open and has no review yet. The structure works for all ten examples. The latest changes to the JSON layout are **not final**, see [To settle](#to-settle).

## Goal

Find one general way to write hadronic amplitudes in the style of HS³, for decays, production, and chains of decays:

$$A=\sum_i c_i\,g_i(\text{invariants})\,T_i$$

- $T$ should be the **only** block that is specific to hadron physics. Everything else stays general: products, sums, squares, sums over discrete indices.
- $T$ has a fixed total spin $J$. A sum over $J$ is a sum of blocks, written in the file.
- The model fixes no masses. They come with the four-vectors. Production is not a diagram, only a product of functions of $t$ and $m$.
- The number of primitives should stay small, and the author of a model should not have to prepare vectors in a special frame.

The existing format covers isolated decays. Production was the missing part, with COMPASS $\pi^-p\to(3\pi)p$ as the hardest test.

## Where things are

| What                              | Where                                                                                                                                                                                                                                                      |
| --------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Description of the proposal       | [`docs/building-blocks.md`](../../docs/building-blocks.md), [preview](https://rub-ep1.github.io/amplitude-serialization-pr-preview/building-blocks.html) (shared between PRs, shows the latest build of any of them)                                       |
| Ten example models                | [`models/building-blocks/`](../../models/building-blocks)                                                                                                                                                                                                  |
| Schema of these models            | [`schema-building-blocks.json`](../../schema-building-blocks.json)                                                                                                                                                                                         |
| Prototype and checks              | [`prototype/`](prototype), see [Run the checks](#run-the-checks)                                                                                                                                                                                           |
| Amplitude engine of the prototype | [CascadeDecays.jl](https://github.com/RUB-EP1/CascadeDecays.jl), used at commit `4177906` without changes                                                                                                                                                  |
| Masses in the phase-space domain  | [PR 111](https://github.com/RUB-EP1/amplitude-serialization/pull/111), open. A separate PR on purpose, to keep its discussion apart                                                                                                                        |
| Current format of cascade chains  | [`docs/description.md`](../../docs/description.md), [PR 110](https://github.com/RUB-EP1/amplitude-serialization/pull/110), merged                                                                                                                          |
| Categorical variables in HS³      | [HS³ PR 147](https://github.com/hep-statistics-serialization-standard/hep-statistics-serialization-standard/pull/147), still **open**. It adds the function type `categorical` with the field `categorical_variable`, which selects a value for a category |

## Decisions and their reasons

The proposal itself is described in `docs/building-blocks.md`. This section keeps the reasons behind it, so that the same ground is not covered twice.

**One block with axes, not four kinds of frames.** An earlier version had named frames: none, beam, Gottfried–Jackson, helicity. They all reduce to "which vector gives $z$, which cross product gives $y$". Writing the two directions explicitly covers all cases and needs no names. $x$ is never given, it is $y\times z$.

**Production vectors are arguments of the function.** The alternative was to pass only the name of the frame in which the vectors are given. It was rejected because it leaves the hard part to the user, where mistakes are easy.

**The frame refers to indices.** Every particle already has an index in `initial` or `final`, so beam and target need no special fields. $p_A$ and $p_B$ are used only in the text.

**No field `momentum` for a particle.** The function takes an array of vectors. A particle has only `index`, `name` and `spin`.

**Discrete indices are categorical variables with names.** There is no field `helicities`. The total spin is given separately as `total_spin`.

**No new operation for sums over discrete indices.** `sum_over` does not exist in HS³. The `integral` function over categorical variables is used, with the counting measure.

**Chaining uses the same block.** For $\Xi_b\to\Lambda_cK\pi$, $\Lambda_c\to pK\pi$, the second block gets its axes from vectors of the first one, and the shared helicity is summed.

**Reflectivity is not an index.** The block is called with $+M$ and $-M$, and the factor with $\epsilon$ is written in the file. This is how the COMPASS examples work. The binned analysis has one complex number per wave. The full one multiplies the same waves by functions of $t'$ and $m_{3\pi}$. The waves of $a_1$ and $a_2$ are sufficient as a test, and a comparison with the published model was not needed.

**The models are simplified on purpose.** Each header says that the model is a simplified version of a real one and is there to demonstrate the building blocks.

## To settle

Choices in the latest layout that were made during the implementation and still need a yes or no:

1. **`z` or `x` in the frame.** The first sketch was `x: -i`, `y: [1, 2]`, with the default `x: 1`, `y: [2, 1]`. The files have `z` in place of `x`, because $\lambda_0$ is the projection on $z$.
2. **Index 0.** Indices are counted from 1, and 0 is left for the decaying system, as in the current format. The sketch for the particle entry had `"index": 0` for a particle `A`. With 0 as a particle index, `"z": -0` could not be written.
3. **Order of `categorical_variable`.** It is one array: the projection of `total_spin` first, then the final-state particles by index. The order is a convention that a reader has to know. The alternative is the name of the variable inside each particle entry, and next to `total_spin`.
4. **Entries without a variable.** `null` stands for spin 0, and `{"value": "+1"}` for a fixed projection. Only the two COMPASS models use a fixed projection. The alternative is a `categorical` function of $M$ for the reflectivity factors, with $M$ summed by `integral`. Then only names are needed, but $+M$ and $-M$ are no longer two visible calls.
5. **Names:** `spin_amplitude`, `total_spin`, `explicit_sample`, `abs2`. `explicit_sample` was not found in HS³ or in our repositories, so its definition is ours.
6. **Relation to the current format.** Is `decay_description` replaced, or kept as a short form that expands into these blocks?

Technical open points are at the end of `docs/building-blocks.md`: what HS³ has to add, undefined axes, massless particles, half-integer signs, the orbital momentum that appears twice, resonances that include the recoil.

## Not verified

- The sign convention of the reflectivity, the photoproduction formulas (Schilling decomposition, reflectivity waves), and $f(\theta)$, $g(\theta)$ for $\pi N$ were written from memory and not compared with the publications. The checks show that the block reproduces these formulas, not that the formulas follow the published conventions.
- No amplitude framework reads the new files. Only the prototype does.

## What was checked

Each model file was compared with a separate calculation in the usual formulation of its field, on 100 random events in rotated and boosted frames. The ratio of the two intensities must be constant. "Spread" is its largest relative variation.

| Model           | Compared with                                 | Ratio  | Spread  |
| --------------- | --------------------------------------------- | ------ | ------- |
| `b2pipipi`      | Zemach angular factors                        | 1      | 4e-14   |
| `lc2ppik`       | Dalitz-plot decomposition                     | 2      | 1.1e-14 |
| `pin2pin`       | $f(\theta)$, $g(\theta)$                      | 2      | 1.6e-15 |
| `pp2ppkk`       | spin-orbit partial waves                      | 1      | 6.7e-15 |
| `pip2x3pi_bin`  | spin-orbit waves in the reflectivity basis    | 1      | 9.1e-10 |
| `pip2x3pi_full` | the same, with $t'$ and $m_{3\pi}$ dependence | 1      | 1.2e-10 |
| `gp2x3pi`       | Schilling decomposition                       | 1      | 2.9e-13 |
| `gp2etapi`      | Re Z and Im Z of reflectivity waves           | $8\pi$ | 9.7e-14 |
| `pp2lambda`     | $1+\alpha P\cos\theta$                        | 1      | 5.5e-11 |
| `xib2lckpi`     | one five-body decay                           | 1      | 1e-14   |

`selfconsistency.jl` checks the block against itself: random decay trees with 3 to 5 particles cut at every intermediate particle, interference on both sides of a chain, production written as a block, and the rotation between the Gottfried–Jackson and helicity frames. All agree to 1.1e-13 or better.

Two pitfalls found on the way, both relevant for any other implementation:

- With the default axes, particle 1 is exactly on $z$ and its azimuth is undefined. This spoiled the interference in `lc2ppik` by up to 60%. All blocks of a coherent sum must be treated in the same way, otherwise half-integer spins get relative signs. The remedy is described on the docs page.
- For polarized photons in the reflectivity basis, the sum over the nucleon helicity must be explicit. Without it, opposite reflectivities interfere.

## Run the checks

A local clone of CascadeDecays.jl with an instantiated `docs` environment is needed. This takes about one minute:

```bash
sh drafts/building-blocks/prototype/check.sh <path to CascadeDecays.jl>
```

The examples are generated. To change their layout, edit `make_examples.py` (functions) or `make_models.py` (headers, data, checksums) and not the JSON files, then run:

```bash
sh drafts/building-blocks/prototype/regenerate.sh <path to CascadeDecays.jl>
```

```bash
pre-commit run --all-files
```

The checksums may change by rounding, up to 1e-10. A change of the layout also has to go into `evaluate.jl` (the reader), the schema, and the JSON example in `docs/building-blocks.md`.

| File                                              | Content                                                           |
| ------------------------------------------------- | ----------------------------------------------------------------- |
| `SpinAmplitudes.jl`                               | the block $T$ and the axes, a thin layer over CascadeDecays.jl    |
| `evaluate.jl`                                     | reads a JSON file and evaluates any of its functions              |
| `natural.jl`, `events.jl`                         | the separate formulations, random events                          |
| `verify.jl`, `compare.jl`, `selfconsistency.jl`   | the checks                                                        |
| `make_examples.py`, `sample.jl`, `make_models.py` | generation of the model files                                     |
| `check_weights.jl`                                | phase-space weights of `sample.jl` against a Dalitz-plot integral |

## Next steps

1. Settle the points above and update generator, reader, schema and docs page together.
2. Check the conventions listed under [Not verified](#not-verified) with the publications.
3. Prepare the proposal for HS³: complex values, four-vectors, `abs2`, `explicit_sample`, and the `integral` over categorical variables. Follow HS³ PR 147.
4. Read the files with a framework, so that the checksums are confirmed by a second code.
5. After the merge, delete this folder. Move the prototype to CascadeDecays.jl first if it should be kept.
