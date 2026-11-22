# Summary figure of the main findings (main text, end of the Results; reviewer comments R1.8 / R2.7).
#
# Top block: the chain building form (the three human KPIs) -> microhabitats (the two plant KPIs and the
#          resulting number of shading x soil-depth combinations) -> plant diversity, compared across the
#          three optimization scenarios (human-only, plant-only, combined). Each dot is one Pareto-front design;
#          large dot and whiskers = median and range.
# Bottom row: "sweet spots" on the combined front: average richness per design against the number of
#          planters with soil, compared with the range reached on the plant-only front. Designs as compact
#          as the human-only optimum (shape coefficient <= 0.195) are filled.
#
# Inputs (no new simulations needed):
#   - KPIs per design: 03_optimization_grasshopper/<scenario>/all_alternatives_plant.xlsx
#   - richness per design: <results>/average_alpha_all.xlsx (hill_0_weighted_mean, as in Figures S5-13, S6-14)
#   - planters with soil and unique shading x soil-depth combinations per design:
#     <results>/regression_unique_combinations_vs_planters_sensitivity_data.csv
#   The last two are written by the plant-only and combined scripts; run those first.
# Human-only designs have no soil (soil volume 0 in all designs), so no planters and no plants.
# Combined designs without soil ({49;1}, {49;5}, {49;11}) count as 0 planters / 0 combinations and have
# no richness.
#
# Output: figures/main/Figure_summary.png
# Run from this folder (05_diversity_analysis/):  Rscript summary_figure.R

base_dir <- ".."  # = analysis_pipeline/

suppressPackageStartupMessages({
  library(dplyr); library(tidyr); library(readxl); library(ggplot2); library(cowplot); library(ggrepel)
})
dir.create("figures/main", recursive = TRUE, showWarnings = FALSE)

scenarios <- c("Human-only", "Plant-only", "Combined")
scen_col  <- c("Human-only" = "#8a8a8a", "Plant-only" = "#3d8b3d", "Combined" = "#2f6db5")
ink <- "#222222"; muted <- "#666666"
compact_limit <- 0.195   # shape coefficient of the human-only optimum (0.188-0.189), rounded up

# ---- data -----------------------------------------------------------------------------------------
read_kpis <- function(folder, scenario) {
  x <- read_excel(file.path(base_dir, "03_optimization_grasshopper", folder, "all_alternatives_plant.xlsx"),
                  sheet = 1, .name_repair = "unique_quiet")
  names(x)[1] <- "KPI"
  x %>% select(KPI, starts_with("{49")) %>%
    pivot_longer(-KPI, names_to = "design") %>%
    pivot_wider(names_from = KPI, values_from = value) %>%
    mutate(scenario = scenario)
}
kpis <- bind_rows(read_kpis("only_human_optimization", "Human-only"),
                  read_kpis("only_plants_optimization", "Plant-only"),
                  read_kpis("combined_human_plants_optimization", "Combined"))

read_hab <- function(dir, scenario) {
  read.csv(file.path(dir, "regression_unique_combinations_vs_planters_sensitivity_data.csv")) %>%
    transmute(design, planters = nrow_building_with_soil, combinations = unique_combinations, scenario = scenario)
}
habitat <- bind_rows(read_hab("plant_only_results", "Plant-only"),
                     read_hab("combined_human_and_plants_results", "Combined"))
# designs without soil: 0 planters, 0 combinations
habitat <- kpis %>% select(design, scenario) %>%
  left_join(habitat, by = c("design", "scenario")) %>%
  mutate(planters = coalesce(planters, 0), combinations = coalesce(combinations, 0))

read_rich <- function(dir, scenario) {
  read_excel(file.path(dir, "average_alpha_all.xlsx")) %>%
    transmute(design = alternative, habitat, richness = hill_0_weighted_mean, scenario = scenario)
}
richness <- bind_rows(read_rich("plant_only_results", "Plant-only"),
                      read_rich("combined_human_and_plants_results", "Combined")) %>%
  filter(!is.na(richness)) %>%
  mutate(habitat = recode(habitat, "Forest Fringe" = "Forest fringe"))

# ---- top row: one variable per panel, scenarios on the x-axis ---------------------------------------
summ <- function(d) d %>% group_by(scenario) %>%
  summarise(med = median(value), lo = min(value), hi = max(value), .groups = "drop")

theme_sum <- theme_minimal(base_size = 8, base_family = "DejaVu Sans") +
  theme(panel.grid.major.x = element_blank(), panel.grid.minor = element_blank(),
        panel.grid.major.y = element_line(colour = "#e6e6e6", linewidth = 0.3),
        axis.line.x = element_line(colour = "#999999", linewidth = 0.3),
        axis.text = element_text(colour = muted), axis.title = element_blank(),
        plot.title = element_text(size = 7.8, colour = ink, hjust = 0.5, lineheight = 1.05),
        plot.margin = margin(4, 6, 2, 6), legend.position = "none")

scen_panel <- function(d, title, fmt, absent = character(0), absent_label = "", floor0 = TRUE) {
  d <- d %>% mutate(scenario = factor(scenario, levels = scenarios))
  s <- summ(d) %>% mutate(scenario = factor(scenario, levels = scenarios))
  top <- max(d$value)
  p <- ggplot(d, aes(scenario, value, colour = scenario)) +
    geom_jitter(width = 0.12, height = 0, size = 0.9, alpha = 0.35, stroke = 0) +
    geom_errorbar(data = s, aes(y = med, ymin = lo, ymax = hi), width = 0.22, linewidth = 0.55) +
    geom_point(data = s, aes(y = med), size = 2.2, shape = 21, fill = scen_col[as.character(s$scenario)],
               colour = "white", stroke = 0.5) +
    geom_text(data = s, aes(y = med, label = fmt(med)), nudge_x = 0.2, hjust = 0, size = 2.3, colour = ink) +
    scale_colour_manual(values = scen_col) +
    scale_x_discrete(drop = FALSE, labels = c("Human-\nonly", "Plant-\nonly", "Com-\nbined")) +
    labs(title = title) + theme_sum +
    theme(axis.text.x = element_text(colour = scen_col, face = "bold", size = 6.8, lineheight = 0.9))
  if (floor0) p <- p + expand_limits(y = 0)
  for (a in absent) p <- p + annotate("text", x = a, y = if (floor0) top * 0.12 else mean(range(d$value)),
                                      label = absent_label, size = 2.2, colour = "#9a9a9a", lineheight = 0.9)
  p
}

# a value panel per KPI; scenarios for which a KPI was not an objective are marked as such
kpis <- kpis %>% mutate(Sdep = coalesce(Sdep, sDep))   # spelled sDep (plant-only) or Sdep (combined)
kpi_panel <- function(var, title, fmt, absent, floor0 = TRUE) {
  d <- kpis %>% filter(scenario != absent) %>% transmute(design, scenario, value = .data[[var]])
  scen_panel(d, title, fmt, absent = absent, absent_label = "not an\nobjective", floor0 = floor0)
}
f2 <- function(v) sprintf("%.2f", v)
# 1 building form: the three human KPIs
p_scof <- kpi_panel("Scof", "Shape coefficient (m\u00b2/m\u00b3)\nlower = more compact", f2, "Plant-only", floor0 = FALSE)
p_w2w  <- kpi_panel("W2W", "Window-to-wall ratio\nhigher = more daylight", f2, "Plant-only", floor0 = FALSE)
p_svol <- kpi_panel("Svol", "Soil volume (m\u00b3)\nlower = less structural load", function(v) sprintf("%.0f", v), "Plant-only")
# 2 microhabitats: the two plant KPIs and the resulting number of conditions
p_sdep <- kpi_panel("Sdep", "SD of soil depth (m)\nhigher = more heterogeneous", f2, "Human-only")
p_shd  <- kpi_panel("Shd", "SD of shading\nhigher = more heterogeneous", f2, "Human-only")
p_comb <- scen_panel(habitat %>% transmute(design, scenario, value = combinations),
                     "Unique shading \u00d7 soil-depth\ncombinations", function(v) sprintf("%.0f", v))
p_comb <- p_comb + annotate("text", x = "Human-only", y = 40, label = "none\n(no soil)", size = 2.2,
                            colour = "#9a9a9a", lineheight = 0.9)
# 3 plant diversity
rich_panel <- function(hab) {
  d <- richness %>% filter(habitat == hab) %>% transmute(design, scenario, value = richness)
  scen_panel(d, paste0("Mean richness, ", tolower(hab), "\n(PFGs per vegetated planter)"),
             function(v) sprintf("%.1f", v), absent = "Human-only", absent_label = "none\n(no soil)")
}
p_rg <- rich_panel("Grassland")
p_rf <- rich_panel("Forest fringe")
p_pool <- ggdraw() + draw_label(paste0("Species pool\n\nEvery design with soil,\nplant-only and combined,\n",
                                       "supports all PFGs:\n12 grassland and\n13 forest fringe"),
                                size = 7.2, colour = ink, lineheight = 1.15, fontfamily = "DejaVu Sans") +
  theme(plot.background = element_rect(fill = "#f6f6f4", colour = NA))

# ---- bottom row: sweet spots on the combined front ---------------------------------------------------
band <- richness %>% filter(scenario == "Plant-only") %>% group_by(habitat) %>%
  summarise(lo = min(richness), hi = max(richness), med = median(richness), .groups = "drop")
comb <- richness %>% filter(scenario == "Combined") %>%
  left_join(habitat %>% filter(scenario == "Combined") %>% select(design, planters), by = "design") %>%
  left_join(kpis %>% filter(scenario == "Combined") %>% select(design, Scof), by = "design") %>%
  left_join(band, by = "habitat") %>%
  mutate(compact = Scof <= compact_limit, in_band = richness >= lo)

sweet_panel <- function(hab) {
  d <- comb %>% filter(habitat == hab)
  b <- band %>% filter(habitat == hab)
  n_in <- sum(d$in_band)
  ggplot(d, aes(planters, richness)) +
    annotate("rect", xmin = 12, xmax = 6000, ymin = b$lo, ymax = b$hi, fill = scen_col["Plant-only"], alpha = 0.13) +
    annotate("segment", x = 12, xend = 6000, y = b$med, yend = b$med, colour = scen_col["Plant-only"],
             linewidth = 0.4, linetype = "22") +
    annotate("text", x = 13, y = b$hi, label = "range on the plant-only front", hjust = 0, vjust = -0.6,
             size = 2.2, colour = scen_col["Plant-only"]) +
    geom_point(aes(shape = compact), colour = scen_col["Combined"], fill = scen_col["Combined"],
               size = 1.9, stroke = 0.7) +
    geom_text_repel(data = filter(d, compact), aes(label = design), size = 2.1, colour = muted,
                    min.segment.length = 0, segment.size = 0.2, seed = 1, box.padding = 0.3) +
    scale_shape_manual(values = c(`TRUE` = 21, `FALSE` = 1),
                       labels = c(`TRUE` = "as compact as human-only optimum", `FALSE` = "less compact"),
                       name = NULL) +
    scale_x_log10(limits = c(12, 6000), breaks = c(20, 50, 200, 500, 2000, 5000),
                  labels = scales::label_comma()) +
    expand_limits(y = c(0, b$hi * 1.09)) +
    labs(title = paste0(hab, ": ", n_in, " of ", nrow(d), " combined designs\nwithin the plant-only range"),
         x = "Planters with soil (log scale)", y = "Mean richness (PFGs)") +
    theme_sum + theme(axis.title = element_text(size = 7, colour = ink),
                      axis.line.y = element_line(colour = "#999999", linewidth = 0.3),
                      panel.grid.major.x = element_line(colour = "#f0f0f0", linewidth = 0.3),
                      legend.position = "bottom", legend.text = element_text(size = 6.8, colour = ink),
                      legend.margin = margin(0, 0, 0, 0))
}
p_sg <- sweet_panel("Grassland")
p_sf <- sweet_panel("Forest fringe")
leg  <- get_plot_component(p_sf, "guide-box-bottom")

# ---- assemble -------------------------------------------------------------------------------------------
col1 <- plot_grid(p_scof, p_w2w, p_svol, ncol = 1, labels = c("a", "b", "c"), label_size = 9)
col2 <- plot_grid(p_sdep, p_shd, p_comb, ncol = 1, labels = c("d", "e", "f"), label_size = 9)
col3 <- plot_grid(p_rg, p_rf, plot_grid(NULL, p_pool, NULL, nrow = 1, rel_widths = c(0.12, 1, 0.12)),
                  ncol = 1, labels = c("g", "h", ""), label_size = 9)
top    <- plot_grid(col1, col2, col3, nrow = 1)
bottom <- plot_grid(p_sg + theme(legend.position = "none"), p_sf + theme(legend.position = "none"),
                    nrow = 1, labels = c("i", "j"), label_size = 9)

ytop <- 0.972
stage <- function(x, lab) draw_label(lab, x = x, y = ytop, size = 9.5, fontface = "bold", colour = ink,
                                     fontfamily = "DejaVu Sans")
sub   <- function(x, lab) draw_label(lab, x = x, y = ytop - 0.018, size = 7, colour = muted, fontfamily = "DejaVu Sans")
arrow_at <- function(x0, x1) draw_line(x = c(x0, x1), y = c(ytop, ytop), colour = "#444444", size = 0.5,
                                       arrow = grid::arrow(length = grid::unit(1.6, "mm"), type = "closed"))
fig <- ggdraw() +
  draw_plot(top,    x = 0, y = 0.355, width = 1, height = 0.595) +
  draw_plot(bottom, x = 0, y = 0.035, width = 1, height = 0.255) +
  draw_plot(leg,    x = 0, y = 0.003, width = 1, height = 0.03) +
  stage(0.167, "1  Building form") + sub(0.167, "human KPIs") + arrow_at(0.285, 0.38) +
  stage(0.5,   "2  Microhabitats") + sub(0.5, "plant KPIs") + arrow_at(0.62, 0.715) +
  stage(0.833, "3  Plant diversity") + sub(0.833, "simulated") +
  draw_label("Sweet spots on the combined front: more planters do not mean higher richness",
             x = 0.5, y = 0.325, size = 9.5, fontface = "bold", colour = ink, fontfamily = "DejaVu Sans") +
  draw_label("Shaded band = range of the plant-only designs, dashed line = their median",
             x = 0.5, y = 0.305, size = 6.8, colour = muted, fontfamily = "DejaVu Sans")

ggsave("figures/main/Figure_summary.png", fig, width = 7.2, height = 9.2, dpi = 300, bg = "white",
       device = ragg::agg_png)  # special characters written as \u escapes so they also render in a C locale
message("Saved figures/main/Figure_summary.png")
