# =====================================================================================================
# summary_figure.R
#
# Makes the panels of the summary figure (Figure 7) as SEPARATE png files.
# The panels are then put together in PowerPoint.
#
# Panels (one file each, all saved at the same size):
#   a  Shape coefficient                        (human KPI)
#   b  Window-to-wall ratio                     (human KPI)
#   c  Soil volume                              (human KPI)
#   d  SD of soil depth                         (plant KPI)
#   e  SD of shading                            (plant KPI)
#   f  Unique shading x soil-depth combinations
#   g  Mean richness                            (circle = grassland, triangle = forest fringe)
#   h  Unique community compositions            (circle = grassland, triangle = forest fringe)
#
# In every panel: small dots = one Pareto-front design each,
#                 big symbol + whiskers = median and range (minimum to maximum).
# KPIs that were an objective in a scenario: filled symbol, solid whiskers.
# KPIs that were NOT an objective in a scenario (calculated afterwards for comparison):
#                 open symbol, dashed whiskers.
#
# The KPIs that were not objectives are missing from the Wallacei export of a scenario. They are
# calculated here from the planter data of every design (alternative_49_x_metadata*.xlsx):
#   soil volume    = sum of the soil depths of all planters (every planter is 1 x 1 m)
#   SD soil depth  = SD of the soil depths of the planters with soil
#   SD shading     = SD of the annual shading values (the definition that reproduces Wallacei is used)
#   WWR            = mean of the four facade WWRs (as in Wallacei)
# The shape coefficient cannot be calculated from the planter data. For the plant-only designs it was
# recalculated in Grasshopper and is read from shape_coefficients_plant_only.csv (see
# shape_coef_plant_file below); without that file, panel a shows "not available" for plant-only.
# How well the calculated values reproduce Wallacei is written to supplementary_tables/KPI_validation.csv.
#
# Only the Pareto-front designs are used. For the human-only optimization, the Wallacei export also
# contains 13 dominated designs of the last generation; these are removed (non-dominated sorting).
#
# The numbers for the "key findings" boxes are saved in key_findings_numbers.txt.
#
# The panels are also put together into the full composite figure (with headings and key-findings
# boxes): figures/main/Figure_summary.png
#
# At the end:
#   - an extra figure (richness vs. number of planters, combined designs)
#   - the supplementary tables S4-1, S5-1 and S6-1 (design variables and all KPIs of the Pareto-front
#     designs) as csv files: supplementary_tables/Table_S4-1.csv, Table_S5-1.csv, Table_S6-1.csv
#
# Before running: render the plant-only and the combined Rmd (they write the input files).
# Run from this folder (05_diversity_analysis/):   Rscript summary_figure.R
# Output: figures/main/Figure_summary.png, the single panels in figures/main/summary_panels/,
#         and supplementary_tables/
# =====================================================================================================

suppressPackageStartupMessages({   # hides the "masked from package" messages
  library(dplyr)
  library(tidyr)
  library(readxl)
  library(ggplot2)
  library(ggrepel)
  library(patchwork)   # puts the panels together; install once with install.packages("patchwork")
})

design_prefix <- "PH_"
source("figure_labels.R")   # design labels PH_3 instead of {49;3}

out_dir <- "figures/main/summary_panels"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
dir.create("figures/other", recursive = TRUE, showWarnings = FALSE)
table_dir <- "supplementary_tables"
dir.create(table_dir, showWarnings = FALSE)


# ---- 1 Settings -------------------------------------------------------------------------------------

scenarios        <- c("Human-only", "Plant-only", "Combined")
scenario_labels  <- c("Human\nonly", "Plant\nonly", "Combined")
scenario_colours <- c("Human-only" = "#4477AA", "Plant-only" = "#228833", "Combined" = "#AA3377")
community_shapes <- c("Grassland" = 21, "Forest fringe" = 24)

panel_width  <- 2.4   # inches, the same for all panels
panel_height <- 2.2

compact_limit <- 0.195  # shape coefficient of the human-only optimum (0.188-0.189), rounded up

# folders of the three optimizations and the design-name prefixes used in the paper
folders  <- c("Human-only" = "only_human_optimization",
              "Plant-only" = "only_plants_optimization",
              "Combined"   = "combined_human_plants_optimization")
prefixes <- c("Human-only" = "H_", "Plant-only" = "P_", "Combined" = "PH_")

# KPIs that were objectives in each scenario
objectives <- list("Human-only" = c("Scof", "Svol", "W2W"),
                   "Plant-only" = c("Sdep", "Shd"),
                   "Combined"   = c("Scof", "Svol", "W2W", "Sdep", "Shd"))

# shape coefficient of the plant-only designs, recalculated in Grasshopper afterwards
# (the design variables of every Pareto-front design were set on the sliders again with the
# Python script shape_coef_from_designs.py). The csv has the same layout as all_alternatives_plant.xlsx:
# one column per design ({49;0} ... {49;19}), one row per variable, plus the row "ShapeCoef".
# Set to NULL to leave the plant-only shape coefficient out ("not available").
shape_coef_plant_file <- "shape_coefficients_plant_only.csv"


# ---- 2 Read the data --------------------------------------------------------------------------------

# 2.1 Design variables and KPIs from the Wallacei exports (one row per design)
read_kpis <- function(folder, scenario_name) {
  x <- read_excel(file.path("..", "03_optimization_grasshopper", folder, "all_alternatives_plant.xlsx"),
                  sheet = 1, .name_repair = "unique_quiet")
  names(x)[1] <- "KPI"
  x %>%
    filter(KPI != "TOPSIS Score") %>%
    select(KPI, starts_with("{49")) %>%
    pivot_longer(-KPI, names_to = "design") %>%
    mutate(value = as.numeric(value)) %>%
    pivot_wider(names_from = KPI, values_from = value) %>%
    mutate(scenario = scenario_name)
}

kpis <- bind_rows(
  read_kpis(folders[["Human-only"]], "Human-only"),
  read_kpis(folders[["Plant-only"]], "Plant-only"),
  read_kpis(folders[["Combined"]],   "Combined")
)
# KPI columns that are missing in all exports are added as empty columns
for (k in c("Scof", "Svol", "W2W", "Sdep", "sDep", "Shd")) if (!k %in% names(kpis)) kpis[[k]] <- NA_real_
kpis <- kpis %>%
  mutate(Sdep       = coalesce(Sdep, sDep),   # the column is called sDep (plant-only) or Sdep (combined)
         individual = as.integer(sub(".*;(\\d+)\\}", "\\1", design))) %>%
  select(-sDep)

# keep only the Pareto front of the human-only optimization
# (non-dominated designs: minimize shape coefficient and soil volume, maximize WWR)
is_dominated <- function(scof, svol, wwr) {
  sapply(seq_along(scof), function(i) {
    any(scof <= scof[i] & svol <= svol[i] & wwr >= wwr[i] &
          (scof < scof[i] | svol < svol[i] | wwr > wwr[i]))
  })
}
human_front <- kpis %>% filter(scenario == "Human-only")
human_front <- human_front[!is_dominated(human_front$Scof, human_front$Svol, human_front$W2W), ]
message("Human-only Pareto front: ", paste(human_front$design, collapse = ", "))
kpis <- bind_rows(human_front, kpis %>% filter(scenario != "Human-only"))


# folders with the results of the two Rmd scripts
results_dir <- c("Plant-only" = "plant_only_results",
                 "Combined"   = "combined_human_and_plants_results")

# 2.2 Number of planters with soil and of unique shading x soil-depth combinations per design
# (we keep only the needed columns BEFORE combining the two tables, so that other columns cannot clash)
read_habitat <- function(scenario_name) {
  read.csv(file.path(results_dir[[scenario_name]], "regression_unique_combinations_vs_planters_sensitivity_data.csv")) %>%
    transmute(design, scenario = scenario_name,
              planters = nrow_building_with_soil, combinations = unique_combinations)
}
habitat <- bind_rows(read_habitat("Plant-only"), read_habitat("Combined"))

# designs without soil (all human-only designs, and three combined designs) get 0 planters and 0 combinations
habitat <- kpis %>%
  select(design, scenario) %>%
  left_join(habitat, by = c("design", "scenario")) %>%
  mutate(planters     = coalesce(planters, 0),
         combinations = coalesce(combinations, 0))

# 2.3 Mean richness per design (weighted Hill 0, as in Figures S5-13 and S6-14)
# (again: keep only the needed columns before combining the two tables)
read_richness <- function(scenario_name) {
  read_excel(file.path(results_dir[[scenario_name]], "average_alpha_all.xlsx")) %>%
    transmute(design = alternative, scenario = scenario_name, community = habitat,
              value = as.numeric(hill_0_weighted_mean))
}
richness <- bind_rows(read_richness("Plant-only"), read_richness("Combined")) %>%
  filter(!is.na(value)) %>%                                   # designs without soil have no richness
  mutate(community = recode(community, "Forest Fringe" = "Forest fringe"))

# 2.4 Number of unique community compositions per design
read_compositions <- function(scenario_name) {
  bind_rows(
    read_excel(file.path(results_dir[[scenario_name]], "unique_compositions_grassland.xlsx")) %>%
      mutate(community = "Grassland"),
    read_excel(file.path(results_dir[[scenario_name]], "unique_compositions_forest_fringe.xlsx")) %>%
      mutate(community = "Forest fringe")
  ) %>%
    transmute(design = alternative, scenario = scenario_name, community, value = n_unique_compositions)
}
compositions <- bind_rows(read_compositions("Plant-only"), read_compositions("Combined"))


# 2.5 Planter data of every design: KPIs that are missing from the Wallacei exports
read_cells <- function(folder) {
  dir_path <- file.path("..", "03_optimization_grasshopper", folder)
  files <- list.files(dir_path, pattern = "^alternative_\\d+_\\d+.*\\.xlsx?$", full.names = TRUE)
  if (length(files) == 0) stop("No planter files (alternative_49_x_metadata*.xlsx) found in ", dir_path)
  bind_rows(lapply(files, function(f) {
    read_excel(f, sheet = 1) %>%
      transmute(tag, dep = as.numeric(dep), shd = as.numeric(shd),
                individual = as.integer(sub("^alternative_\\d+_(\\d+).*$", "\\1", basename(f))))
  }))
}

cell_kpis <- bind_rows(lapply(scenarios, function(s) {
  read_cells(folders[[s]]) %>%
    group_by(individual) %>%
    summarise(
      soil_volume_cells           = sum(dep[tag == "building"], na.rm = TRUE),   # m3, every planter is 1 x 1 m
      planters_cells              = sum(tag == "building" & dep > 0, na.rm = TRUE),
      sd_soil_depth_cells         = if (sum(tag == "building" & dep > 0, na.rm = TRUE) > 1)
                                      sd(dep[tag == "building" & dep > 0], na.rm = TRUE) else NA_real_,
      sd_shading_planters         = sd(shd[tag == "building"], na.rm = TRUE),
      sd_shading_planters_windows = sd(shd[tag %in% c("building", "window")], na.rm = TRUE),
      sd_shading_soil_planters    = if (sum(tag == "building" & dep > 0, na.rm = TRUE) > 1)
                                      sd(shd[tag == "building" & dep > 0], na.rm = TRUE) else NA_real_,
      .groups = "drop") %>%
    mutate(scenario = s)
}))

kpis <- kpis %>%
  left_join(cell_kpis, by = c("scenario", "individual")) %>%
  mutate(W2W_from_facades = (dv_nW2W + dv_eW2W + dv_sW2W + dv_wW2W) / 4)


# 2.6 Check the calculated KPIs against Wallacei (where both exist)
compare <- function(d, wallacei_col, calculated_col) {
  d <- d %>% filter(!is.na(.data[[wallacei_col]]), !is.na(.data[[calculated_col]]))
  if (nrow(d) == 0) return(NULL)
  d %>% group_by(scenario) %>%
    summarise(kpi = wallacei_col, calculated_as = calculated_col,
              max_abs_difference = max(abs(.data[[wallacei_col]] - .data[[calculated_col]])), .groups = "drop")
}
with_soil_designs <- kpis %>% filter(planters_cells > 0)   # Wallacei gives 0.001 as SD of soil depth without soil
validation <- bind_rows(
  compare(kpis,              "W2W",  "W2W_from_facades"),
  compare(kpis,              "Svol", "soil_volume_cells"),
  compare(with_soil_designs, "Sdep", "sd_soil_depth_cells"),
  compare(kpis,              "Shd",  "sd_shading_planters"),
  compare(kpis,              "Shd",  "sd_shading_planters_windows"),
  compare(with_soil_designs, "Shd",  "sd_shading_soil_planters")
)
print(validation, n = Inf)

# use the shading definition that reproduces Wallacei best
shading_check <- validation %>% filter(kpi == "Shd") %>%
  group_by(calculated_as) %>% summarise(error = max(max_abs_difference), .groups = "drop") %>% arrange(error)
shading_col <- shading_check$calculated_as[1]
message("SD of shading calculated as: ", shading_col, " (max. deviation from Wallacei: ", signif(shading_check$error[1], 3), ")")
if (shading_check$error[1] > 0.005) warning("No shading definition reproduces Wallacei closely - check before using the calculated values.")
soil_check <- validation %>% filter(kpi == "Svol")
if (nrow(soil_check) > 0 && max(soil_check$max_abs_difference) > 1)
  warning("Calculated soil volume deviates from Wallacei by up to ", round(max(soil_check$max_abs_difference), 1), " m3 - check before using it.")


# 2.7 Final KPI values: Wallacei where available, otherwise calculated
kpis <- kpis %>%
  mutate(Svol = coalesce(Svol, soil_volume_cells),
         W2W  = coalesce(W2W,  W2W_from_facades),
         Sdep = coalesce(Sdep, sd_soil_depth_cells),
         Sdep = ifelse(planters_cells == 0, NA_real_, Sdep),   # no soil: SD of soil depth is undefined
         Shd  = coalesce(Shd, .data[[shading_col]]))

if (!is.null(shape_coef_plant_file)) {
  if (!file.exists(shape_coef_plant_file))
    stop("Shape-coefficient file not found: ", normalizePath(shape_coef_plant_file, mustWork = FALSE))
  # ";" separator and decimal commas (German Excel). The line "sep=;" is removed if it is there
  # (Excel drops it when the file is saved again).
  sc_lines <- readLines(shape_coef_plant_file, encoding = "UTF-8", warn = FALSE)
  sc_lines <- sub("^\ufeff", "", sc_lines)            # remove the byte-order mark
  sc_lines <- sc_lines[!grepl("^sep=", sc_lines)]
  sc_raw <- read.csv2(text = sc_lines, row.names = 1, check.names = FALSE)
  if (!"ShapeCoef" %in% rownames(sc_raw))
    stop("No row 'ShapeCoef' in ", shape_coef_plant_file, ". Rows found: ", paste(rownames(sc_raw), collapse = ", "))
  shape_plant <- tibble::tibble(
    design     = colnames(sc_raw),
    individual = as.integer(sub(".*;(\\d+)\\}", "\\1", colnames(sc_raw))),
    Scof_gh    = as.numeric(unlist(sc_raw["ShapeCoef", ])),
    A_width_gh = as.numeric(unlist(sc_raw["dv_A_width", ])),
    B_width_gh = as.numeric(unlist(sc_raw["dv_B_width", ])),
    scenario   = "Plant-only")

  # check: the csv must contain the same designs as the plant-only Wallacei export
  check_sc <- kpis %>% filter(scenario == "Plant-only") %>%
    inner_join(shape_plant, by = c("scenario", "individual"))
  if (nrow(check_sc) != sum(kpis$scenario == "Plant-only") ||
      any(check_sc$dv_A_width != check_sc$A_width_gh | check_sc$dv_B_width != check_sc$B_width_gh))
    warning("The shape-coefficient csv does not match the plant-only Wallacei export - check the file.")

  if (nrow(check_sc) == 0 || all(is.na(check_sc$Scof_gh)))
    stop("No shape coefficients could be matched to the plant-only designs. Design columns found in the csv: ",
         paste(head(colnames(sc_raw)), collapse = ", "))

  kpis <- kpis %>%
    left_join(shape_plant %>% select(scenario, individual, Scof_gh), by = c("scenario", "individual")) %>%
    mutate(Scof = coalesce(Scof, Scof_gh)) %>% select(-Scof_gh)
  message("Plant-only shape coefficient read from ", shape_coef_plant_file,
          " (median ", signif(median(kpis$Scof[kpis$scenario == "Plant-only"]), 3), ")")
}

# was a KPI an objective in the scenario of a design?
is_objective <- function(kpi, scenario) unname(sapply(scenario, function(s) kpi %in% objectives[[s]]))


# ---- 3 One function that draws a panel -------------------------------------------------------------
#
# data          : a table with the columns design, scenario, value, optimized (and optionally community)
#                 optimized = TRUE: filled symbol and solid whiskers;
#                 optimized = FALSE (KPI calculated afterwards): open symbol and dashed whiskers
# title         : panel title
# digits        : number of decimals of the median written next to the big symbol
#                 (NA = as short as possible, e.g. 3, 6.5, 10)
# start_at_zero : should the y-axis start at 0?
# note_text     : text written at every scenario that has no values in this panel

make_panel <- function(data, title, digits, start_at_zero = TRUE, note_text = "no soil") {

  data <- data %>% filter(!is.na(value))
  if (!"community" %in% names(data)) data$community <- "Grassland"   # one community: circles
  if (!"optimized" %in% names(data)) data$optimized <- TRUE

  # x position: 1, 2, 3 for the three scenarios.
  # With two communities, grassland is moved a bit to the left and forest fringe to the right.
  two_communities <- n_distinct(data$community) > 1
  if (two_communities) {
    shift <- c("Grassland" = -0.18, "Forest fringe" = 0.18)
  } else {
    shift <- c("Grassland" = 0, "Forest fringe" = 0)
  }
  data <- data %>% mutate(x = match(scenario, scenarios) + shift[community])

  # median and range for every scenario (and community)
  medians <- data %>%
    group_by(scenario, community, x, optimized) %>%
    summarise(median = median(value), lowest = min(value), highest = max(value), .groups = "drop") %>%
    mutate(label = if (is.na(digits)) sprintf("%g", median) else formatC(median, format = "f", digits = digits),
           # the number goes to the right of the symbol; with two communities, the grassland number goes to the left
           left    = two_communities & community == "Grassland",
           label_x = ifelse(left, x - 0.1, x + 0.1),
           hjust   = ifelse(left, 1, 0),
           whisker_line = ifelse(optimized, "solid", "22"))

  p <- ggplot() +
    # small dots: one per design
    geom_point(data = data, aes(x = x, y = value, colour = scenario),
               position = position_jitter(width = 0.05, height = 0, seed = 1),
               size = 0.8, alpha = 0.4) +
    # whiskers: range (dashed if the KPI was not an objective)
    geom_errorbar(data = medians, aes(x = x, ymin = lowest, ymax = highest, colour = scenario,
                                      linetype = whisker_line),
                  width = 0.15) +
    # big symbol: median (filled = objective, open = calculated afterwards)
    geom_point(data = filter(medians, optimized), aes(x = x, y = median, fill = scenario, shape = community),
               size = 2.2, colour = "white") +
    geom_point(data = filter(medians, !optimized), aes(x = x, y = median, colour = scenario, shape = community),
               size = 1.7, fill = "white", stroke = 0.6) +
    # number next to the median
    geom_text(data = medians, aes(x = label_x, y = median, label = label, hjust = hjust),
              size = 2.6) +
    scale_colour_manual(values = scenario_colours) +
    scale_fill_manual(values = scenario_colours) +
    scale_shape_manual(values = community_shapes) +
    scale_linetype_identity() +
    scale_x_continuous(breaks = 1:3, labels = scenario_labels, limits = c(0.5, 3.6)) +
    labs(title = title, x = NULL, y = NULL) +
    theme_minimal(base_size = 9) +
    theme(legend.position    = "none",
          panel.grid.minor   = element_blank(),
          panel.grid.major.x = element_blank(),
          plot.title         = element_text(size = 9, hjust = 0.5))

  if (start_at_zero) p <- p + expand_limits(y = 0)

  # note at every scenario without values (e.g. "no soil")
  missing_scenarios <- setdiff(scenarios, unique(data$scenario))
  if (length(missing_scenarios) > 0) {
    p <- p + annotate("text", x = match(missing_scenarios, scenarios),
                      y = mean(range(c(if (start_at_zero) 0, data$value))),
                      label = note_text, size = 2.4, colour = "grey50")
  }
  p
}

# saves a panel with the same size as all other panels
save_panel <- function(plot, file_name) {
  ggsave(file.path(out_dir, file_name), plot, width = panel_width, height = panel_height, dpi = 300, bg = "white")
}

# picks one KPI from the KPI table, for all three scenarios, and marks whether it was an objective
one_kpi <- function(kpi) {
  kpis %>% transmute(design, scenario, value = .data[[kpi]], optimized = is_objective(kpi, scenario))
}


# ---- 4 Make and save the panels --------------------------------------------------------------------

# 1 Building form: the three human KPIs
panel_a <- make_panel(one_kpi("Scof"),
                      "Shape coefficient (m²/m³)\nlower = more compact", digits = 2,
                      start_at_zero = FALSE, note_text = "not\navailable")
panel_b <- make_panel(one_kpi("W2W"),
                      "Window-to-wall ratio\nhigher = more daylight", digits = 2,
                      start_at_zero = FALSE)
panel_c <- make_panel(one_kpi("Svol"),
                      "Soil volume (m³)\nlower = less structural load", digits = 0)

# 2 Microhabitats: the two plant KPIs and the resulting number of combinations
panel_d <- make_panel(one_kpi("Sdep"),
                      "SD of soil depth (m)\nhigher = more heterogeneous", digits = 2,
                      note_text = "no soil")
panel_e <- make_panel(one_kpi("Shd"),
                      "SD of shading\nhigher = more heterogeneous", digits = 2)
panel_f <- make_panel(habitat %>% transmute(design, scenario, value = combinations),
                      "Unique shading × soil-depth\ncombinations", digits = 0,
                      note_text = "no soil")

# 3 Plant diversity
panel_g <- make_panel(richness,
                      "Mean richness\n(PFGs per vegetated planter)", digits = 1,
                      note_text = "no soil")
panel_h <- make_panel(compositions,
                      "Unique community compositions\nper design", digits = NA,
                      note_text = "no soil")

save_panel(panel_a, "Figure_7a_shape_coefficient.png")
save_panel(panel_b, "Figure_7b_window_to_wall_ratio.png")
save_panel(panel_c, "Figure_7c_soil_volume.png")
save_panel(panel_d, "Figure_7d_SD_soil_depth.png")
save_panel(panel_e, "Figure_7e_SD_shading.png")
save_panel(panel_f, "Figure_7f_combinations.png")
save_panel(panel_g, "Figure_7g_richness.png")
save_panel(panel_h, "Figure_7h_compositions.png")
message("Saved panels a-h in ", out_dir)


# ---- 5 Numbers for the key-findings boxes ---------------------------------------------------------

median_of <- function(data, which_scenario, which_community = NULL) {
  d <- data %>% filter(scenario == which_scenario)
  if (!is.null(which_community)) d <- d %>% filter(community == which_community)
  median(d$value)
}
combinations_long <- habitat %>% transmute(design, scenario, value = combinations)

# number of combined designs (with soil) that are as compact as the human-only optimum
with_soil <- habitat %>% filter(scenario == "Combined", planters > 0) %>% pull(design)
n_compact <- kpis %>% filter(scenario == "Combined", design %in% with_soil, Scof <= compact_limit) %>% nrow()

# number of combined designs whose forest-fringe richness lies within the plant-only range
lowest_plant_only <- richness %>% filter(scenario == "Plant-only", community == "Forest fringe") %>% pull(value) %>% min()
ff_combined       <- richness %>% filter(scenario == "Combined",   community == "Forest fringe")

key_numbers <- c(
  "HUMAN-ONLY",
  sprintf("  median shape coefficient:      %.2f", median(kpis$Scof[kpis$scenario == "Human-only"])),
  sprintf("  median window-to-wall ratio:   %.2f", median(kpis$W2W[kpis$scenario == "Human-only"])),
  "PLANT-ONLY",
  sprintf("  median richness grassland:     %.1f", median_of(richness, "Plant-only", "Grassland")),
  sprintf("  median richness forest fringe: %.1f", median_of(richness, "Plant-only", "Forest fringe")),
  sprintf("  median combinations:           %.0f", median_of(combinations_long, "Plant-only")),
  sprintf("  median compositions grassland / forest fringe: %g / %g",
          median_of(compositions, "Plant-only", "Grassland"), median_of(compositions, "Plant-only", "Forest fringe")),
  "COMBINED",
  sprintf("  median combinations:           %.0f", median_of(combinations_long, "Combined")),
  sprintf("  median compositions grassland / forest fringe: %g / %g",
          median_of(compositions, "Combined", "Grassland"), median_of(compositions, "Combined", "Forest fringe")),
  sprintf("  designs as compact as human-only (shape coefficient <= %.3f): %d", compact_limit, n_compact),
  sprintf("  designs with forest-fringe richness within the plant-only range: %d of %d",
          sum(ff_combined$value >= lowest_plant_only), nrow(ff_combined))
)
writeLines(key_numbers, file.path(out_dir, "key_findings_numbers.txt"))
cat(key_numbers, sep = "\n")


# ---- 6 Composite figure with headings, species pool and key-findings boxes ----------------------------

# an empty plot with x and y from 0 to 1, on which we can write text
text_plot <- function() {
  ggplot() +
    coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
    theme_void()
}

# 6.1 headings above the three columns, with arrows between them
headings <- text_plot() +
  annotate("text", x = c(1/6, 1/2, 5/6), y = 0.7,
           label = c("1  Building form", "2  Microhabitats", "3  Plant diversity"),
           fontface = "bold", size = 3.4) +
  annotate("text", x = c(1/6, 1/2, 5/6), y = 0.2,
           label = c("human KPIs", "plant KPIs", "simulated"), size = 2.6, colour = "grey40") +
  annotate("segment", x = c(0.29, 0.62), xend = c(0.38, 0.71), y = 0.7, yend = 0.7,
           colour = "grey30", arrow = arrow(length = unit(1.6, "mm"), type = "closed"))


# 6.2 box below panels g and h: symbol legend and species pool
pool_box <- text_plot() +
  # symbols: communities
  annotate("point", x = 0.08, y = c(0.93, 0.84), shape = c(21, 24), size = 2.2, fill = "grey60", colour = "grey30") +
  annotate("text",  x = 0.15, y = c(0.93, 0.84), label = c("Grassland", "Forest fringe"), hjust = 0, size = 2.5) +
  # symbols: optimized or not
  annotate("point", x = 0.08, y = 0.73, shape = 21, size = 2.2, fill = "grey40", colour = "white") +
  annotate("text",  x = 0.15, y = 0.73, label = "KPI optimized", hjust = 0, size = 2.5) +
  annotate("point", x = 0.08, y = 0.64, shape = 21, size = 1.7, fill = "white", colour = "grey40", stroke = 0.6) +
  annotate("text",  x = 0.15, y = 0.64, label = "KPI not optimized,", hjust = 0, size = 2.5) +
  annotate("text",  x = 0.15, y = 0.56, label = "calculated afterwards", hjust = 0, size = 2.5) +
  # species pool
  annotate("segment", x = 0.05, xend = 0.95, y = 0.46, yend = 0.46, colour = "grey80", linewidth = 0.3) +
  annotate("text",  x = 0.5, y = 0.37, label = "Gamma richness", fontface = "bold", size = 2.7) +
  annotate("text",  x = 0.5, y = 0.17, size = 2.5, lineheight = 1.1,
           label = "Every design with soil\nsupports all PFGs:\n12 grassland, 13 forest fringe") +
  theme(plot.background = element_rect(fill = "#f6f6f4", colour = NA),
        plot.margin = margin(6, 6, 6, 6))

# 6.3 key findings: the text of the three boxes (the numbers come from section 5)
findings <- c(
  "Human-only" = sprintf("Most compact (shape coefficient %.2f)\nand most daylight (window-to-wall\nratio %.2f), but no soil:\nno plants can grow.",
                         median(kpis$Scof[kpis$scenario == "Human-only"]),
                         median(kpis$W2W[kpis$scenario == "Human-only"])),
  "Plant-only" = "All designs with soil; highest SDs and\nhighest mean richness (8.6 grassland,\n5.3 forest-fringe PFGs), but fewer\nconditions (122 combinations) and\ncompositions (3 and 6) than combined.",
  "Combined"   = "Most conditions (187 combinations)\nand compositions (6.5 and 10);\n5 designs as compact as human-only;\nsome designs come close to plant-only\nrichness in both communities."
)

# one box per scenario, with a frame in the scenario colour
finding_box <- function(scenario_name) {
  text_plot() +
    annotate("text", x = 0.05, y = 0.92, label = scenario_name, hjust = 0, vjust = 1,
             fontface = "bold", size = 3, colour = scenario_colours[[scenario_name]]) +
    annotate("text", x = 0.05, y = 0.72, label = findings[[scenario_name]], hjust = 0, vjust = 1,
             size = 2.4, lineheight = 1.05) +
    theme(plot.background = element_rect(fill = "white", colour = scenario_colours[[scenario_name]], linewidth = 0.9),
          plot.margin = margin(4, 6, 4, 6))
}

key_findings_title <- text_plot() +
  annotate("text", x = 0, y = 0.5, label = "Key findings", hjust = 0, fontface = "bold", size = 3.2)

# 6.4 put everything together
tag <- function(p, letter) p + labs(tag = letter) + theme(plot.tag = element_text(face = "bold", size = 10))

panels <- (tag(panel_a, "a") | tag(panel_d, "d") | tag(panel_g, "g")) /
          (tag(panel_b, "b") | tag(panel_e, "e") | tag(panel_h, "h")) /
          (tag(panel_c, "c") | tag(panel_f, "f") | pool_box)

boxes <- wrap_elements(full = finding_box("Human-only") | finding_box("Plant-only") | finding_box("Combined"))

composite <- wrap_plots(headings, panels, key_findings_title, boxes,
                        ncol = 1, heights = c(0.5, 9, 0.3, 1.5))

ggsave("figures/main/Figure_summary.png", composite, width = 7.2, height = 8.6, dpi = 300, bg = "white")
message("Saved figures/main/Figure_summary.png")


# ---- 7 Extra figure: richness vs. number of planters on the combined front ---------------------------

plant_only_range <- richness %>%
  filter(scenario == "Plant-only") %>%
  group_by(community) %>%
  summarise(lowest = min(value), highest = max(value), median = median(value), .groups = "drop")

combined <- richness %>%
  filter(scenario == "Combined") %>%
  left_join(habitat %>% filter(scenario == "Combined") %>% select(design, planters), by = "design") %>%
  left_join(kpis    %>% filter(scenario == "Combined") %>% select(design, Scof),     by = "design") %>%
  left_join(plant_only_range, by = "community") %>%
  mutate(compact      = Scof <= compact_limit,
         within_range = value >= lowest)

# panel titles, e.g. "Grassland: 10 of 17 combined designs within the plant-only range"
titles <- combined %>%
  group_by(community) %>%
  summarise(title = paste0(first(community), ": ", sum(within_range), " of ", n(),
                           " combined designs\nwithin the plant-only range"), .groups = "drop")
combined         <- combined         %>% left_join(titles, by = "community")
plant_only_range <- plant_only_range %>% left_join(titles, by = "community")

extra_figure <- ggplot(combined, aes(x = planters, y = value)) +
  geom_rect(data = plant_only_range, aes(xmin = -Inf, xmax = Inf, ymin = lowest, ymax = highest),
            inherit.aes = FALSE, fill = scenario_colours[["Plant-only"]], alpha = 0.15) +
  geom_hline(data = plant_only_range, aes(yintercept = median),
             colour = scenario_colours[["Plant-only"]], linetype = "dashed") +
  geom_point(aes(shape = compact), colour = scenario_colours[["Combined"]], size = 1.8) +
  geom_text_repel(data = filter(combined, compact), aes(label = design),
                  size = 2.3, colour = "grey40", seed = 1) +
  scale_shape_manual(values = c("TRUE" = 16, "FALSE" = 1),
                     labels = c("TRUE" = "as compact as human-only optimum", "FALSE" = "less compact"),
                     name = NULL) +
  scale_x_log10() +
  expand_limits(y = 0) +
  facet_wrap(~ title, scales = "free_y") +
  labs(x = "Planters with soil (log scale)",
       y = "Mean richness (PFGs per vegetated planter)",
       subtitle = "Green band: range on the plant-only front; dashed line: its median") +
  theme_minimal(base_size = 9) +
  theme(legend.position = "bottom", panel.grid.minor = element_blank())

ggsave("figures/other/Figure_summary_richness_vs_planters.png", extra_figure,
       width = 7.2, height = 3.6, dpi = 300, bg = "white")
message("Saved figures/other/Figure_summary_richness_vs_planters.png")


# ---- 8 Supplementary tables S4-1, S5-1 and S6-1 ----------------------------------------------------
#
# Design variables and all five KPIs of the Pareto-front designs, with the names used in the paper.
# KPIs that were not an objective in a scenario are marked with "*" (calculated afterwards, see 2.5).
# "–" = not available (SD of soil depth without soil; shape coefficient of the plant-only designs
# if no Grasshopper values were given).

dv_rows <- c(dv_A_width = "A_width", dv_B_width = "B_width", dv_Orientation = "Orientation",
             dv_floor = "floor", dv_ratio = "ratio",
             dv_nW2W = "nWWR", dv_eW2W = "eWWR", dv_sW2W = "sWWR", dv_wW2W = "wWWR",
             dv_gene_0 = "gene_0", dv_gene_10 = "gene_10", dv_gene_25 = "gene_25", dv_gene_50 = "gene_50")

kpi_rows <- tibble::tribble(
  ~column,        ~label,                                                           ~digits,
  "Scof",         "Shape coefficient (m²/m³)",                                      3,
  "Svol",         "Total soil volume (m³)",                                         1,
  "W2W",          "WWR (mean)",                                                     3,
  "Sdep",         "SD soil depth (m)",                                              3,
  "Shd",          "SD shading",                                                     3,
  "planters",     "Number of planters with soil",                                   0,
  "combinations", "Unique shading × soil-depth combinations in planters with soil", 0
)

format_value <- function(x, digits) ifelse(is.na(x), "–", formatC(round(x, digits), format = "f", digits = digits))
format_dv    <- function(x) ifelse(x == round(x), as.character(x), formatC(x, format = "f", digits = 2))

make_table <- function(scenario_name) {
  d <- kpis %>%
    filter(scenario == scenario_name) %>%
    left_join(habitat %>% select(design, scenario, planters, combinations), by = c("design", "scenario")) %>%
    arrange(individual) %>%
    mutate(name = paste0(prefixes[[scenario_name]], individual))

  rows_dv <- lapply(names(dv_rows), function(k) c(dv_rows[[k]], format_dv(d[[k]])))
  rows_kpi <- lapply(seq_len(nrow(kpi_rows)), function(i) {
    k <- kpi_rows$column[i]
    label <- kpi_rows$label[i]
    if (k %in% c("Scof", "Svol", "W2W", "Sdep", "Shd") && !k %in% objectives[[scenario_name]]) label <- paste0(label, "*")
    c(label, format_value(d[[k]], kpi_rows$digits[i]))
  })
  # the human-only designs have no soil: no planter rows
  if (scenario_name == "Human-only") rows_kpi <- rows_kpi[!kpi_rows$column %in% c("planters", "combinations")]

  tab <- as.data.frame(do.call(rbind, c(rows_dv, rows_kpi)), stringsAsFactors = FALSE)
  names(tab) <- c(" ", d$name)
  tab
}

supplementary_tables <- list(
  "Table S4-1" = make_table("Human-only"),
  "Table S5-1" = make_table("Plant-only"),
  "Table S6-1" = make_table("Combined")
)

# all values with full precision, for checking
kpi_values <- kpis %>%
  left_join(habitat %>% select(design, scenario, planters, combinations), by = c("design", "scenario")) %>%
  mutate(name = paste0(prefixes[scenario], individual)) %>%
  select(scenario, name, wallacei_id = design, Scof, Svol, W2W, Sdep, Shd, planters, combinations,
         soil_volume_cells, W2W_from_facades, sd_soil_depth_cells,
         sd_shading_planters, sd_shading_planters_windows, sd_shading_soil_planters)

# one csv file per table, plus the validation and all KPI values with full precision.
# The files use ";" as separator and UTF-8 with BOM, so that they open correctly in (German) Excel
# and the characters ², ³ and × are shown.
for (nm in names(supplementary_tables)) {
  readr::write_excel_csv2(supplementary_tables[[nm]], file.path(table_dir, paste0(gsub(" ", "_", nm), ".csv")))
}
readr::write_excel_csv2(validation, file.path(table_dir, "KPI_validation.csv"))
readr::write_excel_csv2(kpi_values, file.path(table_dir, "KPI_values_all_designs.csv"))
message("Saved the tables as csv files in ", table_dir)
