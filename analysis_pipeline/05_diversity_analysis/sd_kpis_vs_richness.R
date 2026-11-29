# Relationship between the heterogeneity KPIs of the optimization (SD of soil depth, SD of shading)
# and the average simulated richness of the grassland and forest-fringe community on the
# Pareto-front designs.
#
# For each optimization front (plant-only, combined) x community (grassland, forest fringe)
# x KPI (SD soil depth, SD shading) one linear regression:
#     average richness ~ KPI
# Model assumptions are checked visually only, with the four diagnostic plots of check_lm()
# (regression_diagnostics.R): residuals vs fitted, normal Q-Q, scale-location, residuals vs leverage.
#
# Inputs (no new simulations needed):
#   - KPI values per design: 03_optimization_grasshopper/<front>/all_alternatives_plant.xlsx
#     (rows "sDep"/"Sdep" and "Shd", as optimized; SD of soil depth in m, SD of shading as fraction)
#   - Average richness per design: <front results>/average_alpha_all.xlsx, written by the Stage 5
#     scripts (run diversity_and_building_characteristics_combined_plant_and_human.Rmd and
#     diversity_and_building_characteristics_plant.Rmd first if these files are missing)
#
# Outputs:
#   - sd_vs_richness_results/Table_S7-1_sd_vs_richness_regressions.xlsx  (n, slope, SE, p, R² per model)
#   - figures/S7/Figure_S7-5.png   combined front: linear vs. log-transformed planter number (scatter plot)
#   - figures/S7/Figure_S7-6.png   unique combinations ~ planters with soil (Figures S5-11, S6-13), with and
#                                  without the most influential design (reads the *_sensitivity_data.csv files
#                                  written by the plant-only and combined scripts)
#   (Figure S7-2, diagnostics of the plant-only refit without {49;1}, is written by the plant-only script)
#   - figures/S7/Figure_S7-7.png, Figure_S7-8.png   scatter plots with regression lines (plant-only, combined)
#   - figures/S7/Figure_S7-9.png, Figure_S7-10.png   diagnostic plots of the four models per front
#
# Run from this folder (05_diversity_analysis/):  Rscript sd_kpis_vs_richness.R

base_dir <- ".."  # = analysis_pipeline/

library(dplyr)
library(tidyr)
library(readxl)
library(writexl)
library(ggplot2)

source("regression_diagnostics.R")  # check_lm(): diagnostic plots
source("figure_labels.R")         # figure labels P_3 / PH_3 instead of {49;3}, WWR instead of W2W

dir.create("sd_vs_richness_results", showWarnings = FALSE)

# Which richness measure is used (columns of average_alpha_all.xlsx):
#   "hill_0_weighted_mean"              average richness across vegetated planters (Figures S5-13, S6-14)
#   "hill_0_planters_weighted_mean"     average richness across all planters with soil (S5-14, S6-15)
#   "hill_0_whole_design_weighted_mean" average richness across all planters of the design (S5-12)
richness_var   <- "hill_0_weighted_mean"
richness_label <- "Average richness (Hill 0) across vegetated planters"

fronts <- list(
  plant_only = list(
    kpis     = file.path(base_dir, "03_optimization_grasshopper", "only_plants_optimization", "all_alternatives_plant.xlsx"),
    richness = file.path("plant_only_results", "average_alpha_all.xlsx"),
    label    = "Plant-only optimization"
  ),
  combined = list(
    kpis     = file.path(base_dir, "03_optimization_grasshopper", "combined_human_plants_optimization", "all_alternatives_plant.xlsx"),
    richness = file.path("combined_human_and_plants_results", "average_alpha_all.xlsx"),
    label    = "Combined optimization"
  )
)

# ---- read and join KPIs and richness ----------------------------------------------------------

read_kpis <- function(path) {
  read_excel(path, sheet = 1, .name_repair = "unique_quiet") %>%
    rename(KPI = 1) %>%
    filter(KPI %in% c("sDep", "Sdep", "Shd")) %>%          # spelled sDep (plant-only) or Sdep (combined)
    mutate(KPI = recode(KPI, sDep = "sd_soil_depth", Sdep = "sd_soil_depth", Shd = "sd_shading")) %>%
    select(KPI, starts_with("{49")) %>%
    pivot_longer(-KPI, names_to = "alternative", values_to = "value") %>%
    pivot_wider(names_from = KPI, values_from = value)
}

data_all <- bind_rows(lapply(names(fronts), function(fr) {
  kpis <- read_kpis(fronts[[fr]]$kpis)
  rich <- read_excel(fronts[[fr]]$richness) %>%
    select(alternative, habitat, richness = all_of(richness_var))
  kpis %>%
    inner_join(rich, by = "alternative") %>%
    mutate(front = fr)
}))

# Designs without soil have no richness (NA) and are excluded (combined front: {49;1}, {49;5}, {49;11})
excluded <- data_all %>% filter(is.na(richness)) %>% distinct(front, alternative)
if (nrow(excluded) > 0) {
  message("Excluded (no soil, no richness): ",
          paste(excluded$front, excluded$alternative, collapse = ", "))
}
data_all <- data_all %>% filter(!is.na(richness))

# ---- regressions -------------------------------------------------------------------------------

predictors <- c(sd_soil_depth = "SD of soil depth (m)", sd_shading = "SD of shading")

results <- list()
models  <- list()
model_ids <- list()
for (fr in names(fronts)) {
  for (hab in c("Grassland", "Forest Fringe")) {
    for (x in names(predictors)) {
      d <- data_all %>% filter(front == fr, habitat == hab)
      model <- lm(reformulate(x, response = "richness"), data = d)

      name <- paste("sd_vs_richness", fr, gsub(" ", "_", tolower(hab)), x, sep = "_")
      models[[fr]][[paste0(hab, ": richness ~ ", predictors[[x]])]] <- model
      model_ids[[fr]][[paste0(hab, ": richness ~ ", predictors[[x]])]] <- d$alternative

      s <- summary(model)$coefficients

      # Sensitivity: refit without the most influential design (largest Cook's distance).
      # All designs are kept in the main analysis (they are valid Pareto-front solutions, not
      # measurement errors); this only shows whether a single design drives the result.
      cd <- cooks.distance(model)
      i  <- which.max(cd)
      s2 <- summary(lm(reformulate(x, response = "richness"), data = d[-i, ]))$coefficients

      results[[name]] <- data.frame(
        front       = fronts[[fr]]$label,
        community   = hab,
        predictor   = predictors[[x]],
        n           = nobs(model),
        intercept   = s[1, 1],
        slope       = s[2, 1],
        slope_se    = s[2, 2],
        slope_p     = s[2, 4],
        r_squared   = summary(model)$r.squared,
        most_influential_design = d$alternative[i],
        max_cooks_distance      = unname(cd[i]),
        slope_without_it        = s2[2, 1],
        slope_p_without_it      = s2[2, 4]
      )
    }
  }
}

results_df <- bind_rows(results)
print(results_df, digits = 3)
write_xlsx(results_df, file.path("sd_vs_richness_results", "Table_S7-1_sd_vs_richness_regressions.xlsx"))

# ---- correlation between the two predictors ----------------------------------------------------
# Pearson correlation between SD of soil depth and SD of shading on each front (one row per design,
# same designs as in the regressions). A strong correlation means the effects of the two KPIs on
# richness cannot be separated in the single-predictor regressions above.
kpi_cor <- data_all %>%
  distinct(front, alternative, sd_soil_depth, sd_shading) %>%
  group_by(front) %>%
  summarise(
    front_label = fronts[[first(front)]]$label,
    n           = n(),
    pearson_r   = cor(sd_soil_depth, sd_shading),
    p_value     = cor.test(sd_soil_depth, sd_shading)$p.value,
    .groups = "drop"
  )
print(kpi_cor, digits = 3)
write_xlsx(kpi_cor, file.path("sd_vs_richness_results", "correlation_sd_soil_depth_vs_sd_shading.xlsx"))

# Diagnostic plots, one figure per front (Figures S7-9 and S7-10)
design_prefix <- "P_"   # plant-only designs
check_lm_grid(models$plant_only, file.path("figures", "S7", "Figure_S7-9.png"),
              "Regression diagnostics: average richness ~ SD KPIs, plant-only optimization",
              ids = model_ids$plant_only)
design_prefix <- "PH_"  # combined designs
check_lm_grid(models$combined, file.path("figures", "S7", "Figure_S7-10.png"),
              "Regression diagnostics: average richness ~ SD KPIs, combined optimization",
              ids = model_ids$combined)

# ---- figures: richness vs each KPI, per community, one figure per front ------------------------

for (fr in names(fronts)) {
  d <- data_all %>%
    filter(front == fr) %>%
    pivot_longer(c(sd_soil_depth, sd_shading), names_to = "predictor", values_to = "kpi_value") %>%
    mutate(predictor = factor(predictors[predictor], levels = predictors),
           habitat   = factor(habitat, levels = c("Grassland", "Forest Fringe")))

  # slope, p and R² of each regression (Table S7-1), printed in the panels
  fmt_p <- function(p) ifelse(p < 0.001, "p < 0.001", sprintf("p = %.3f", p))
  labs_fr <- results_df %>%
    filter(front == fronts[[fr]]$label) %>%
    transmute(habitat   = factor(community, levels = c("Grassland", "Forest Fringe")),
              predictor = factor(predictor, levels = predictors),
              label     = sprintf("slope = %.2f \u00b1 %.2f\n%s, R\u00b2 = %.2f", slope, slope_se, fmt_p(slope_p), r_squared))

  p <- ggplot(d, aes(x = kpi_value, y = richness)) +
    geom_point(size = 2.5) +
    geom_smooth(method = "lm", formula = y ~ x, se = TRUE, colour = "black", linewidth = 0.8) +
    geom_text(data = labs_fr, aes(x = -Inf, y = Inf, label = label),
              hjust = -0.05, vjust = 1.2, size = 3, lineheight = 0.95) +
    scale_y_continuous(expand = expansion(mult = c(0.05, 0.25))) +
    facet_grid(habitat ~ predictor, scales = "free") +
    labs(x = "KPI value", y = richness_label, title = fronts[[fr]]$label) +
    theme_bw()

  fig_no <- c(plant_only = "S7-7", combined = "S7-8")[[fr]]
  ggsave(file.path("figures", "S7", paste0("Figure_", fig_no, ".png")),
         p, width = 8, height = 6, dpi = 300)
}

# ---- Figure S7-6: regressions of Figures S5-11 and S6-13 with and without the most influential design ----

sens <- bind_rows(
  read.csv(file.path("plant_only_results", "regression_unique_combinations_vs_planters_sensitivity_data.csv")) %>%
    mutate(front = "Plant-only optimization", design = relabel_text(design, "P_")),
  read.csv(file.path("combined_human_and_plants_results", "regression_unique_combinations_vs_planters_sensitivity_data.csv")) %>%
    mutate(front = "Combined optimization", design = relabel_text(design, "PH_"))
) %>%
  mutate(front = factor(front, levels = c("Plant-only optimization", "Combined optimization")))

sens_lines <- bind_rows(
  sens %>% mutate(fit = "All designs"),
  sens %>% filter(!most_influential) %>% mutate(fit = "Without most influential design")
)

p_sens <- ggplot(sens, aes(x = nrow_building_with_soil, y = unique_combinations)) +
  geom_smooth(data = sens_lines, aes(linetype = fit), method = "lm", formula = y ~ x,
              se = FALSE, colour = "black", linewidth = 0.8) +
  geom_point(aes(colour = most_influential), size = 2.5) +
  geom_text(data = filter(sens, most_influential), aes(label = design),
            vjust = -1, size = 3.5, colour = "firebrick") +
  scale_colour_manual(values = c(`FALSE` = "black", `TRUE` = "firebrick"), guide = "none") +
  scale_linetype_manual(values = c("All designs" = "solid", "Without most influential design" = "dashed"), name = NULL) +
  facet_wrap(~ front, scales = "free") +
  labs(x = "Number of planters with soil",
       y = "Unique shading x soil-depth combinations") +
  theme_bw() +
  theme(legend.position = "bottom")

ggsave(file.path("figures", "S7", "Figure_S7-6.png"), p_sens, width = 9, height = 4.5, dpi = 300)

# ---- Figure S7-5: combined front, linear model vs. model with log-transformed planter number ----

comb <- read.csv(file.path("combined_human_and_plants_results", "regression_unique_combinations_vs_planters_sensitivity_data.csv"))
m_lin <- lm(unique_combinations ~ nrow_building_with_soil, data = comb)
m_log <- lm(unique_combinations ~ log(nrow_building_with_soil), data = comb)
grid  <- data.frame(nrow_building_with_soil = seq(min(comb$nrow_building_with_soil),
                                                  max(comb$nrow_building_with_soil), length.out = 400))
fits  <- bind_rows(
  grid %>% mutate(fit = predict(m_lin, grid), model = sprintf("Linear (R\u00b2 = %.2f)", summary(m_lin)$r.squared)),
  grid %>% mutate(fit = predict(m_log, grid), model = sprintf("log(planters) (R\u00b2 = %.2f)", summary(m_log)$r.squared))
)

p_log_base <- ggplot(comb, aes(x = nrow_building_with_soil, y = unique_combinations)) +
  geom_line(data = fits, aes(y = fit, linetype = model), colour = "black", linewidth = 0.8) +
  geom_point(size = 2.5) +
  scale_linetype_manual(values = c("solid", "dashed"), name = NULL) +
  labs(y = "Unique shading x soil-depth combinations") +
  theme_bw() +
  theme(legend.position = "bottom")

p_log <- cowplot::plot_grid(
  p_log_base + labs(x = "Number of planters with soil", title = "a) Linear x-axis"),
  p_log_base + scale_x_log10() + labs(x = "Number of planters with soil (log scale)", title = "b) Logarithmic x-axis"),
  ncol = 2
)

ggsave(file.path("figures", "S7", "Figure_S7-5.png"), p_log, width = 10, height = 4.8, dpi = 300, bg = "white")
