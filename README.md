# Plant Community Model

> **Looking for the scripts and data of Windorfer et al. (in prep.)?**
> Start with [`analysis_pipeline/README.md`](analysis_pipeline/README.md). It explains which scripts to run in which order, which data are included, and which parts cannot be re-run because they depend on unpublished data. The README you are reading describes the plant community model itself.

This document describes the plant community model used in Windorfer et al. (in preparation). For an extensive description of the underlying model see Windorfer et al. (in preparation) and the original model (The Ecolopes Plant Model) description and supplementary material in Joschinski et al. (2024); git: https://gitlab.com/ecolopes-team/plantmodel. 

Joschinski, J., Boulangeat, I., Calbi, M., Hauck, T. E., Vogler, V., & Mimet, A. (2024). The ECOLOPES PLANT MODEL: a high-resolution model to simulate plant community dynamics in cities and other human-dominated and managed environments. bioRxiv, 2024-09.

This model is based on: Boulangeat, I., Georges, D., & Thuiller, W. (2014). FATE‐HD: a spatially and temporally explicit integrated model for predicting vegetation structure and diversity at regional scale. Global Change Biology, 20(7), 2368-2378.

This README describes the model and focuses on (1) the changes introduced relative to the original model, (2) the model's parameters and inputs, (3) an overview of the processes governing plant community development, and (4) instructions for running the model.


## Contents of this repository

- **The plant community model** (C++ source in `src/` and `include/`, example runs in `run_model/`), described in this README.
- **The analysis pipeline** of Windorfer et al. (in prep.) in [`analysis_pipeline/`](analysis_pipeline/README.md): PFG parametrization, model calibration, building-envelope optimization, the plant model simulations and the diversity analysis.
- The version of the code used for the submitted manuscript is tagged `v1.0-submission`.

## Model Summary

This model extends the ECOLOPES Plant Model (Joschinski et al., 2024), itself derived from FATE-HD (Boulangeat et al., 2014). It is an individual-based, spatially explicit model that simulates plant functional group (PFG) dynamics across years in environments characterized by spatially heterogeneous soil depth and shading. While developed for building envelopes, the model generalizes to any system where these two gradients structure plant communities — e.g., cliffs or mountain habitats.

Each PFG has a fundamental niche with respect to light and a minimum soil-depth requirement for survival. Plants interact through their effects on light availability: as individuals grow into higher canopy strata, they shade the strata below, creating both **competition** (fast-growing, light-demanding PFGs excluding others) and **facilitation** (canopy formation creating suitable shaded microhabitats for shade-dependent species).

The model captures successional dynamics — communities can transition from grassland-like to forest-fringe-like to forest-like composition over time, without any constraint forcing this — allowing evaluation of how spatial patterns in soil depth and shading shape long-term vegetation development and diversity.

<p align="center">
<img src="figures/Picture4.png" alt="Model workflow" width="600">
</p>

*Figure 1. Conceptual workflow of the plant community model on a building envelope. From left to right: initialization of the starting community, community dynamics driven by architectural shading and soil depth, annual recruitment and seed dispersal under suitable conditions, and the resulting temporal dynamics of plant abundance across the façade. Reproduced from Windorfer et al. (in preparation).*

## Modifications Relative to Joschinski et al. (2024)

### Architectural shading as a static light-reduction filter

Architectural shading is one example of *external* shading — shade cast by a fixed structure (a building façade, a mountain ridge) rather than by vegetation. Unlike plant shading, which evolves dynamically as vegetation grows and changes, external shading is treated as static: constant through time for a given cell.

The light condition in each stratum is set by comparing a cumulative canopy effect value, `XAbove`, against two global thresholds, `LT_medium` and `LT_low`. Starting from the highest stratum and working downward, `XAbove` accumulates the shading contributions of plants in all strata above:

- `XAbove < LT_medium` → **high** light
- `LT_medium ≤ XAbove < LT_low` → **medium** light
- `XAbove ≥ LT_low` → **low** light

To integrate static architectural shading into this framework, each cell's shading value $s \in [0, 1]$ is converted into an equivalent canopy effect, `Filter_Abundance`, which is added to `XAbove` before plant contributions are accumulated — making it the baseline light condition of the cell. The conversion is a piecewise linear function anchored at two breakpoints: $s = 1/3$ (filter equals `LT_medium`) and $s = 2/3$ (filter equals `LT_low`):

```math
\text{Filter\_Abundance} =
\begin{cases}
\dfrac{s}{1/3} \times LT_{medium}, & 0 \le s \le 1/3 \\[6pt]
LT_{medium} + \dfrac{s - 1/3}{1/3} \times (LT_{low} - LT_{medium}), & 1/3 < s \le 2/3 \\[6pt]
LT_{low} + \dfrac{s - 2/3}{1/3} \times LT_{medium}, & 2/3 < s \le 1
\end{cases}
```

Key values: $s=0 \to 0$; $s=1/3 \to LT_{medium}$; $s=2/3 \to LT_{low}$; $s=1 \to LT_{medium} + LT_{low}$.

At full shading ($s=1$), `Filter_Abundance` equals `LT_medium + LT_low`, ensuring even the highest stratum experiences low light regardless of plant cover.

<p align="center">
<img src="figures/Picture1.png" alt="Static and dynamic shading" width="500">
</p>

*Figure 2. Static architectural shading and dynamic plant canopies jointly determine the shade condition experienced by plants in each stratum. The red plant in stratum 2 is shaded both by the architectural filter and by vegetation above it. The sum of both components is compared to `LT_medium` and `LT_low` to update the shade condition. Architectural shading is fixed over time; the plant canopy contribution updates every timestep. Reproduced from Windorfer et al. (in preparation).*

<p align="center">
<img src="figures/Picture2.png" alt="Shading to canopy effect relationship" width="500">
</p>

*Figure 3. Conceptual relationship between the percentage of architectural shading and its equivalent canopy effect. The x-axis shows the static shading contribution from architecture; the y-axis shows the corresponding canopy effect ("light consumption"), added to the dynamic plant canopy effect each timestep. Reproduced from Windorfer et al. (in preparation).*

This approach was validated by simulating three mock-up species differing only in shade tolerance (low, medium, high) across cells with 0%, 50%, and 100% architectural shading. As architectural shading increases, species whose light-requirement niche does not match the emerging shade condition are progressively excluded.

<p align="center">
<img src="figures/Picture3.png" alt="Validation test of shading filter" width="600">
</p>

*Figure 4. Example validation test showing how static architectural shading filters species by light requirement. Panels show abundances of three mock-up species (yellow: high-light; blue: medium-light; black: low-light) across increasing levels of architectural shading. As shading increases, species whose niche does not match the resulting shade condition are progressively excluded. Reproduced from Windorfer et al. (in preparation).*

### Soil depth and shade filtering at initialization

In the original model, soil depth only affected germination — plants placed during initialization could persist in unsuitable cells, dying out gradually as no new recruits established. We extended this: plants are now removed from a cell **at the start of the simulation** if their soil-depth requirement isn't met, or if the prevailing shade condition is incompatible with their light tolerance. This ensures the starting community reflects local environmental conditions from timestep 0.

### Output from timestep 0

The original model runs five warm-up timesteps after initialization that are not saved, so the recorded simulation begins with a more developed age structure. Here, these first five timesteps are saved as well (as years 0–4), so the output starts directly after the starting community has been placed — appropriate since the soil depth/shade filtering above already ensures a locally realistic starting community. Note that year 0 is the state after the first annual timestep, not the raw starting community, and that a year is only written if it is listed in `SaveYears`.

### Carrying capacity calculation

`MaxAbund` is now compared against total abundance summed **across all strata**, rather than only the first stratum as in the original model.

### MaxAbund as a per-PFG numeric value

In the original model, `MaxAbund` was categorical (low/medium/high) with one global value per category. Here it is a direct numerical value per PFG, derived from PFG size. This change was subsequently also adopted in the RFate version of FATE-HD (pers. comm., Maya Guéguen).

### Resolving period-cycling behavior

**Explanation by Joschinski et al. (2024).** Joschinski et al. (2024) described strong population cycling on small time scales and discussed how it may relate to the much smaller spatial scale of the model compared with FATE-HD (1 × 1 m² instead of 100 × 100 m²). At this scale a cell holds only a few individuals, and the tallest plants determine the light in the cell: as long as their abundance is high, little grows below. Because lifespan does not vary between individuals, these canopy plants can die off at the same time, which suddenly makes room for other PFGs. See their Discussion for a detailed account, including further consequences of the small spatial scale.

**Additional insights from a comparison with FATE-HD.** Building on this, we compared the model directly with FATE-HD (RFate 1.4.1; Champsaur community, 15 PFGs, one unshaded cell, 100 seeds per PFG and year, `PotentialFecundity = 1`). In this setting, the cycling was closely linked to recruitment from large numbers of the plants' own seeds:

- Recruitment occurs as a whole cohort whenever a PFG's abundance falls below its carrying capacity, so a large seed supply can lead to repeated overshooting and a saw-tooth pattern. With `PotentialFecundity = 1`, the plants' own seeds far exceed the background seed rain.
- FATE-HD shows no cycling while it is seeding, because it then uses only the seeding input and not the plants' own seeds; this model adds the plants' own seeds and shows cycling (Figure 5).
- When the plants' own seed production is switched off, this model reproduces FATE-HD almost exactly in every stratum and the cycling disappears (Figure 6), while light, canopy and growth through the strata are calculated as before. In this setting, the seed supply therefore appears to be the main driver of the cycling.
- FATE-HD shows similar cycling once the plants' own seeds drive recruitment after seeding has ended.

Shifts after canopy plants die off, as described by Joschinski et al. (2024), are also visible in both models, mostly as slower changes in the lower strata. Our comparison covers one community in one cell, so other settings may behave differently, and the scale-related considerations of Joschinski et al. (2024) remain important for interpreting the model.

**What to do in the model.** Keep the plants' own seed production at roughly replacement level. In both FATE-HD and the ECOLOPES Plant Model, `PotentialFecundity` is an input parameter without a prescribed way of deriving it. We recommend `PotentialFecundity = 1 / (LifeSpan − Maturity)` per PFG (see below), so that a mature plant replaces itself roughly once over its reproductive lifespan. In the FATE-HD comparison this reduced the difference to the non-cycling FATE-HD run from a mean Bray-Curtis dissimilarity of 0.37 to 0.08.

**What we did in Windorfer et al. (in preparation).** `PotentialFecundity` was set to 1 / (LifeSpan − Maturity) for every PFG, rounded to two decimals (e.g. 1/41 = 0.024 → 0.02 for a PFG with LifeSpan 43 and Maturity 2); PFGs with LifeSpan = Maturity (annuals) were given `PotentialFecundity = 1`. The example PFG files in this repository use these values. With this setting the unrealistic cycling was removed.

<p align="center">
<img src="figures/fate_vs_plantmodel_cycling.png" alt="Cycling in the plant model compared with FATE-HD" width="700">
</p>

*Figure 5. Abundance per stratum over 300 years in FATE-HD (left) and this model (right), with seeding of 100 seeds per PFG every year and `PotentialFecundity = 1`. FATE-HD uses only the seeding input while seeding; this model adds the plants' own seeds, which leads to cycling in strata 0–2 (e.g. H2, H5, H6).*

<p align="center">
<img src="figures/fate_vs_plantmodel_no_own_seeds.png" alt="No cycling without own seeds" width="700">
</p>

*Figure 6. The same comparison with the plants' own seed production switched off in this model (test only; `PotentialFecundity = 0`). The cycling disappears and both models give almost identical results in every stratum (mean Bray-Curtis dissimilarity 0.023).*

## Model Inputs

### Per-cell parameters

Each grid cell in the model requires the following inputs:

- **Soil depth (cm)**: habitat suitability/survival constraint per PFG. Can take any user-defined value.
- **Architectural shading (%)**: translated into an equivalent canopy effect and integrated into the light environment (see above).
- **Soil class**: substrate type. PFGs intolerant of a cell's soil class cannot germinate there, and initialization-placed plants die immediately if intolerant. If a single, uniform soil class is assigned across all cells, this parameter does not differentiate among PFGs.

Rather than simulating every cell of a large raster individually, it is often more efficient to simulate a representative lookup table of soil-depth × shading combinations once, then assign each cell in the raster to the matching entry in that table according to its own soil-depth–shading combination. This approach — used, for example, in an architectural context by Vogler et al. (2025) and in Windorfer et al. (in preparation) — can substantially reduce computation time when many cells share the same environmental conditions.

Model outputs are generally robust to stochastic variation arising from the random initial cohort placement and random seed dispersal (see *Model stochasticity* below); users working with a new PFG set or parameterization may wish to confirm this with a small number of replicate runs before relying on single-run outputs.

### PFG parameters (per simulation)

Trait-based characteristics including shade tolerance (`LightTolerance`), soil-depth requirement (`DepthReq`), life-history traits (`Maturity`, `LifeSpan`, `StrataChangeAge`), competitive effects (`ShadeFactor`, `MaxAbund`, `ImmSize`), and `PotentialFecundity`. Also required: `LightActiveGerm`, the proportion of seeds that can enter the density-dependence check.

Some parameters have a different key in the PFG file (JSON) than the name used in this README:

| Name in this README | Key in the PFG file |
|---|---|
| `Maturity` | `Maturation_time` |
| `LifeSpan` | `Life_Span` |
| `MaxAbund` | `Max_Abund_Value` |
| `ShadeFactor` | `LightShadeFactor` |
| `soilTol` | `SoilTol` |

All other keys (`ImmSize`, `MaxStratum`, `StrataChangeAge`, `PoolL`, `PotentialFecundity`, `LightActiveGerm`, `LightTolerance`, `DepthReq`) are written as in this README.

### Global parameters (per simulation)

| Parameter | Description |
|---|---|
| `SimulDuration`, `SaveYears` | Number of timesteps to simulate, and which of these to save to output. Choose a duration long enough to capture the successional dynamics relevant to your question. |
| `LightThreshMedium`, `LightThresLow` | Note the spelling in the control file: `LightThresLow` (without "h"). Determine the light condition per stratum. The cumulative canopy effect (sum of abundance × `ShadeFactor` across higher-stratum PFGs, plus the architectural shading filter, if used) is compared against these thresholds: below `LightThreshMedium` → high light; between the two → medium; above `LightThresLow` → low. See `S2.3` in Windorfer et al. (in preparation) for one example of how these can be calibrated. |
| `NoStrata`, `StrataHeight` | Any number of strata is supported; the number and their height limits are user-defined via the PFG classification supplied. Used only during PFG parametrization (to derive `StrataChangeAge`), not during simulation itself, unless angled light is active (see `LightAngle` below). |
| `SeedingInput` | Background seed rain (seeds per PFG, cell and timestep) added at every timestep for the full simulation, allowing PFGs to re-establish after local extinction. It represents continuous propagule input from the surrounding landscape or from human reintroduction (e.g., replanting). Only active if `DoPlantDispersal` is `true`. The regional seeds are added to the seeds produced by the plants themselves. This differs from FATE-HD (RFate), where seeding runs for a set period (`SEEDING_DURATION`, `SEEDING_TIMESTEP`) and, while it runs, each PFG receives max(seeding input, seed rain) and dispersal is skipped, so the plants' own seeds are not used (see *Differences to FATE-HD*). A commonly used default is 100 seeds/cell/timestep, following the RFate manual (Boulangeat et al., 2023). |
| `DoPlantDispersal` | `true`: seeds (own seeds plus `SeedingInput`) are pooled and redistributed randomly across all cells every timestep. `false`: no dispersal and no seed rain. |
| `DoShadingPercentages`, `DoSoilDepth`, `DoHabSuitability`, `DoSoilClass`, `DoDisturbance`, `DoNeighbours` | Switches for the architectural shading filter, the soil-depth filter, the habitat-suitability module, the soil-class filter, the disturbance module and the influence of neighbouring cells on light. |
| `PotentialFecundity` (control file) | Read but not used; the per-PFG `PotentialFecundity` in the PFG file is used. |
| `LightAngle` | Defines the angle at which light enters a cell, for calculating light intercepted by plants in adjacent cells. Not fully implemented in the original model (Joschinski et al., 2024); if unused, light is assumed to fall vertically onto all cells (90°). External shading from building or terrain geometry can instead be captured entirely via the architectural shading input, without geometric ray-casting. |
| Disturbance module | Supports user-defined disturbances (mowing, pruning, herbivory), which can be enabled or disabled as needed. |

## Model Entities

Model entities represent **cohorts** — local stands of plants of the same age group, tracked per PFG within each cell. Each cohort corresponds to the canopy contribution of that age group within a given stratum.

**Initialization**: each cell receives randomly assigned cohort sizes for age-0 and age-1 individuals of every PFG, drawn from a uniform distribution between 0 and 100.

**Abundance proxy**: "Abundance" is a proxy rather than a literal individual count — conceptually between individual number and plant size, following FATE-HD/ECOLOPES conventions. It should be interpreted only in relative terms. For immature plants, abundance = cohort size × `ImmSize`; for mature plants, abundance = cohort size. Multiplied by `LightShadeFactor`, it expresses a PFG's light-interception potential, compared against light thresholds to determine shade conditions below — the basis of facilitation and competition in the model.

### PFG-specific parameters

- **`LightTolerance`** (shade tolerance): suitability of each shade condition (low/medium/high) for germination, immature growth, and mature survival. Given as a nested array of four life stages [seed, germinant, immature, mature] × tolerance for [low, medium, high]; the seed-stage entry is required by the data structure but ignored by the model. The germinant tolerance is used at recruitment (light in stratum 0) and at initialization; the light-mortality check uses the immature tolerance for all non-mature plants (including 0-year-olds) and the mature tolerance for mature plants.
- **`LightActiveGerm`**: proportion of available seeds activated (eligible for the density-dependence check) under a given light condition. Ideally specified per PFG and light condition, allowing light availability to modulate recruitment independently of the binary light-tolerance filter. The parameter is passed through a `DoubleToFract()` function that maps a decimal value in [0, 1] to a discrete fraction (0%, 10%, ..., 90%, 100%); values ≥ 1.0 all map to 100%. Note: the test file provided by Joschinski et al. (2024) (`plant-mod/tests/IN/fullPFG.json`) supplied values in FATE's older 0–10 class format (e.g. [5, 8, 9]) rather than the required [0,1] decimal input, causing all values to map to 100%. The example PFG files in this repository use the same values. In a test with the grassland example, giving the values as decimals ([0.5, 0.8, 0.9]) reduced total abundance by 20–40%. In Windorfer et al. (in preparation), this same effective behavior was retained: `LightActiveGerm` was fixed at 100% for all PFGs and light conditions, with germination still gated by each PFG's `LightTolerance` filter. Users working with their own parameterization should provide decimal values in [0, 1] if fine-grained control over this parameter is desired.
- **`DepthReq`**: minimum soil depth (cm) for survival; plants survive when depth exactly matches the requirement. If unmet, seeds cannot germinate.
- **`StrataChangeAge`, `MaxStratum`**: age (years) at which a PFG transitions to the next stratum (one value per transition; a very large value indicates the transition is never reached within the simulated time horizon — plants shift canopy representation without further physiological growth), and the maximum stratum reachable. Can be derived via the RFate package.
- **`LifeSpan`**: maximum age before mortality (dies at `LifeSpan + 1`).
- **`PotentialFecundity`, `Maturity`**: `Maturity` sets the onset of reproduction; mature plants produce seeds every timestep, randomly distributed and accumulated in a `SeedMap`. Seeds produced by a PFG in a cell = abundance of mature cohorts (capped at `MaxAbund`) × `PotentialFecundity`, rounded down to a whole number. With small values of `PotentialFecundity` (e.g. 0.02), small mature populations therefore produce no seeds. Neither ECOLOPES nor FATE-HD (where it is an input parameter) prescribes how to derive `PotentialFecundity`. We use `PotentialFecundity = 1 / (LifeSpan − Maturity)` per PFG, so that a mature plant replaces itself roughly once over its reproductive lifespan and populations can renew without artificial reproductive constraints.
- **`MaxAbund`, `ImmSize`**: `MaxAbund` is the maximum total abundance (summed across strata) at which recruitment can occur, per PFG; `ImmSize` is the relative size of immature vs. mature individuals. Germination requires current abundance < `MaxAbund + ImmSize × MaxAbund`. Carrying capacity is thus defined per PFG, with no space competition between PFGs. Note `MaxAbund` is not a strict cap — abundance can exceed it once germination has occurred in a prior timestep.
- **`ShadeFactor`**: how much shade a PFG casts; multiplied by abundance to derive canopy effect, which determines light conditions in strata below.
- **`PoolL`**: controls seed-pool decay rate per aging step. Decay fraction: `decRate = 1/(PoolL + 1)`; applied as $m_{Size} = \lfloor m_{Size} - decRate \cdot m_{Size} \rfloor$.
- **`soilTol`**: tolerance to a cell's soil class; intolerant PFGs cannot germinate (or die, if initialization-placed). Not an active filter if a single, uniform soil class is used across all cells.

## Model Processes

The model runs in discrete annual timesteps. The precision with which PFG lifespan is represented affects the timing of simulated successional processes.

**Initialization**: before the first timestep, a starting population is generated by placing age-0/age-1 cohorts of every PFG into each cell, with abundance sampled from a uniform [0, 100] distribution. These cohorts are then immediately filtered for environmental suitability — following FATE-HD terminology (Boulangeat, 2014; Boulangeat et al., 2023), soil-depth suitability comes from the habitat-suitability module and light-condition suitability from the light module. Individuals failing the soil-depth requirement die immediately. For light, 0-year-olds are checked against the germinant tolerance in the light of stratum 0, and 1-year-olds against the immature tolerance (or the mature tolerance, if maturity is reached at age 1) in the light of stratum 1; those that do not tolerate it die immediately. Unlike the original model, no warm-up timesteps are discarded — all timesteps are included in the output from the start.

Within each timestep, in fixed sequence, per cell:

0. **Disturbances** — if the disturbance module is active (`DoDisturbance`), disturbances are applied first.
1. **Survival check** — plants outside their fundamental niche under the previous timestep's light conditions die. Non-mature plants (including 0-year-olds) are checked against the immature tolerance, mature plants against the mature tolerance. Immature plants in a cohort that also contains mature plants are not checked (see *Differences to FATE-HD*).
2. **Ageing and stratum transitions** — survivors age by one year; those exceeding lifespan die; others may shift to higher strata.
3. **Light update** — light conditions are recalculated from the current canopy structure, including the static architectural shading filter, if used.
4. **Germination** — `MaxAbund` caps the seeds potentially able to germinate. Seeds dispersed in the previous timestep plus the existing seed pool are filtered by `LightActiveGerm` (proportion able to germinate under the current stratum-0 light condition) to become "activated." Activated seeds then pass a light filter (the germinant tolerance for the light in stratum 0), a soil-depth suitability filter and a density-dependence filter (current total abundance < `MaxAbund + ImmSize × MaxAbund`); seeds passing all three establish a new age-0 cohort. Activated seeds failing a filter are permanently lost; seeds that were not activated go back to the seed pool.
5. **Seed pool ageing** — remaining soil seeds age and decline per the seed-pool decay rate.
6. **Seed production** — mature plants produce propagules proportional to abundance and `PotentialFecundity`.
7. **Dispersal** — new seeds plus any background seed rain are pooled and randomly redistributed across all cells before the next timestep. These enter each cell's seed pool as in step 4 the following timestep.

**Model stochasticity**: the model contains two stochastic processes: random sampling of abundance values for the starting population at initialization, and random distribution of propagules across the raster during dispersal. Both processes were checked for their effect on model outputs by comparing multiple replicate runs of the same scenario; differences between individual runs did not translate into meaningful differences in long-term community composition.

<p align="center">
<img src="figures/Picture5.png" alt="Stochasticity robustness" width="700">
</p>

*Figure 7. Example check of model robustness against stochasticity, comparing multiple replicate runs of the same scenario. Each thin line shows the abundance trajectory of a single PFG over time in one replicate run; the dashed line is the mean abundance across all replicates. Run-to-run differences in individual trajectories do not translate into long-term differences in community composition. Reproduced from Windorfer et al. (in preparation).*

<p align="center">
<img src="figures/Picture6.png" alt="Model process flowchart" width="600">
</p>

*Figure 8. Flowchart of plant community dynamics within each cell at every timestep. (1) Survival check. (2) Ageing and stratum transitions. (3) Light update. (4) Germination — activated seeds pass a soil-depth suitability filter and a density-dependence filter; those passing both establish a new age-0 cohort. (5) Seed pool ageing. (6) Seed production by mature plants. (7) New seeds and any background seed rain are pooled and redistributed before the next timestep. Reproduced from Windorfer et al. (in preparation).*

## Differences to FATE-HD (RFate 1.4.1)

A direct comparison with RFate 1.4.1 (same inputs, one unshaded cell) showed that the core mechanics — light calculation per stratum, growth through the strata, carrying capacity — work the same way in both models. The remaining differences lie in a few rules:

- **Seed input while seeding**: FATE gives each PFG max(seeding input, seed rain) and skips dispersal, so the plants' own seeds are not used while seeding is active; this model adds the regional seeds to the plants' own seeds. This is the largest difference.
- **Light mortality of 0-year-olds**: FATE uses the germinant tolerance, this model the immature tolerance.
- **Light check at recruitment**: always on in this model; in FATE it can be switched off (`LIGHT_RECRUITMENT`).
- **Immature plants in mixed cohorts**: FATE checks them for light mortality; this model does not.

## Model Output

The model outputs PFG abundance values per stratum for every timestep listed in `SaveYears`, exported as a CSV file (`biomass_stratum.csv`; year 0 = the state after the first annual timestep, see *Output from timestep 0*). These values can be aggregated downstream to calculate:

- **Alpha diversity** (richness, evenness) within individual cells
- **Gamma diversity** across the entire simulated area
- **Beta diversity**, e.g. as Whittaker's multiplicative beta (gamma ÷ mean alpha), and the number of unique community assemblages (distinct PFG combinations per cell); composition can also be visualized via ordination methods such as NMDS
- **Temporal trajectories** of community composition and succession

## Analyse Model Output

Please see the supplementary material of Windorfer et al (in preparation). 
For example the folder `analysis_pipeline/02_parametrization_model` contains examples in make_plots.Rmd on how to visualize the plant model output and visualize abundance values across time.  

## How to Run the Model

For instructions on how to run the model, please refer to the README of the predecessor model at https://gitlab.com/ecolopes-team/plantmodel — running this model works the same way. Note that, unlike the original model, this version requires `MaxAbund` to be provided as a direct numerical value in the PFG definition file (see *MaxAbund as a per-PFG numeric value* above).

A prebuilt Linux executable is included as `out/Model_Linux_1.0.2`. From the repository folder you can run, for example, a forest fringe community (see Windorfer et al. in preparation) simulated in two cells:

```
./out/Model_Linux_1.0.2 -f IN/controlfile_forest_fringe.json -w run_model/IN/example_runs_grassland_and_forest_fringe/
```

Or the grassland community:

```
./out/Model_Linux_1.0.2 -f IN/controlfile_grassland.json -w run_model/IN/example_runs_grassland_and_forest_fringe/
```

`-w` is the working directory; the paths in the control file (`InputDir`, `SaveDir`) are relative to it. The output is written to `OUT/forest_fringe_test/` and `OUT/grassland_test/` in that folder.

## Notes for Users

### Terminal output / verbose logging

This version produces verbose terminal output tracking each cohort through the model at every timestep. This was intentionally added for debugging and model exploration purposes and is useful for verifying model behavior. If runtime speed is a priority, these lines can be commented out — they have no effect on model outputs. All verbose output lines are marked with the comment `//checking` and can be found by searching for this tag in the model code.

## References

- Boulangeat, I., Georges, D., & Thuiller, W. (2014). FATE-HD: A spatially and temporally explicit integrated model for predicting vegetation structure and diversity at regional scale. *Global Change Biology*, 20(7), 2368–2378. https://doi.org/10.1111/gcb.12466
- Boulangeat, I., Georges, D., Guéguen, M., & Thuiller, W. (2023). *RFate: Vegetation modelling with FATE*. https://leca-dev.github.io/RFate/index.html
- Joschinski, J., Boulangeat, I., Calbi, M., Hauck, T. E., Vogler, V., & Mimet, A. (2024). The ECOLOPES Plant Model: A high-resolution model to simulate plant community dynamics in cities and other human-dominated and managed environments. *bioRxiv*. https://doi.org/10.1101/2024.09.23.614561
