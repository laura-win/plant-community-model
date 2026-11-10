# Plant Community Model

This document describes the plant community model used in Windorfer et al. (in preparation). For an extensive description of the underlying model see Windorfer et al. (in preparation) and the original model (The Ecolopes Plant Model) description and supplementary material in Joschinski et al. (2024); git: https://gitlab.com/ecolopes-team/plantmodel. 

Joschinski, J., Boulangeat, I., Calbi, M., Hauck, T. E., Vogler, V., & Mimet, A. (2024). The ECOLOPES PLANT MODEL: a high-resolution model to simulate plant community dynamics in cities and other human-dominated and managed environments. bioRxiv, 2024-09.

This model is based on: Isabelle, B., Damien, G., & Wilfried, T. (2014). FATE‐HD: a spatially and temporally explicit integrated model for predicting vegetation structure and diversity at regional scale. Global change biology, 20(7), 2368-2378.

This README focuses on (1) the changes introduced relative to the original model, (2) the model's parameters and inputs, (3) an overview of the processes governing plant community development, (4) instructions for running the model, and (5) the analysis pipeline used in Windorfer et al. (in preparation).


## Contents of this repository

- **The plant community model** (C++ source in `src/`, `include/`; example runs in `run_model/`) — described in the sections below, from *Model Summary* to *How to Run the Model*.
- **The analysis pipeline** of Windorfer et al. (in prep.) in `analysis_pipeline/` — PFG parametrization, model calibration, building-envelope optimization, the plant model simulations and the diversity analysis; see [*Analysis Pipeline*](#analysis-pipeline-windorfer-et-al-in-prep) below.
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

## Analysis Pipeline (Windorfer et al., in prep.)

The folder `analysis_pipeline/` contains the scripts, model input files and data underlying Windorfer et al. (in prep.). It documents the pipeline used to:

1. extract and parameterize Plant Functional Groups (PFGs) for two EUNIS habitat types (R13 grassland, R51 forest fringe; T19 forest used in the model parametrization),
2. calibrate the plant model,
3. run multi-objective optimization of building envelope designs in Rhino/Grasshopper,
4. simulate vegetation outcomes with the plant community model across all possible shading and soil-depth values,
5. analyze alpha, beta and gamma diversity across the Pareto-front designs of the different optimization runs.

All paths in this section are relative to `analysis_pipeline/`.

---

### Data availability and where to start

| Stage | Can be re-run with the files in this repository? |
|---|---|
| 1 PFG parametrization | **Partly.** Scripts 1, 2, 4 and 5 need unpublished PFG data (Culshaw & Calbi, in prep.). The scripts are included to document the method; their outputs that are used downstream are provided. |
| 2 Model calibration | Yes (analysis of the provided calibration output). |
| 3 Optimization | Yes, in Rhino/Grasshopper (see Stage 3 for the plugins). |
| 4 Plant model simulation | Yes. The complete model input is provided. The raw model output (`biomass_stratum.csv`, 2.3 GB) is archived separately on Zenodo: **[DOI to be added]**. The processed output used in Stage 5 is provided. |
| 5 Diversity analysis | Yes. |

**The final PFG parameters used in all simulations** are in
`04_plant_model_simulation/inputs/parameters_after_grenoble_january_potentail_fecundity_calculated_mean.csv` (30 PFGs) and, in the exact format read by the model, in `04_plant_model_simulation/raster/R13_raster/IN/` and `raster/R51_raster/IN/` (`PFGs_R13_…JSON`, `PFGs_R51_…JSON`, `PFGs_T19_…JSON`).

**To start**, run any script of Stage 2–5 with its own folder as working directory (knitting an `.Rmd` does this automatically). All paths are relative; no local path has to be set.

---

### Repository structure

```
01_parametrization_and_pfg_extraction/
02_parametrization_model/
03_optimization_grasshopper/
04_plant_model_simulation/
05_diversity_analysis/
```

---

### Stage 1 — PFG parametrization
`01_parametrization_and_pfg_extraction/`

> **Third-party data, not included:**
> - **PFG classification data**, to be published in Culshaw & Calbi (in prep.): `pl_tr_soil_PFGS2_05_7_24.csv` (species trait table, used by script 1) and `PFG2smeanmodePA_08_07_24.csv` (PFG trait table, used by script 2). The PFG classification is based on Calbi, M., Boenisch, G., Boulangeat, I., Bunker, D., Catford, J. A., Changenet, A., … & Roccotiello, E. (2024). A novel framework to generate plant functional groups for ecological modelling. *Ecological Indicators*, 166, 112370. Intermediate files derived from these tables (`Parametrization_folder/`, `eunis_with_species_names_TPL.rds`, `species_in_PFGs_with_trait_names.csv` etc.) are therefore not included either.
> - **EUNIS habitat reference table**: Chytrý, M., Tichý, L., Hennekens, S. M., Knollová, I., Janssen, J. A., Rodwell, J. S., … & Schaminée, J. H. (2020). EUNIS Habitat Classification: Expert system, characteristic species combinations and distribution maps of European habitats. *Applied Vegetation Science*, 23(4), 648–675. Download `Characteristic-species-combinations-EUNIS-habitats-2021-06-01.xlsx` from https://doi.org/10.5281/zenodo.3841729.
> - **TPL/WFO taxonomic backbone**: Zhang, J. & Qian, H. (2023). U.Taxonstand: An R package for standardizing scientific names of plants and animals. *Plant Diversity*, 45(1), 1–5. https://doi.org/10.1016/j.pld.2022.09.001. Download `Plants_TPL_database_part1.xlsx`, `part2.xlsx` and `part3.xlsx` from https://github.com/nameMatch/Database (folder `Plants_TPL`) into a folder `UTaxonstand/` inside this stage folder.

#### Run order

The scripts depend on each other's outputs and were run in this order:

1. `extract_PFGs_cleaned_version_2.Rmd`
2. `Parametrization_default_values.Rmd`
3. `extract_PFGs_cleaned_version_T19.Rmd`
4. `Parametrization_try_out_max_shading.Rmd`
5. `Parametrization_after_grenoble_january_2024_combine_PFGs_R13_R51_T19_mean.Rmd`

**1. `extract_PFGs_cleaned_version_2.Rmd`**
Maps the species of the EUNIS habitats R13 and R51 to the PFG classification, including taxonomic standardization via TPL/U.Taxonstand and adding the species of *Taraxacum* sect. *Erythrosperma* to the species pool.
Inputs: EUNIS table, `pl_tr_soil_PFGS2_05_7_24.csv`, U.Taxonstand files.
Outputs: `eunis_with_species_names_TPL.rds` (not included, contains PFG traits); `eunis_species_R13_printing.csv`, `eunis_species_R51_printing.csv` (included).

**2. `Parametrization_default_values.Rmd`**
Runs the default parametrization via PreFATE: the categorical trait values of the PFG classification are translated into numerical values, and model parameters are derived either directly from the trait values or with the RFate package (Boulangeat, I., Georges, D., Guéguen, M., & Thuiller, W. (2023). RFate: Vegetation modelling with FATE. https://leca-dev.github.io/RFate/index.html).
Input: `PFG2smeanmodePA_08_07_24.csv`.
Output: `Parametrization_folder/*_after_default_parametrization.Rds` (not included). These default parameters are not used directly in the simulations; they are revised in script 5.

**3. `extract_PFGs_cleaned_version_T19.Rmd`**
Same extraction as script 1 for the forest community (T19).
Input: `eunis_with_species_names_TPL.rds`. Output: `eunis_species_T19.Rds` (included).

**4. `Parametrization_try_out_max_shading.Rmd`**
Calibration of the PFG traits: derives size-based trait values and compares shading-factor/MaxAbund parametrization options; about 30 diagnostic plots (`traits_and_parameters/`, not included) were used to choose the size trait from which MaxAbund, ShadeFactor and ImmSize are derived.
Output: `Parametrization_folder/PFGdata_modify.Rds` (not included).

**5. `Parametrization_after_grenoble_january_2024_combine_PFGs_R13_R51_T19_mean.Rmd`**
The final, habitat-specific parametrization used in the paper, following a workshop in Grenoble.
Outputs included here: the habitat-specific PFG lists `pfg_R13/R51/T19_after_grenoble_january_succession_specific.csv/.Rds` and `species_per_pfg_for_manuscript_1.csv`. For the final PFG parameters, see "Data availability" above.

---

### Stage 2 — Plant model calibration
`02_parametrization_model/`

`find_lf_default.rds` contains the plant model output of the calibration runs, in which the three communities — grassland (R13), forest fringe (R51) and forest (T19) — are run together in one cell with sufficient soil depth and no external shade. The runs differ in one global model parameter: the light thresholds, which control the effect of plant and architectural shade on the light conditions the plants experience.

`make_plots.Rmd` analyzes and plots the calibration runs (reads `find_lf_default.rds` and the PFG lists from Stage 1). It needs a lot of memory: the large facet plot (40 × 10 inches) did not complete with 8 GB of RAM.

`batch_plant_model_R13_R51_T19_0` is the SLURM script used to run the calibration simulations on the HPC (see "HPC scripts" below).

---

### Stage 3 — Optimization (Rhino/Grasshopper)
`03_optimization_grasshopper/`

- Rhino model: `rhino_file.3dm`
- Grasshopper definitions:
  - `only_plants_optimization.gh` (optimization with plant KPIs only)
  - `only_human_optimization.gh` (optimization with human KPIs only)
  - `combined_human_plants_optimization.gh` (optimization with both human and plant KPIs)
- Required Grasshopper plugin: Wallacei (NSGA-II). <!-- TODO: list any further plugins -->
- Output sets, one per optimization run (NSGA-II via Wallacei):
  - `only_plants_optimization/` — `all_alternatives_plant.xlsx` (KPIs and design variables of all Pareto-front designs), `all_alternatives_across_generations_plant.xlsx` (KPIs and design variables of all NSGA-II-surviving solutions per generation), one `alternative_49_<n>_metadata.xlsx` per design alternative (per-cell shading and soil-depth values; `dep` in metres), and `soil_depth_animation/` (images of the designs)
  - `only_human_optimization/` — same structure (`all_alternatives_all_generations_plant.xlsx` for the generations)
  - `combined_human_plants_optimization/` — same structure

---

### Stage 4 — Plant model simulation (lookup table across all shading and depth values)
`04_plant_model_simulation/`

The plant model was run once per habitat on a raster that contains every combination of shading (0–1 in steps of 0.01) and soil depth (0, 10, 25, 50, 100 cm), one cell per combination (505 cells). The results serve as a lookup table for the cells of the building designs.

**Model input (complete, as used for the paper):** `raster/R13_raster/IN/` and `raster/R51_raster/IN/` — control file, PFG JSONs, `raster.json`/`raster.csv` (shading and depth per cell), `mask_raster.json` (size and extent of the raster), and the empty files `disturbances_empty.json` (no disturbance such as herbivory is modelled) and `management_empty.json` (no management such as mowing is simulated), which the model requires. To re-run the model, use these `IN/` folders directly.

`create_inputs_mod_for_plantmodel_v_1_0_2_raster.Rmd` (raster files) and `create_controlfiles_for_plantmodel_v_1_0_2_paper_1_raster.Rmd` (control files) document how the `IN/` files were generated; they do not need to be re-run. Re-running them reproduces the provided files.

**Model runs:** `batch_plant_model_R13_raster`, `batch_plant_model_R51_raster` (HPC). To run the model locally, see *How to Run the Model* above.

**Raw model output:** `raster/R13_raster/OUT/biomass_stratum.csv` and `raster/R51_raster/OUT/biomass_stratum.csv` (1.0 and 1.3 GB) are archived on Zenodo **[DOI to be added]**. Note: although the file is called "biomass", the values are relative abundance proxies between PFGs, not actual biomass.

**Processing:** `calculate_diversity_indices_raster-11-11-25.R` (run on the HPC with `batch_diversity_on_plant_model_raster`; paths are relative to the stage folder) reads the raw output and calculates local alpha diversity (Hill numbers) for every shading–depth combination over all time steps.

**Processed output (provided, used in Stage 5):** `outputs/R13_raster.Rds`, `outputs/R51_raster.Rds` (combined plant model output per habitat across all cells and time steps) and `outputs/hill_R13_raster.Rds`, `outputs/hill_R51_raster.Rds` (Hill-number alpha diversity).

These simulations were run at the Erlangen National High Performance Computing Center (NHR@FAU) of the Friedrich-Alexander-Universität Erlangen-Nürnberg (FAU) under the NHR project 80261.

---

### Stage 5 — Diversity analysis on the Pareto-front designs
`05_diversity_analysis/`

These scripts rank the Pareto-front designs of each optimization with TOPSIS and compute alpha, beta and gamma diversity for the designs, using the plant model lookup tables from Stage 4 (`outputs/R13_raster.Rds`, `R51_raster.Rds`, `hill_R13_raster.Rds`, `hill_R51_raster.Rds`), joined to each design's per-cell shading and soil-depth values from Stage 3. Building-parameter summaries, alpha/beta/gamma diversity tables and representative-design results are exported as Excel files into this folder. The figures of the main text and supplementary material are created in the scripts but not exported.

**Run order:** run `…combined_plant_and_human.Rmd` before `…plant.Rmd` (the plant script reads `combined_human_and_plants_results/*_community_types_mod.xlsx`). Both scripts write `average_alpha_all.xlsx`, `whittaker_beta_all.xlsx` and `gamma_all.xlsx` under the same names; the versions in this folder are those of the last script run.

- `diversity_and_building_characteristics_combined_plant_and_human.Rmd` — combined plant and human optimization
- `diversity_and_building_characteristics_plant.Rmd` — plant-only optimization
- `diversity_and_building_characteristics_human.Rmd` — human-only optimization (building characteristics only; the designs of this front contain no soil, so no diversity analysis is run)

#### Ordination (`ordination/`)

NMDS ordination of the plant community composition (PFG abundance per grid cell) across all design alternatives, run separately per habitat (R13 grassland, R51 forest fringe) and per optimization (plant-only vs. combined plant and human). Used to visualize compositional differentiation across the Pareto front and to test associations with shading and soil depth via `envfit`.

| NMDS + envfit | Plots | Habitat | Optimization |
|---|---|---|---|
| `beta_paper1_monoMDS_grassland_only_plant.R` | `…_grassland_only_plant_make_plots.R` | R13 | plant-only |
| `beta_paper1_monoMDS_forest_fringe_only_plant.R` | `…_forest_fringe_only_plant_make_plots.R` | R51 | plant-only |
| `beta_paper1_monoMDS_grassland.R` | `…_grassland_make_plots.R` | R13 | combined |
| `beta_paper1_monoMDS_forest_fringe.R` | `…_forest_fringe_make_plots.R` | R51 | combined |

The scripts were run on the HPC with the `batch_beta_paper1_*` files, from the `ordination/` folder. Inputs are read from `beta_paper1_input/`: `processed_plant_list.Rds`, `processed_equal_list.Rds` and `raster.csv` are included; **copy `R13_raster.Rds` and `R51_raster.Rds` from `04_plant_model_simulation/outputs/` into `beta_paper1_input/`** before running (identical files, not duplicated in the repository). The batch scripts move the results of each run into `beta_paper1_output/<run>/` (`equal_grassland`, `equal_forest_fringe`, `only_plant_grassland`, `only_plant_forest_fringe`), from where the plot scripts read them. Included per run: `scores_global.Rds`, `vectors_global.Rds`, `envfit_stats.Rds` and the plots; the full NMDS objects (`nmds_global.Rds`, 0.5–2 GB) are not included, as the plots and statistics do not need them. The terminal output of the NMDS runs (`beta_paper1_output/*.o<jobid>`) can be used to check convergence.

---

### Setup

- R (tested with R 4.3.3). Packages used across the pipeline: `cowplot`, `data.table`, `dplyr`, `forcats`, `GGally`, `ggbeeswarm`, `ggh4x`, `ggnewscale`, `ggplot2` (≥ 4.0 for `…combined_plant_and_human.Rmd`, which uses a secondary axis on a discrete scale), `ggrepel`, `gridExtra`, `Hmisc`, `jsonlite`, `knitr`, `magick`, `openxlsx`, `plot3D`, `purrr`, `RColorBrewer`, `readr`, `readxl`, `RFate`, `rgl`, `rlang`, `scales`, `slider`, `stringr`, `taxonlookup`, `tidyr`, `tidyverse`, `topsis`, `U.Taxonstand`, `vegan`, `viridis`, `WorldFlora`, `writexl`.
- All paths are relative: run (or knit) each script with its own folder as working directory.
- **Tested from a fresh copy of this repository (Nov 2026):** the Stage 4 `create_*` scripts reproduce the provided raster and control files; the three Stage 5 scripts run end to end and reproduce all exported Excel tables and `.Rds` results; `calculate_hill()` reproduces both provided Hill-number files from `outputs/R13_raster.Rds` and `outputs/R51_raster.Rds`; an ordination plot script runs with the provided files.

#### Checking the pipeline

`check_pipeline.R` runs all scripts that can run with the files in this repository, one after another, in a temporary copy of this folder, and compares every file they write with the file provided here. Run it from this folder: `Rscript check_pipeline.R` (options: `--nmds` to include the four NMDS runs, `--raw` to include `calculate_diversity…` once the raw output from Zenodo is in place, `--keep` to keep the temporary copy and logs). It writes a summary to `check_report.md`.

#### HPC scripts

The `batch_*` files are SLURM scripts for the NHR@FAU clusters. They use cluster-specific variables (`$HPCVAULT`, `$TMPDIR`) and a compiled plant model binary (`src/build/Model`); adapt them to your environment. All R scripts can also be run on a local machine.

---

### Changes in this repository version and known issues

The scripts are the versions used for the submitted manuscript. To make them run from this repository, only paths and file reads were changed; the analysis logic is unchanged. Every change is marked in the code with `NOTE (repository version)`:

- Absolute local paths were replaced by relative paths (`base_dir <- ".."`); duplicate chunk labels that stop knitting were renamed.
- Reads of files that are not included (because they contain unpublished third-party trait data) and whose objects are not used further were commented out.
- Stage 5 (combined and plant scripts): `LightShadeFactor` was originally joined from a Stage 1 table covering all PFGs of the classification. That table lacked the values for the five habitat-specific PFGs (`*_C`, `*_P`), which were therefore `NA`. The column is not used further in the analysis, so the results are unaffected; the repository version reads the final parameters from `04_plant_model_simulation/inputs/`.
- `calculate_diversity_indices_raster-11-11-25.R`: the line computing `hill_R51_raster` was missing in the script version used, although the object is saved. It was added; recomputing it reproduces the provided `hill_R51_raster.Rds` exactly.
- Combined script: the human-only design files were originally read from a subfolder `last_generation/`; the path now points to `only_human_optimization/`.

Known issues, kept as run for the paper and documented in the code (`NOTE (known issue …)`):

- **Raster cell 505:** `create_inputs_mod_for_plantmodel_v_1_0_2_raster.Rmd` wrote the last raster cell (shading 1.0, depth 100 cm) with shading 0.99. Since every shading value > 2/3 places all strata in the low-light class, 0.99 and 1.0 give identical light conditions; for R13 the outputs of all cells with shading 0.67–0.99 at 100 cm are identical, and for R51 they differ only by the run-to-run stochasticity that also occurs between two cells with identical input.
- **NMDS post-processing:** in the four NMDS scripts, `c()` was used where `postMDS()` was intended, so centering, PC rotation and half-change scaling were not applied. Stress, the ordination distances and the `envfit` r² and p-values are not affected; only the orientation and scale of the NMDS plots differ from a `postMDS()`-processed solution.

---

### Citation of the pipeline

If you use this pipeline or the modified plant model, please cite:

> Windorfer, L. et al. (in prep.). [Title]. 
> Windorfer, L. (2026). Plant community model and analysis pipeline (Version 1.1) [Computer software]. Zenodo. [DOI to be added]

## Notes for Users

### Terminal output / verbose logging

This version produces verbose terminal output tracking each cohort through the model at every timestep. This was intentionally added for debugging and model exploration purposes and is useful for verifying model behavior. If runtime speed is a priority, these lines can be commented out — they have no effect on model outputs. All verbose output lines are marked with the comment `//checking` and can be found by searching for this tag in the model code.

## References

- Boulangeat, I. (2014). FATE-HD: A spatially and temporally explicit integrated model for predicting vegetation structure and diversity at regional scale. *Global Change Biology*, 20(7), 2368–2378. https://doi.org/10.1111/gcb.12466
- Boulangeat, I., Georges, D., Guéguen, M., & Thuiller, W. (2023). *RFate: Vegetation modelling with FATE*. https://leca-dev.github.io/RFate/index.html
- Joschinski, J., Boulangeat, I., Calbi, M., Hauck, T. E., Vogler, V., & Mimet, A. (2024). The ECOLOPES Plant Model: A high-resolution model to simulate plant community dynamics in cities and other human-dominated and managed environments. *bioRxiv*. https://doi.org/10.1101/2024.09.23.614561
