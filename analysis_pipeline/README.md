# Plant Model — Analysis Pipeline

Scripts, model input files and data underlying Windorfer et al. (in prep.).

The plant community model itself is in the root of this repository (see the main `README.md`); its development history is on GitLab: https://gitlab.com/laura_win/plant-mod. The model is a modified fork of the ECOLOPES Plant Model (Joschinski et al., 2024).

Joschinski, J., Boulangeat, I., Calbi, M., Hauck, T. E., Vogler, V., & Mimet, A. (2024). The ECOLOPES PLANT MODEL: a high-resolution model to simulate plant community dynamics in cities and other human-dominated and managed environments. bioRxiv, 2024-09.

This folder documents the pipeline used to:

1. extract and parameterize Plant Functional Groups (PFGs) for two EUNIS habitat types (R13 grassland, R51 forest fringe; T19 forest used in the model parametrization),
2. calibrate the plant model,
3. run multi-objective optimization of building envelope designs in Rhino/Grasshopper,
4. simulate vegetation outcomes with the plant community model across all possible shading and soil-depth values,
5. analyze alpha, beta and gamma diversity across the Pareto-front designs of the different optimization runs.

---

## Data availability and where to start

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

## Repository structure

```
01_parametrization_and_pfg_extraction/
02_parametrization_model/
03_optimization_grasshopper/
04_plant_model_simulation/
05_diversity_analysis/
```

---

## Stage 1 — PFG parametrization
`01_parametrization_and_pfg_extraction/`

> **Third-party data, not included:**
> - **PFG classification data**, to be published in Culshaw & Calbi (in prep.): `pl_tr_soil_PFGS2_05_7_24.csv` (species trait table, used by script 1) and `PFG2smeanmodePA_08_07_24.csv` (PFG trait table, used by script 2). The PFG classification is based on Calbi, M., Boenisch, G., Boulangeat, I., Bunker, D., Catford, J. A., Changenet, A., … & Roccotiello, E. (2024). A novel framework to generate plant functional groups for ecological modelling. *Ecological Indicators*, 166, 112370. Intermediate files derived from these tables (`Parametrization_folder/`, `eunis_with_species_names_TPL.rds`, `species_in_PFGs_with_trait_names.csv` etc.) are therefore not included either.
> - **EUNIS habitat reference table**: Chytrý, M., Tichý, L., Hennekens, S. M., Knollová, I., Janssen, J. A., Rodwell, J. S., … & Schaminée, J. H. (2020). EUNIS Habitat Classification: Expert system, characteristic species combinations and distribution maps of European habitats. *Applied Vegetation Science*, 23(4), 648–675. Download `Characteristic-species-combinations-EUNIS-habitats-2021-06-01.xlsx` from https://doi.org/10.5281/zenodo.3841729.
> - **TPL/WFO taxonomic backbone**: Zhang, J. & Qian, H. (2023). U.Taxonstand: An R package for standardizing scientific names of plants and animals. *Plant Diversity*, 45(1), 1–5. https://doi.org/10.1016/j.pld.2022.09.001. Download `Plants_TPL_database_part1.xlsx`, `part2.xlsx` and `part3.xlsx` from https://github.com/nameMatch/Database (folder `Plants_TPL`) into a folder `UTaxonstand/` inside this stage folder.

### Run order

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

## Stage 2 — Plant model calibration
`02_parametrization_model/`

`find_lf_default.rds` contains the plant model output of the calibration runs, in which the three communities — grassland (R13), forest fringe (R51) and forest (T19) — are run together in one cell with sufficient soil depth and no external shade. The runs differ in one global model parameter: the light thresholds, which control the effect of plant and architectural shade on the light conditions the plants experience.

`make_plots.Rmd` analyzes and plots the calibration runs (reads `find_lf_default.rds` and the PFG lists from Stage 1). It needs a lot of memory: the large facet plot (40 × 10 inches) did not complete with 8 GB of RAM.

`batch_plant_model_R13_R51_T19_0` is the SLURM script used to run the calibration simulations on the HPC (see "HPC scripts" below).

---

## Stage 3 — Optimization (Rhino/Grasshopper)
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

## Stage 4 — Plant model simulation (lookup table across all shading and depth values)
`04_plant_model_simulation/`

The plant model was run once per habitat on a raster that contains every combination of shading (0–1 in steps of 0.01) and soil depth (0, 10, 25, 50, 100 cm), one cell per combination (505 cells). The results serve as a lookup table for the cells of the building designs.

**Model input (complete, as used for the paper):** `raster/R13_raster/IN/` and `raster/R51_raster/IN/` — control file, PFG JSONs, `raster.json`/`raster.csv` (shading and depth per cell), `mask_raster.json` (size and extent of the raster), and the empty files `disturbances_empty.json` (no disturbance such as herbivory is modelled) and `management_empty.json` (no management such as mowing is simulated), which the model requires. To re-run the model, use these `IN/` folders directly.

`create_inputs_mod_for_plantmodel_v_1_0_2_raster.Rmd` (raster files) and `create_controlfiles_for_plantmodel_v_1_0_2_paper_1_raster.Rmd` (control files) document how the `IN/` files were generated; they do not need to be re-run. Re-running them reproduces the provided files.

**Model runs:** `batch_plant_model_R13_raster`, `batch_plant_model_R51_raster` (HPC). To run the model locally, see the main `README.md` of this repository and the USER_GUIDE of the original model (https://gitlab.com/ecolopes-team/plantmodel).

**Raw model output:** `raster/R13_raster/OUT/biomass_stratum.csv` and `raster/R51_raster/OUT/biomass_stratum.csv` (1.0 and 1.3 GB) are archived on Zenodo **[DOI to be added]**. Note: although the file is called "biomass", the values are relative abundance proxies between PFGs, not actual biomass.

**Processing:** `calculate_diversity_indices_raster-11-11-25.R` (run on the HPC with `batch_diversity_on_plant_model_raster`; paths are relative to the stage folder) reads the raw output and calculates local alpha diversity (Hill numbers) for every shading–depth combination over all time steps.

**Processed output (provided, used in Stage 5):** `outputs/R13_raster.Rds`, `outputs/R51_raster.Rds` (combined plant model output per habitat across all cells and time steps) and `outputs/hill_R13_raster.Rds`, `outputs/hill_R51_raster.Rds` (Hill-number alpha diversity).

These simulations were run at the Erlangen National High Performance Computing Center (NHR@FAU) of the Friedrich-Alexander-Universität Erlangen-Nürnberg (FAU) under the NHR project 80261.

---

## Stage 5 — Diversity analysis on the Pareto-front designs
`05_diversity_analysis/`

These scripts rank the Pareto-front designs of each optimization with TOPSIS and compute alpha, beta and gamma diversity for the designs, using the plant model lookup tables from Stage 4 (`outputs/R13_raster.Rds`, `R51_raster.Rds`, `hill_R13_raster.Rds`, `hill_R51_raster.Rds`), joined to each design's per-cell shading and soil-depth values from Stage 3. They also plot how the KPIs and design variables evolved across the optimization generations (from the Wallacei exports in Stage 3).

- `diversity_and_building_characteristics_combined_plant_and_human.Rmd` — combined plant and human optimization
- `diversity_and_building_characteristics_plant.Rmd` — plant-only optimization
- `diversity_and_building_characteristics_human.Rmd` — human-only optimization (building characteristics only; the designs of this front contain no soil, so no diversity analysis is run)

**Run order:** run `…combined_plant_and_human.Rmd` before `…plant.Rmd` (the plant script reads `combined_human_and_plants_results/*_community_types_mod.xlsx`). Each script takes about 4–5 minutes.

**Outputs.** Tables and `.Rds` results are written to `plant_only_results/` and `combined_human_and_plants_results/`; the realized-niche plots (Supplementary Material S3.1) to `realized_niche/`. All figures of the Supplementary Material are written to `figures/S3` … `figures/S6`, named as in the Supplementary Material (e.g. `figures/S5/Figure_S5-16.png`); panels used for main-text figures go to `figures/main/`, other figures to `figures/other/`. The `figures/` folder is created by the scripts and not stored in the repository.

**Design names and KPI labels in the figures.** Internally, designs keep the Wallacei names `{generation;individual}` (all from the last generation, e.g. `{49;3}`), and the window-to-wall ratio keeps its Grasshopper name `W2W`; tables (`.xlsx`) and file names use these. In all saved figures they are shown as in the main text: `H_3`, `P_3` and `PH_3` for design 3 of the human-only, plant-only and combined optimization, and `WWR` for the window-to-wall ratio. This is done by `figure_labels.R`, sourced by every Stage 5 script: it masks `ggsave()` and relabels the text of each figure before saving (the base-graphics diagnostic plots relabel their point labels in `regression_diagnostics.R`).

#### Regression diagnostics and SD of soil depth and shading vs. richness (Supplementary Material S7)

- **Diagnostics of the two regressions in the paper** (unique shading × soil-depth combinations vs. number of planters with soil; Figures S5-11 and S6-13): `check_lm()` from `regression_diagnostics.R` is called directly after each model in the plant-only and combined scripts and saves the four standard diagnostic plots (residuals vs fitted, normal Q-Q, scale-location, residuals vs leverage with Cook's distance) as Figures S7-1 (plant-only) and S7-3 (combined). Because the combined relationship levels off at high planter numbers, the combined script also fits the model with log-transformed planter number as a robustness check (Figure S7-4; comparison in `combined_human_and_plants_results/regression_unique_combinations_vs_planters_log_model.xlsx`). Assumptions are checked visually only. `sensitivity_lm()` refits each of the two models without the design with the largest Cook's distance and writes the comparison to `regression_unique_combinations_vs_planters_sensitivity.xlsx` (plant-only: additionally `sequential_sensitivity()` removes the most influential design three times in a row, Figure S7-2 and `regression_unique_combinations_vs_planters_sequential_sensitivity.xlsx`) in `plant_only_results/` and `combined_human_and_plants_results/`.
- **`sd_kpis_vs_richness.R`** relates the two heterogeneity KPIs of the optimization (SD of soil depth, SD of shading; per design from `03_optimization_grasshopper/*/all_alternatives_plant.xlsx`) to the average simulated richness per design (`average_alpha_all.xlsx`, column `hill_0_weighted_mean` = average Hill-0 richness across vegetated planters; can be changed at the top of the script). One linear regression per front (plant-only, combined), community (grassland, forest fringe) and KPI. Outputs: Table S7-1 (`sd_vs_richness_results/Table_S7-1_sd_vs_richness_regressions.xlsx`, including a refit without the most influential design as a sensitivity check), scatter plots (Figures S7-7, S7-8) and diagnostic plots (Figures S7-9, S7-10). It also draws Figure S7-6 (the regressions of Figures S5-11 and S6-13 with and without their most influential design) from the `*_sensitivity_data.csv` files written by the plant-only and combined scripts. Run it after the combined and plant-only scripts: `Rscript sd_kpis_vs_richness.R`. On the plant-only front the two KPIs are strongly negatively correlated (r = −0.87, a Pareto trade-off), so their separate effects cannot be distinguished there.

#### Figures of the Supplementary Material

| Figure | Content | Script | Object |
|---|---|---|---|
| S3.2-1, S3.2-2 | Richness across the shading–depth gradient (grassland, forest fringe) | combined | `figure_S3_2_grassland`, `figure_S3_2_forest_fringe` |
| S4-1 | Evolution of design variables and KPIs, human-only optimization | human | `figure_S4_1` |
| S5-1, S5-2 | Evolution of KPIs / design variables, plant-only optimization | plant | `evo_KPI`, `figure_S5_2` |
| S5-3 … S5-14 | Pareto-front designs, SD, planters, soil-depth and shading distributions, microhabitats, alpha diversity | plant | `figure_S5_3` … `figure_S5_14` |
| S5-15 | Availability of shading–depth conditions and resulting richness per design | plant | one panel per design in `figures/S5/S5-15_panels/` (combined into the figure outside R) |
| S5-16, S5-17 | Relative abundance of the grassland / forest-fringe PFGs | plant | `figure_S5_16`, `figure_S5_17` |
| S5-18 | Whittaker beta diversity | plant | `figure_S5_18` |
| S5-19, S5-20 | Number of unique grassland / forest-fringe community compositions | plant | `figure_S5_19`, `figure_S5_20` |
| S6-1 … S6-3 | Evolution of plant KPIs, human KPIs and design variables, combined optimization | combined | `evo_KPI_sds`, `evo_KPI_svol_w2w_scof`, `figure_S6_3` |
| S6-4 … S6-7 | TOPSIS rankings with different weights | combined | `for_figure_S6_4` … `for_figure_S6_7` |
| S6-8 … S6-15 | Planters, microhabitats, soil-depth and shading distributions, microhabitat diversity vs. planters, alpha diversity | combined | `figure_S6_8` … `figure_S6_15` |
| S6-16 | Availability of shading–depth conditions and resulting richness per design | combined | one panel per design in `figures/S6/S6-16_panels/` (combined into the figure outside R) |
| S6-17, S6-18 | Relative abundance of the grassland / forest-fringe PFGs | combined | `figure_S6_17`, `figure_S6_18` |
| S6-19 | Whittaker beta diversity | combined | `figure_S6_19` |
| S6-20, S6-21 | Number of unique grassland / forest-fringe community compositions | combined | `figure_S6_20`, `figure_S6_21` |
| S7-1 | Regression diagnostics for Figure S5-11 | plant | `check_lm()` |
| S7-2 | Sequential sensitivity analysis of the plant-only regression: diagnostics after removing the most influential design three times in a row | plant | `sequential_sensitivity()` |
| S7-3 | Regression diagnostics for Figure S6-13 | combined | `check_lm()` |
| S7-4 | Regression diagnostics for Figure S6-13 with log-transformed planter number (robustness check) | combined | `check_lm()` |
| S7-5 | Combined front: linear vs. log-transformed planter number (scatter plots, linear and log x-axis) | `sd_kpis_vs_richness.R` | `p_log` |
| S7-6 | Regressions of S5-11 and S6-13 with and without the most influential design | `sd_kpis_vs_richness.R` | `p_sens` |
| S7-7, S7-8 | Average richness vs. SD of soil depth and SD of shading (plant-only, combined) | `sd_kpis_vs_richness.R` | |
| S7-9, S7-10 | Regression diagnostics for S7-7 and S7-8 | `sd_kpis_vs_richness.R` | `check_lm_grid()` |
| Summary figure (main text) | Building form (human KPIs) → microhabitats (plant KPIs, unique combinations) → plant diversity (mean richness, unique compositions) across the three scenarios, with key findings; reads `*_results/unique_compositions_*.xlsx` written by the plant-only and combined scripts. Also writes `figures/other/Figure_summary_richness_vs_planters.png` (combined front: richness vs. planters with soil) | `summary_figure.R` | `fig` → `figures/main/Figure_summary.png` |
| Community compositions (main text) | Vegetated shading × soil-depth combinations per design, split by community composition (colour = depth × light class, hatching = variant a/b/c), for both fronts and communities; reads `*_results/composition_bars_*.rds` written by the plant-only and combined scripts (run them first) | `composition_figure.R` | `fig` → `figures/main/Figure_compositions.png` |

Figure S2.3-4 (grassland community simulated alone) comes from a separate model run that is not part of this repository.

### Ordination (`ordination/`)

NMDS ordination of the plant community composition (PFG abundance per grid cell) across all design alternatives, run separately per habitat (R13 grassland, R51 forest fringe) and per optimization (plant-only vs. combined plant and human). Used to visualize compositional differentiation across the Pareto front and to test associations with shading and soil depth via `envfit`.

| NMDS + envfit | Plots | Habitat | Optimization |
|---|---|---|---|
| `beta_paper1_monoMDS_grassland_only_plant.R` | `…_grassland_only_plant_make_plots.R` | R13 | plant-only |
| `beta_paper1_monoMDS_forest_fringe_only_plant.R` | `…_forest_fringe_only_plant_make_plots.R` | R51 | plant-only |
| `beta_paper1_monoMDS_grassland.R` | `…_grassland_make_plots.R` | R13 | combined |
| `beta_paper1_monoMDS_forest_fringe.R` | `…_forest_fringe_make_plots.R` | R51 | combined |

The scripts were run on the HPC with the `batch_beta_paper1_*` files, from the `ordination/` folder. Inputs are read from `beta_paper1_input/`: `processed_plant_list.Rds`, `processed_equal_list.Rds` and `raster.csv` are included; **copy `R13_raster.Rds` and `R51_raster.Rds` from `04_plant_model_simulation/outputs/` into `beta_paper1_input/`** before running (identical files, not duplicated in the repository). The batch scripts move the results of each run into `beta_paper1_output/<run>/` (`equal_grassland`, `equal_forest_fringe`, `only_plant_grassland`, `only_plant_forest_fringe`), from where the plot scripts read them. Included per run: `scores_global.Rds`, `vectors_global.Rds`, `envfit_stats.Rds` and the plots; the full NMDS objects (`nmds_global.Rds`, 0.5–2 GB) are not included, as the plots and statistics do not need them. The terminal output of the NMDS runs (`beta_paper1_output/*.o<jobid>`) can be used to check convergence.

---

## Setup

- R (tested with R 4.3.3 and R 4.4.0). Packages used across the pipeline: `cowplot`, `data.table`, `dplyr`, `forcats`, `GGally`, `ggbeeswarm`, `ggh4x`, `ggnewscale`, `ggplot2` (≥ 4.0 for the combined and plant-only Stage 5 scripts, which use a secondary axis on a discrete scale), `ggrepel`, `gridExtra`, `Hmisc`, `jsonlite`, `knitr`, `magick`, `openxlsx`, `plot3D`, `purrr`, `RColorBrewer`, `readr`, `readxl`, `RFate`, `rgl`, `rlang`, `scales`, `slider`, `stringr`, `taxonlookup`, `tidyr`, `tidyverse`, `topsis`, `U.Taxonstand`, `vegan`, `viridis`, `WorldFlora`, `writexl`.
- All paths are relative: run (or knit) each script with its own folder as working directory.
- **Tested from a fresh copy of this repository (Nov 2026):** the Stage 4 `create_*` scripts reproduce the provided raster and control files; the three Stage 5 scripts run end to end and reproduce all exported Excel tables and `.Rds` results; `calculate_hill()` reproduces both provided Hill-number files from `outputs/R13_raster.Rds` and `outputs/R51_raster.Rds`; an ordination plot script runs with the provided files.

### Checking the pipeline

`check_pipeline.R` runs all scripts that can run with the files in this repository, one after another, in a temporary copy of this folder, and compares every file they write with the file provided here. Run it from this folder: `Rscript check_pipeline.R` (options: `--nmds` to include the four NMDS runs, `--raw` to include `calculate_diversity…` once the raw output from Zenodo is in place, `--keep` to keep the temporary copy and logs). It writes a summary to `check_report.md`.

### HPC scripts

The `batch_*` files are SLURM scripts for the NHR@FAU clusters. They use cluster-specific variables (`$HPCVAULT`, `$TMPDIR`) and a compiled plant model binary (`src/build/Model`); adapt them to your environment. All R scripts can also be run on a local machine.

---

## Changes in this repository version and known issues

The scripts are the versions used for the submitted manuscript. To make them run from this repository, only paths and file reads were changed; the analysis logic is unchanged. Every change is marked in the code with `NOTE (repository version)`:

- Absolute local paths were replaced by relative paths (`base_dir <- ".."`); duplicate chunk labels that stop knitting were renamed.
- Reads of files that are not included (because they contain unpublished third-party trait data) and whose objects are not used further were commented out.
- Stage 5 (combined and plant scripts): `LightShadeFactor` was originally joined from a Stage 1 table covering all PFGs of the classification. That table lacked the values for the five habitat-specific PFGs (`*_C`, `*_P`), which were therefore `NA`. The column is not used further in the analysis, so the results are unaffected; the repository version reads the final parameters from `04_plant_model_simulation/inputs/`.
- `calculate_diversity_indices_raster-11-11-25.R`: the line computing `hill_R51_raster` was missing in the script version used, although the object is saved. It was added; recomputing it reproduces the provided `hill_R51_raster.Rds` exactly.
- Combined script: the human-only design files were originally read from a subfolder `last_generation/`; the path now points to `only_human_optimization/`.
- Stage 5 scripts updated to the final versions used for the Supplementary Material (Nov 2026): the figures are now exported under the numbering of the Supplementary Material, and the code for the evolution figures (S4-1, S5-1, S5-2, S6-1 to S6-3), originally in separate scripts, was added to the end of the human, plant and combined scripts. Outputs are written to `plant_only_results/` and `combined_human_and_plants_results/` (previously both scripts wrote `average_alpha_all.xlsx`, `whittaker_beta_all.xlsx` and `gamma_all.xlsx` into the same folder, overwriting each other). In the combined script, the title of Figure S6-21 said "Grassland" although it shows the forest-fringe community; it was corrected. A few test lines that read intermediate files not included here were commented out.

Known issues, kept as run for the paper and documented in the code (`NOTE (known issue …)`):

- **Raster cell 505:** `create_inputs_mod_for_plantmodel_v_1_0_2_raster.Rmd` wrote the last raster cell (shading 1.0, depth 100 cm) with shading 0.99. Since every shading value > 2/3 places all strata in the low-light class, 0.99 and 1.0 give identical light conditions; for R13 the outputs of all cells with shading 0.67–0.99 at 100 cm are identical, and for R51 they differ only by the run-to-run stochasticity that also occurs between two cells with identical input.
- **NMDS post-processing:** in the four NMDS scripts, `c()` was used where `postMDS()` was intended, so centering, PC rotation and half-change scaling were not applied. Stress, the ordination distances and the `envfit` r² and p-values are not affected; only the orientation and scale of the NMDS plots differ from a `postMDS()`-processed solution.

---

## Citation

If you use this pipeline or the modified plant model, please cite:

> Windorfer, L. et al. (in prep.). [Title]. 
> Windorfer, L. (2026). Plant community model and analysis pipeline (Version 1.1) [Computer software]. Zenodo. [DOI to be added]
