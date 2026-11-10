# Plant Model — Analysis Pipeline

Scripts, model files, and data underlying Windorfer et al. (in prep.). 

The plant model itself can be found at https://gitlab.com/laura_win/plant-mod/-/tree/main?ref_type=heads.

This repository documents the pipeline used to:
(1) extract and parameterize Plant Functional Groups (PFGs) for two EUNIS habitat types (R13 grassland, R51 forest-fringe; T19 forest used in the model parametrization),
(2) run multi-objective optimization of building envelope designs in Rhino/Grasshopper,
(3) simulate vegetation outcomes with the plant community model across possible shading and depth values,
(4) analyze alpha/beta diversity across Pareto-front designs for the different optimization runs and building parameters.

The plant model itself is a modified fork of the ECOLOPES Plant Model (Joschinski et al., 2024); see the model README_final_model.md for model-level modifications.

Joschinski, J., Boulangeat, I., Calbi, M., Hauck, T. E., Vogler, V., & Mimet, A. (2024). The ECOLOPES PLANT MODEL: a high-resolution model to simulate plant community dynamics in cities and other human-dominated and managed environments. bioRxiv, 2024-09.

---

## Repository structure

```
01_parametrization_and_pfg_extraction/
02_parametrization_model/
03_optimization_grasshopper/
04_plant_model_simulation/
05_diversity_analysis/
```

This stage cannot 1 be run on another machine, as the input files for the PFG parametrization — pl_tr_soil_PFGS2_05_7_24.csv (species–PFG trait mapping) and PFG2smeanmodePA_08_07_24.csv (PFG trait values provided by the PFG classification) — are third-party data and will be published in Culshaw & Calbi (in preparation). For the PFG methodology also see Calbi, M., Boenisch, G., Boulangeat, I., Bunker, D., Catford, J. A., Changenet, A., ... & Roccotiello, E. (2024). A novel framework to generate plant functional groups for ecological modelling. Ecological Indicators, 166, 112370.

All other stages can be run on any machine. 
All files that are necessary to run the model for the simulations used in the paper and the analysis are provided. Some scripts have been written for HPC clusters and batch files are provided but the Rscripts can also be run on any local machine. 


---

## Pipeline stages

### Run order for Stage 1

The parametrization scripts and the EUNIS-extraction scripts depend on each other's outputs, so they have to be run in this order:

1. `extract_PFGs_cleaned_version_2.Rmd`
2. `Parametrization_default_values.Rmd`
3. `extract_PFGs_cleaned_version_T19.Rmd`
4. `Parametrization_try_out_max_shading.Rmd`
5. `Parametrization_after_grenoble_january_2024_combine_PFGs_R13_R51_T19_mean.Rmd`

### Stage 1 — PFG Parametrization

> **External/third-party data:** to run this script, download the following third-party files: the **EUNIS habitat reference table**, available under Chytrý, M., Tichý, L., Hennekens, S. M., Knollová, I., Janssen, J. A., Rodwell, J. S., ... & Schaminée, J. H. (2020). EUNIS Habitat Classification: Expert system, characteristic species combinations and distribution maps of European habitats. Applied Vegetation Science, 23(4), 648-675 (https://doi.org/10.5281/zenodo.3841729), under the name "Characteristic-species-combinations.xlsx"; the **species/PFG mapping file**, will be made available in Culshaw and Calbi et al. (in preparation) which is based on the PFG classification of Calbi et al (2024). The name of these files are PFG2smeanmodePA_08_07_24.csv (PFG trait table) and pl_tr_soil_PFGS2_05_7_24.csv (species trait tables). The **TPL/WFO taxonomic backbone** is available under Database/Plants_TPL in Zhang, J. & Qian, H. (2023). U.Taxonstand: An R package for standardizing scientific names of plants and animals. Plant Diversity, 45(1): 1-5. DOI: 10.1016/j.pld.2022.09.001 (https://github.com/nameMatch/Database). But the files Plants_TPL_database_part1.xlsx, Plants_TPL_database_part2.xlsx and Plants_TPL_database_part3.xlsx in a folder UTaxonstand into the scripts directory to run the code.

To run extract_PFGs_cleaned_version_2.Rmd you need pl_tr_soil_PFGS2_05_7_24.csv (species trait tables) and to run Parametrization_default_values.Rmd you need PFG2smeanmodePA_08_07_24.csv (PFG trait table) which will be made available by Culshaw and Calbi et al. (in preparation). Until then all outputs that are used in downstream analyses are available in the folder. All other scripts can be run (after downloading the TaxonUstand data and the EUNIS table that are used in extract_PFGs_cleaned_version_2.Rmd).

`01_parametrization_and_pfg_extraction/`

**1. `extract_PFGs_cleaned_version_2.Rmd`**
Maps EUNIS habitat species (R13, R51) to the Plant Functional Group (PFG) classification, including taxonomic standardisation via TPL/U.Taxonstand and manual adding the species contained in of *Taraxacum* sect. *Erythrosperma* to the species pool.
Key inputs: `Characteristic-species-combinations-EUNIS-habitats-2021-06-01.xlsx` (EUNIS species–habitat reference, sheet `"Data"`); `pl_tr_soil_PFGS2_05_7_24.csv` (species trait tables); `UTaxonstand/Plants_TPL_database_part1.xlsx` / `part2.xlsx` / `part3.xlsx` (TPL taxonomic backbone).
Key output: `eunis_with_species_names_TPL.rds`, containing all species in the EUNIS classifications, their mapped PFG identity, and the PFG traits provided by the PFG classification.


**2. `Parametrization_default_values.Rmd`**
Runs the starting/default parametrization pipeline via PreFATE. The categorical trait values provided by the PFG classification are translated into numerical values for all PFGs of the classification. Model parameters are derived either directly from the numerical trait values of the PFGs or using the RFate package (Boulangeat, I., Georges, D., Guéguen, M., & Thuiller, W. (2023). RFate: Vegetation modelling with FATE. https://leca-dev.github.io/RFate/index.html).

Uses `PFG2smeanmodePA_08_07_24.csv` (PFG trait values provided by the PFG classification; see third party data).

Key output: `parameters_after_default_parametrization.Rds`, containing the PFG model parameters of the default parametrization (not directly used for the simulations — this gets revised in `Parametrization_after_grenoble_january_2024_combine_PFGs_R13_R51_T19_mean.Rmd`).

**3. `extract_PFGs_cleaned_version_T19.Rmd`**
Same extraction as step 1, but for the forest community (T19).
Key output: `eunis_species_T19.Rds` (used by step 5).

**4. `Parametrization_try_out_max_shading.Rmd`**
Calibrarion of the PFG traits, derives size-based trait values and compares shading-factor/MaxAbund parametrization options.
Key inputs: the seven `.Rds` outputs of the default parametrization script. 
Key outputs: `PFGdata_modify.Rds`; roughly 30 diagnostic comparison plots under `traits_and_parameters/`, used to choose the size trait that will be used to derive the size-related traits MaxAbund, ShadeFactor, and ImmSize.

**5. `Parametrization_after_grenoble_january_2024_combine_PFGs_R13_R51_T19_mean.Rmd`**
This is the **final, habitat-specific parametrization used in the paper**, following a workshop in Grenoble.
Key outputs:

- **Final PFG JSON files used in the paper:** `PFGs_R13_after_grenoble_january_potentail_fecundity_calculated_mean.JSON`, `PFGs_R51_..._.JSON`, `PFGs_T19_..._.JSON`, and the combined `PFGs_R13_R51_T19_..._.JSON` (plus matching `.csv` exports for R13/R51/T19)


### Stage 2 — Plant Model Calibration
`02_parametrization_model/`

`find_lf_default.rds` contains the output of the plant model runs used for model calibration, in which the three communities — grassland (R13), forest-fringe (R51), and forest (T19) — are all run together in a cell with sufficient soil depth and no external shade. The different runs in this file vary in one general model parameter: the light thresholds, which control the effect of plant and architectural shade on the light conditions plants experience.

The folder `R13_R51_T19_shading_0/` contains the inputs and outputs for these calibration runs.

`batch_plant_model_R13_R51_T19_0` is the SLURM script used to run the simulations on a High Performance Cluster. The plant model itself can be found at https://gitlab.com/laura_win/plant-mod/-/tree/main?ref_type=heads.

`make_plots.Rmd` contains the scripts for analyzing and visualizing the calibration runs.


### Stage 3 — Optimization (Rhino/Grasshopper)
`03_optimization_grasshopper/`

- Rhino model: `rhino_file.3dm`
- Grasshopper definitions:
  - `only_plants_optimization.gh` (optimization including only plant KPIs)
  - `only_human_optimization.gh` (optimization including only human KPIs)
  - `combined_human_plants_optimization.gh` (optimization including both human and plant KPIs)

- Output sets, one per optimization run (NSGA-2 via Wallacei):
  - `only_plants_optimization/` — `all_alternatives_plant.xlsx` (KPIs + design variables for all Pareto-front designs), `all_alternatives_across_generations_plant.xlsx` (KPIs + design variables for all NSGA-2-surviving solutions per generation), one `alternative_49_<n>_metadata.xlsx` per design alternative (per-cell shading/depth values)
  - `only_human_optimization/` — same structure
  - `combined_human_plants_optimization/` — same structure


### Stage 4 — Plant model simulation (lookup table generation, cluster)
`04_plant_model_simulation/`

`create_controlfiles_for_plantmodel_v_1.0.2_paper_1_raster.Rmd` creates the control files for the plant model runs (`controlfile_<habitat>_raster_<n>.json` under `raster/<habitat>_raster/IN/`).

`create_inputs_mod_for_plantmodel_v_1.0.2_raster.Rmd` creates the shading and soil-depth input JSON files for the plant model. It takes the final PFG JSON files from Stage 1 as input (`PFGs_R13_...JSON`, `PFGs_R51_...JSON`, `PFGs_T19_...JSON`, also copied into each habitat's `IN/` folder) and produces the shading/depth input data (`raster.json`, `raster.csv`) as output.

- `raster/R13_raster/`, `raster/R51_raster/` — one folder per habitat, each with an `IN/` subfolder (control file, PFG JSONs, `raster.csv`/`raster.json`, plus empty  files for submodels that are not used in this study but have to be provided: `disturbances_empty.json` (we do not model disturbance of the plant community through e.g. herbivory), `management_empty.json` (no management as e.g. mowing simulated). The mask file `mask_raster.json` defines the size and extend of the raster that is used.  The output is contained in `OUT/` subfolder (`biomass_stratum.csv`, the raw plant model output; be aware that the file is called biomass but that these values do not represent actual biomass values! The values represent relative abundance proxies between PFGs) — this is used to build the lookup diversity-shading and depth tables for the grassland and forest-fringe habitats respectively.

- Cluster batch scripts: `batch_plant_model_R13_raster`, `batch_plant_model_R51_raster` — submit the plant model runs above to the HPC.

After the plant model has been run we ran also on the HPC:
- `batch_diversity_on_plant_model_raster` runs `calculate_diversity_indices_raster-11-11-25.R`, which calculates local alpha diversity across all possible shading and depth combinations available in the raster, across 300 timesteps.

**Inputs** (`inputs/`): `parameters_after_grenoble_january_potential_fecundity_calculated_mean.csv` (final PFG parametrization, Stage 1) and `raster.csv` (shading/depth design variable table).

**Outputs** (`outputs/`): `R13_raster.Rds`, `R51_raster.Rds` (combined raw plant model output per habitat, across all shading/depth cells and timesteps) and `hill_R13_raster.Rds`, `hill_R51_raster.Rds` (Hill-number alpha diversity calculated from the above via `calculate_diversity_indices_raster-11-11-25.R`).


> These were generated on the Erlangen National High Performance Computing Center (NHR@FAU) of the Friedrich-Alexander-Universität Erlangen-Nürnberg (FAU) under the NHR project 80261. The scripts can also be run on a local machine directly. You can also use the `.Rds` in the `outputs/` folder to run downstream analyses.

To run the plant model locally we refer the reader to the USER_GUIDE file of the original model where the authors provide an extensive and useful description of how to build and run the model: https://gitlab.com/ecolopes-team/plantmodel. 

In the Git of this model version we also provide the files neccessary to run the grassland, forest fringe and forest community on git as well: https://gitlab.com/laura_win/plant-mod. 


### Stage 5 — Diversity analysis on Pareto-front designs

`05_diversity_analysis/`

These three scripts rank each optimization's Pareto-front designs with TOPSIS and compute diversity metrics (alpha, beta, and gamma diversity) for the resulting designs, using the plant community model outputs. Each script reads the plant model's raw abundance output (04_plant_model_simulation/outputs/R13_raster.Rds, R51_raster.Rds; abundance per stratum, PFG, and timestep) and the pre-computed local Hill numbers per shading–depth combination (hill_R13_raster.Rds, hill_R51_raster.Rds), and joins these to each design's per-cell shading and soil-depth conditions. Building-parameter summaries, alpha/beta/gamma diversity tables, and representative-design results are exported as Excel files into this folder.

The figures which are found in the main and supplementary material of the paper are also created in the Rscripts but not exported. 

diversity_and_building_characteristics_combined_plant_and_human.Rmd — combined plant-and-human optimization.
diversity_and_building_characteristics_plant.Rmd — plant-only optimization.
diversity_and_building_characteristics_human.Rmd — human-only optimization (building characteristics only; no vegetation is present on this front, so no diversity analysis is run).

This folder contains a subfolder called ordination: 

**Purpose:** NMDS ordination of plant community composition (PFG biomass per grid cell) across all building design alternatives, run separately per habitat (R13 grassland, R51 forest-fringe) and per optimization weighting scheme (plant-only objective vs. equal weighting of plant and human-comfort objectives). Used to visualize compositional differentiation across the Pareto front and test associations with shading and soil depth via `envfit`.

**Scripts:**
- `beta_paper1_monoMDS_grassland_only_plant.R` — NMDS + envfit for R13 (grassland), plant-only optimization run
- `beta_paper1_monoMDS_grassland_only_plant_make_plots.R` — generate visualizations of the ordinations from the above

- `beta_paper1_monoMDS_forest_fringe_only_plant.R` — NMDS + envfit for R51 (forest-fringe), plant-only optimization run
- `beta_paper1_monoMDS_forest_fringe_only_plant_make_plots.R` — generate visualizations of the ordinations from the above

- `beta_paper1_monoMDS_grassland.R` — NMDS + envfit for R13 (grassland), combined plant and human optimization run
- `beta_paper1_monoMDS_grassland_only_plant.R` — generate visualizations of the ordinations from the above

- `beta_paper1_monoMDS_forest_fringe.R` — NMDS + envfit for R51 (forest-fringe), combined plant and humany optimization run
- `beta_paper1_monoMDS_forest_fringe_only_plant.R` — generate visualizations of the ordinations from the above

The scripts for the ordination were run on the HPC cluster as well and batch files for the submission to the cluster are also provided. 
In `beta_paper1_output` te terminal output from running the ordinations are also provided. They are useful to check for convergence of the ordinations. 



---

## Setup

To run, change the `setwd()` call to your local directory. Note that only `extract_PFGs_cleaned_version_2.Rmd` and `extract_PFGs_cleaned_version_T19.Rmd` set their working directory this way. The other three scripts (`Parametrization_default_values.Rmd`, `Parametrization_try_out_max_shading.Rmd`, the Grenoble combine script) have no `setwd()` call at all — their relative paths (e.g. `Parametrization_folder/...`) resolve from whatever working directory R is already in when you run them, so open them from the right project root or add your own. The batch scripts assume a SLURM-style submission environment matching the TUM cluster configuration (not reviewed in this pass).

---

## Citation

If you use this pipeline or the modified plant model, please cite:

> Windorfer, L et al. (tbh). [Model name] (Version X.X) [Computer software]. Zenodo. [DOI once minted]


