# Plant Community Model

> **Looking for the scripts and data of Windorfer et al. (in prep.)?**
> Start with [`analysis_pipeline/README.md`](analysis_pipeline/README.md). It explains which scripts to run in which order, which data are included, and which parts cannot be re-run because they depend on unpublished data. The README you are reading describes the plant community model itself.

This document describes the plant community model used in Windorfer et al. (in preparation). For an extensive description of the underlying model see Windorfer et al. (in preparation) and the original model (The Ecolopes Plant Model) description and supplementary material in Joschinski et al. (2024); git: https://gitlab.com/ecolopes-team/plantmodel. 

Joschinski, J., Boulangeat, I., Calbi, M., Hauck, T. E., Vogler, V., & Mimet, A. (2024). The ECOLOPES PLANT MODEL: a high-resolution model to simulate plant community dynamics in cities and other human-dominated and managed environments. bioRxiv, 2024-09.

This model is based on: Isabelle, B., Damien, G., & Wilfried, T. (2014). FATE‐HD: a spatially and temporally explicit integrated model for predicting vegetation structure and diversity at regional scale. Global change biology, 20(7), 2368-2378.

This README describes the model and focuses on (1) the changes introduced relative to the original model, (2) the model's parameters and inputs, (3) an overview of the processes governing plant community development, and (4) instructions for running the model.


## Contents of this repository

- **The plant community model** (C++ source in `src/` and `include/`, example runs in `run_model/`), described in this README.
- **The analysis pipeline** of Windorfer et al. (in prep.) in [`analysis_pipeline/`](analysis_pipeline/README.md): PFG parametrization, model calibration, building-envelope optimization, the plant model simulations and the diversity analysis.
- The version of the code used for the submitted manuscript is tagged `v1.0-submission`.

## Model Summary

This model extends the ECOLOPES Plant Model (Joschinski, 2022), itself derived from FATE-HD (Boulangeat, 2014). It is an individual-based, spatially explicit model that simulates plant functional group (PFG) dynamics across years in environments characterized by spatially heterogeneous soil depth and shading. While developed for building envelopes, the model generalizes to any system where these two gradients structure plant communities — e.g., cliffs or mountain habitats.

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

$$
\text{Filter\_Abundance} =
\begin{cases}
\dfrac{s}{1/3} \times LT_{medium}, & 0 \le s \le 1/3 \\[6pt]
LT_{medium} + \dfrac{s - 1/3}{1/3} \times (LT_{low} - LT_{medium}), & 1/3 < s \le 2/3 \\[6pt]
LT_{low} + \dfrac{s - 2/3}{1/3} \times LT_{medium}, & 2/3 < s \le 1
\end{cases}
$$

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

The original model runs five warm-up timesteps after initialization that are not saved, so the recorded simulation begins with a more developed age structure. Here, all timesteps are saved beginning immediately after initialization — appropriate since the soil depth/shade filtering above already ensures a locally realistic starting community.

### Carrying capacity calculation

`MaxAbund` is now compared against total abundance summed **across all strata**, rather than only the first stratum as in the original model.

### MaxAbund as a per-PFG numeric value

In the original model, `MaxAbund` was categorical (low/medium/high) with one global value per category. Here it is a direct numerical value per PFG, derived from PFG size. This change was subsequently also adopted in the RFate version of FATE-HD (pers. comm., Maya Guéguen).

### Resolving period-cycling behavior

Joschinski et al. (2024) describe period-cycling behavior in plant abundance values, attributing it to downscaling from the FATE-HD cell resolution (100 × 100 m²) to 1 × 1 m² — at this scale, abundance values across strata for larger plants no longer represent distinct age cohorts but different physical parts of the same individual — and to abrupt shifts in light conditions following canopy-plant death. Comparing FATE-HD with the ECOLOPES implementation, we identified an additional, correctable source: the trait `PotentialFecundity` had been scaled incorrectly. In FATE-HD (via RFate), potential fecundity is computed via a hard-coded formula that was not transferred to the ECOLOPES Plant Model. Reintroducing this original calculation (see below) resolves the unrealistic cycling.

## Model Inputs

### Per-cell parameters

Each grid cell in the model requires the following inputs:

- **Soil depth (cm)**: habitat suitability/survival constraint per PFG. Can take any user-defined value.
- **Architectural shading (%)**: translated into an equivalent canopy effect and integrated into the light environment (see above).
- **Soil class**: substrate type. PFGs intolerant of a cell's soil class cannot germinate there, and initialization-placed plants die immediately if intolerant. If a single, uniform soil class is assigned across all cells, this parameter does not differentiate among PFGs.

Rather than simulating every cell of a large raster individually, it is often more efficient to simulate a representative lookup table of soil-depth × shading combinations once, then assign each cell in the raster to the matching entry in that table according to its own soil-depth–shading combination. This approach — used, for example, in an architectural context by Vogler et al. (2025) and in Windorfer et al. (in preparation) — can substantially reduce computation time when many cells share the same environmental conditions.

Model outputs are generally robust to stochastic variation arising from the random initial cohort placement and random seed dispersal (see *Model stochasticity* below); users working with a new PFG set or parameterization may wish to confirm this with a small number of replicate runs before relying on single-run outputs.

### PFG parameters (per simulation)

Trait-based characteristics including shade tolerance (`LightTolerance`), soil-depth requirement (`DepthReq`), life-history traits (`Maturity`, `LifeSpan`, `StrataChangeAge`), competitive effects (`ShadeFactor`, `MaxAbund`, `ImmSize`), and `PotentialFecundity`. Also required: `LightActiveGermination`, the proportion of seeds that can enter the density-dependence check.

### Global parameters (per simulation)

| Parameter | Description |
|---|---|
| `SimulDuration`, `SaveYears` | Number of timesteps to simulate, and which of these to save to output. Choose a duration long enough to capture the successional dynamics relevant to your question. |
| `LightThreshMedium`, `LightThreshLow` | Determine the light condition per stratum. The cumulative canopy effect (sum of abundance × `ShadeFactor` across higher-stratum PFGs, plus the architectural shading filter, if used) is compared against these thresholds: below `LightThreshMedium` → high light; between the two → medium; above `LightThreshLow` → low. See `S2.3` in Windorfer et al. (in preparation) for one example of how these can be calibrated. |
| `NoStrata`, `StrataHeight` | Any number of strata is supported; the number and their height limits are user-defined via the PFG classification supplied. Used only during PFG parametrization (to derive `StrataChangeAge`), not during simulation itself, unless angled light is active (see `LightAngle` below). |
| `SeedingInput` | Background seed rain added at every timestep for the full simulation, allowing PFGs to re-establish after local extinction. Differs from the original FATE-HD implementation, where seed rain applies only during spin-up; here it remains active throughout, representing continuous propagule input from the surrounding landscape or from human reintroduction (e.g., replanting). A commonly used default is 100 seeds/cell/timestep, following the RFate manual (Boulangeat et al., 2023). |
| `LightAngle` | Defines the angle at which light enters a cell, for calculating light intercepted by plants in adjacent cells. Not fully implemented in the original model (Joschinski et al., 2024); if unused, light is assumed to fall vertically onto all cells (90°). External shading from building or terrain geometry can instead be captured entirely via the architectural shading input, without geometric ray-casting. |
| Disturbance module | Supports user-defined disturbances (mowing, pruning, herbivory), which can be enabled or disabled as needed. |

## Model Entities

Model entities represent **cohorts** — local stands of plants of the same age group, tracked per PFG within each cell. Each cohort corresponds to the canopy contribution of that age group within a given stratum.

**Initialization**: each cell receives randomly assigned cohort sizes for age-0 and age-1 individuals of every PFG, drawn from a uniform distribution between 0 and 100.

**Abundance proxy**: "Abundance" is a proxy rather than a literal individual count — conceptually between individual number and plant size, following FATE-HD/ECOLOPES conventions. It should be interpreted only in relative terms. For immature plants, abundance = cohort size × `ImmSize`; for mature plants, abundance = cohort size. Multiplied by `LightShadeFactor`, it expresses a PFG's light-interception potential, compared against light thresholds to determine shade conditions below — the basis of facilitation and competition in the model.

### PFG-specific parameters

- **`LightTolerance`** (shade tolerance): suitability of each shade condition (low/medium/high) for germination, immature growth, and mature survival. Given as a nested array of four life stages [seed, germinant, immature, mature] × tolerance for [low, medium, high]; the seed-stage entry is required by the data structure but ignored by the model — only germinant, immature, and mature tolerances are used.
- **`LightActiveGerm`**: proportion of available seeds activated (eligible for the density-dependence check) under a given light condition. Ideally specified per PFG and light condition, allowing light availability to modulate recruitment independently of the binary light-tolerance filter. The parameter is passed through a `DoubleToFract()` function that maps a decimal value in [0, 1] to a discrete fraction (0%, 10%, ..., 90%, 100%); values ≥ 1.0 all map to 100%. Note: the test file provided by Joschinski et al. (2024) (`plant-mod/tests/IN/fullPFG.json`) supplied integer enum indices rather than the required [0,1] decimal input, causing all values to map to 100%. In Windorfer et al. (in preparation), this same effective behavior was retained: `LightActiveGermination` was fixed at 100% for all PFGs and light conditions, with germination still gated by each PFG's `LightTolerance` filter. Users working with their own parameterization should provide decimal values in [0, 1] if fine-grained control over this parameter is desired.
- **`DepthReq`**: minimum soil depth (cm) for survival; plants survive when depth exactly matches the requirement. If unmet, seeds cannot germinate.
- **`StrataChangeAge`, `MaxStratum`**: age (years) at which a PFG transitions to the next stratum (one value per transition; a very large value indicates the transition is never reached within the simulated time horizon — plants shift canopy representation without further physiological growth), and the maximum stratum reachable. Can be derived via the RFate package.
- **`LifeSpan`**: maximum age before mortality (dies at `LifeSpan + 1`).
- **`PotentialFecundity`, `Maturity`**: `Maturity` sets the onset of reproduction; mature plants produce seeds every timestep, randomly distributed and accumulated in a `SeedMap`. Seeds produced by a PFG in a cell = abundance of mature cohorts × `PotentialFecundity`. Since ECOLOPES does not itself prescribe how to derive `PotentialFecundity`, we recommend the original FATE-HD convention (Boulangeat et al., 2014): `PotentialFecundity = 1 / (LifeSpan − Maturity)` per PFG, so populations can renew without artificial reproductive constraints.
- **`MaxAbund`, `ImmSize`**: `MaxAbund` is the maximum total abundance (summed across strata) at which recruitment can occur, per PFG; `ImmSize` is the relative size of immature vs. mature individuals. Germination requires current abundance < `MaxAbund + ImmSize × MaxAbund`. Carrying capacity is thus defined per PFG, with no space competition between PFGs. Note `MaxAbund` is not a strict cap — abundance can exceed it once germination has occurred in a prior timestep.
- **`ShadeFactor`**: how much shade a PFG casts; multiplied by abundance to derive canopy effect, which determines light conditions in strata below.
- **`PoolL`**: controls seed-pool decay rate per aging step. Decay fraction: `decRate = 1/(PoolL + 1)`; applied as $m_{Size} = \lfloor m_{Size} - decRate \cdot m_{Size} \rfloor$.
- **`soilTol`**: tolerance to a cell's soil class; intolerant PFGs cannot germinate (or die, if initialization-placed). Not an active filter if a single, uniform soil class is used across all cells.

## Model Processes

The model runs in discrete annual timesteps. The precision with which PFG lifespan is represented affects the timing of simulated successional processes.

**Initialization**: before the first timestep, a starting population is generated by placing age-0/age-1 cohorts of every PFG into each cell, with abundance sampled from a uniform [0, 100] distribution. These cohorts are then immediately filtered for environmental suitability — following FATE-HD terminology (Boulangeat, 2014; Boulangeat et al., 2023), soil-depth suitability comes from the habitat-suitability module and light-condition suitability from the light module. Individuals failing soil depth or shading requirements at the germinant stage (or mature stage, if maturity is reached at age 1) die immediately. Unlike the original model, no warm-up timesteps are discarded — all timesteps are included in the output from the start.

Within each timestep, in fixed sequence, per cell:

1. **Survival check** — plants outside their fundamental niche under the previous timestep's light conditions die.
2. **Ageing and stratum transitions** — survivors age by one year; those exceeding lifespan die; others may shift to higher strata.
3. **Light update** — light conditions are recalculated from the current canopy structure, including the static architectural shading filter, if used.
4. **Germination** — `MaxAbund` caps the seeds potentially able to germinate. Seeds dispersed in the previous timestep plus the existing seed pool are filtered by `LightActiveGermination` (proportion able to germinate under the current stratum-0 light condition) to become "activated." Activated seeds then pass a soil-depth suitability filter and a density-dependence filter (current total abundance < `MaxAbund + ImmSize × MaxAbund`); seeds passing both establish a new age-0 cohort. Seeds failing either filter are permanently lost from the pool.
5. **Seed pool ageing** — remaining soil seeds age and decline per the seed-pool decay rate.
6. **Seed production** — mature plants produce propagules proportional to abundance and `PotentialFecundity`.
7. **Dispersal** — new seeds plus any background seed rain are pooled and randomly redistributed across all cells before the next timestep. These enter each cell's seed pool as in step 4 the following timestep.

**Model stochasticity**: the model contains two stochastic processes: random sampling of abundance values for the starting population at initialization, and random distribution of propagules across the raster during dispersal. Both processes were checked for their effect on model outputs by comparing multiple replicate runs of the same scenario; differences between individual runs did not translate into meaningful differences in long-term community composition.

<p align="center">
<img src="figures/Picture5.png" alt="Stochasticity robustness" width="700">
</p>

*Figure 5. Example check of model robustness against stochasticity, comparing multiple replicate runs of the same scenario. Each thin line shows the abundance trajectory of a single PFG over time in one replicate run; the dashed line is the mean abundance across all replicates. Run-to-run differences in individual trajectories do not translate into long-term differences in community composition. Reproduced from Windorfer et al. (in preparation).*

<p align="center">
<img src="figures/Picture6.png" alt="Model process flowchart" width="600">
</p>

*Figure 6. Flowchart of plant community dynamics within each cell at every timestep. (1) Survival check. (2) Ageing and stratum transitions. (3) Light update. (4) Germination — activated seeds pass a soil-depth suitability filter and a density-dependence filter; those passing both establish a new age-0 cohort. (5) Seed pool ageing. (6) Seed production by mature plants. (7) New seeds and any background seed rain are pooled and redistributed before the next timestep. Reproduced from Windorfer et al. (in preparation).*

## Model Output

The model outputs PFG abundance values per stratum at every timestep, exported as CSV files (timestep 0 = initialization state). These values can be aggregated downstream to calculate:

- **Alpha diversity** (richness, evenness) within individual cells
- **Gamma diversity** across the entire simulated area
- **Beta diversity**, e.g. as Whittaker's multiplicative beta (gamma ÷ mean alpha), and the number of unique community assemblages (distinct PFG combinations per cell); composition can also be visualized via ordination methods such as NMDS
- **Temporal trajectories** of community composition and succession

## Analyse Model Output

Please see the supplementary material of Windorfer et al (in preparation). 
For example the folder `analysis_pipeline/02_parametrization_model` contains examples in make_plots.Rmd on how to visualize the plant model output and visualize abundance values across time.  

## How to Run the Model

For instructions on how to run the model, please refer to the README of the predecessor model at https://gitlab.com/ecolopes-team/plantmodel — running this model works the same way. Note that, unlike the original model, this version requires `MaxAbund` to be provided as a direct numerical value in the PFG definition file (see *MaxAbund as a per-PFG numeric value* above).

After building the executable you can run as example: 

cd ~/plant-mod
./out/Model_Linux_1.0.2 -f IN/controlfile_forest_fringe.json -w /home/haussperling/plant-mod/run_model/IN/example_runs_grassland_and_forest_fringe/

This is a forest fringe community (see Windorfer et al. in preparation) simulated in two cells. 

Or as an example you can run the model for the grassland: 

cd ~/plant-mod
./out/Model_Linux_1.0.2 -f IN/controlfile_grassland.json -w /home/haussperling/plant-mod/run_model/IN/example_runs_grassland_and_forest_fringe/

## Notes for Users

### Terminal output / verbose logging

This version produces verbose terminal output tracking each cohort through the model at every timestep. This was intentionally added for debugging and model exploration purposes and is useful for verifying model behavior. If runtime speed is a priority, these lines can be commented out — they have no effect on model outputs. All verbose output lines are marked with the comment `//checking` and can be found by searching for this tag in the model code.

## References

- Boulangeat, I. (2014). FATE-HD: A spatially and temporally explicit integrated model for predicting vegetation structure and diversity at regional scale. *Global Change Biology*, 20(7), 2368–2378. https://doi.org/10.1111/gcb.12466
- Boulangeat, I., Georges, D., Guéguen, M., & Thuiller, W. (2023). *RFate: Vegetation modelling with FATE*. https://leca-dev.github.io/RFate/index.html
- Joschinski, J., Boulangeat, I., Calbi, M., Hauck, T. E., Vogler, V., & Mimet, A. (2024). The ECOLOPES Plant Model: A high-resolution model to simulate plant community dynamics in cities and other human-dominated and managed environments. *bioRxiv*. https://doi.org/10.1101/2024.09.23.614561
