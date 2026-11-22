# Summary figure of the main findings (main text, end of the Results; reviewer comments R1.8 / R2.7).
#
# Three stages, compared across the three optimization scenarios (human-only, plant-only, combined):
#   1 Building form   - the three human KPIs (shape coefficient, window-to-wall ratio, soil volume)
#   2 Microhabitats   - the two plant KPIs (SD of soil depth, SD of shading) and the resulting number of
#                       unique shading x soil-depth combinations
#   3 Plant diversity - mean richness and number of unique community compositions per design, for the
#                       grassland and forest-fringe community
# Each small dot is one Pareto-front design; large dot and whiskers = median and range.
# Below: the key finding of each scenario in plain words.
#
# A second figure (figures/other/Figure_summary_richness_vs_planters.png) shows, for the combined front,
# mean richness per design against the number of planters with soil, compared with the range of the
# plant-only front (candidate for Supplementary Material S7).
#
# Inputs (no new simulations needed):
#   - KPIs per design: 03_optimization_grasshopper/<scenario>/all_alternatives_plant.xlsx
#   - richness per design: <results>/average_alpha_all.xlsx (hill_0_weighted_mean, as in Figures S5-13, S6-14)
#   - planters with soil and unique shading x soil-depth combinations per design:
#     <results>/regression_unique_combinations_vs_planters_sensitivity_data.csv
#   - unique community compositions per design: <results>/unique_compositions_<community>.xlsx
#     (as in Figures S5-19, S5-20, S6-20, S6-21)
#   All except the KPIs are written by the plant-only and combined scripts; run those first.
# Human-only designs have no soil (soil volume 0 in all designs), so no planters and no plants.
# Combined designs without soil ({49;1}, {49;5}, {49;11}) count as 0 planters, 0 combinations and
# 0 compositions, and have no richness.
#
# Output: figures/main/Figure_summary.png (+ figures/other/Figure_summary_richness_vs_planters.png)
# Run from this folder (05_diversity_analysis/):  Rscript summary_figure.R

base_dir <- ".."  # = analysis_pipeline/

suppressPackageStartupMessages({
  library(dplyr); library(tidyr); library(readxl); library(ggplot2); library(cowplot); library(ggrepel)
})
design_prefix <- "PH_"; source("figure_labels.R")  # design labels PH_3 instead of {49;3}
dir.create("figures/main", recursive = TRUE, showWarnings = FALSE)
dir.create("figures/other", recursive = TRUE, showWarnings = FALSE)

scenarios <- c("Human-only", "Plant-only", "Combined")
scen_col  <- c("Human-only" = "#8a8a8a", "Plant-only" = "#3d8b3d", "Combined" = "#2f6db5")
ink <- "#222222"; muted <- "#666666"; absent_col <- "#9a9a9a"
font <- "DejaVu Sans"
compact_limit <- 0.195   # shape coefficient of the human-only optimum (0.188-0.189), rounded up
results_dir <- c("Plant-only" = "plant_only_results", "Combined" = "combined_human_and_plants_results")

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
                  read_kpis("combined_human_plants_optimization", "Combined")) %>%
  mutate(Sdep = coalesce(Sdep, sDep))   # spelled sDep (plant-only) or Sdep (combined)
designs <- kpis %>% select(design, scenario)

habitat <- bind_rows(lapply(names(results_dir), function(s)
  read.csv(file.path(results_dir[[s]], "regression_unique_combinations_vs_planters_sensitivity_data.csv")) %>%
    transmute(design, planters = nrow_building_with_soil, combinations = unique_combinations, scenario = s)))
habitat <- designs %>% left_join(habitat, by = c("design", "scenario")) %>%
  mutate(planters = coalesce(planters, 0), combinations = coalesce(combinations, 0))

richness <- bind_rows(lapply(names(results_dir), function(s)
  read_excel(file.path(results_dir[[s]], "average_alpha_all.xlsx")) %>%
    transmute(design = alternative, community = habitat, value = hill_0_weighted_mean, scenario = s))) %>%
  filter(!is.na(value)) %>%
  mutate(community = recode(community, "Forest Fringe" = "Forest fringe"))

compositions <- bind_rows(lapply(names(results_dir), function(s) bind_rows(
  read_excel(file.path(results_dir[[s]], "unique_compositions_grassland.xlsx")) %>% mutate(community = "Grassland"),
  read_excel(file.path(results_dir[[s]], "unique_compositions_forest_fringe.xlsx")) %>% mutate(community = "Forest fringe")) %>%
  transmute(design = alternative, community, value = n_unique_compositions, scenario = s)))

# ---- panels ---------------------------------------------------------------------------------------------
summ <- function(d, ...) d %>% group_by(scenario, ...) %>%
  summarise(med = median(value), lo = min(value), hi = max(value), .groups = "drop")

theme_sum <- theme_minimal(base_size = 8, base_family = font) +
  theme(panel.grid.major.x = element_blank(), panel.grid.minor = element_blank(),
        panel.grid.major.y = element_line(colour = "#e6e6e6", linewidth = 0.3),
        axis.line.x = element_line(colour = "#999999", linewidth = 0.3),
        axis.text = element_text(colour = muted), axis.title = element_blank(),
        plot.title = element_text(size = 7.8, colour = ink, hjust = 0.5, lineheight = 1.05),
        plot.margin = margin(4, 6, 2, 6), legend.position = "none")
x_scen <- function() list(
  scale_x_continuous(breaks = 1:3, labels = c("Human-\nonly", "Plant-\nonly", "Com-\nbined"), limits = c(0.45, 3.75)),
  theme(axis.text.x = element_text(colour = scen_col, face = "bold", size = 6.8, lineheight = 0.9)))
note <- function(x, y, label) annotate("text", x = x, y = y, label = label, size = 2.2, colour = absent_col,
                                       lineheight = 0.9, family = font)

# one variable, scenarios on the x-axis
scen_panel <- function(d, title, fmt, absent = NULL, absent_label = "not an\nobjective", floor0 = TRUE) {
  d <- d %>% mutate(x = match(scenario, scenarios))
  s <- summ(d) %>% mutate(x = match(scenario, scenarios))
  p <- ggplot(d, aes(x, value, colour = scenario)) +
    geom_jitter(width = 0.12, height = 0, size = 0.9, alpha = 0.35, stroke = 0) +
    geom_errorbar(data = s, aes(y = med, ymin = lo, ymax = hi), width = 0.22, linewidth = 0.55) +
    geom_point(data = s, aes(y = med, fill = scenario), size = 2.2, shape = 21, colour = "white", stroke = 0.5) +
    geom_text(data = s, aes(y = med, label = fmt(med)), nudge_x = 0.2, hjust = 0, size = 2.3, colour = ink,
              family = font) +
    scale_colour_manual(values = scen_col) + scale_fill_manual(values = scen_col) +
    labs(title = title) + theme_sum + x_scen()
  if (floor0) p <- p + expand_limits(y = 0)
  if (!is.null(absent)) {
    yr <- range(c(if (floor0) 0, d$value))
    p <- p + note(match(absent, scenarios), if (floor0) yr[2] * 0.12 else mean(yr), absent_label)
  }
  p
}

# two communities per scenario: grassland (circle, left), forest fringe (triangle, right)
comm_shape <- c("Grassland" = 21, "Forest fringe" = 24)
comm_panel <- function(d, title, fmt) {
  off <- c("Grassland" = -0.17, "Forest fringe" = 0.17)
  d <- d %>% mutate(x = match(scenario, scenarios) + off[community])
  s <- summ(d, community) %>% mutate(x = match(scenario, scenarios) + off[community])
  ggplot(d, aes(x, value, colour = scenario)) +
    geom_jitter(width = 0.05, height = 0, size = 0.8, alpha = 0.3, stroke = 0) +
    geom_errorbar(data = s, aes(y = med, ymin = lo, ymax = hi), width = 0.12, linewidth = 0.5) +
    geom_point(data = s, aes(y = med, fill = scenario, shape = community), size = 2.1, colour = "white", stroke = 0.4) +
    geom_text(data = s, aes(y = med, label = fmt(med)), nudge_x = 0.1, hjust = 0, size = 2.1, colour = ink,
              family = font) +
    scale_colour_manual(values = scen_col) + scale_fill_manual(values = scen_col) +
    scale_shape_manual(values = comm_shape) +
    expand_limits(y = 0) + note(1, max(d$value) * 0.12, "none\n(no soil)") +
    labs(title = title) + theme_sum + x_scen()
}

kpi_panel <- function(var, title, fmt, absent, floor0 = TRUE)
  scen_panel(kpis %>% filter(scenario != absent) %>% transmute(design, scenario, value = .data[[var]]),
             title, fmt, absent = absent, floor0 = floor0)
f2 <- function(v) sprintf("%.2f", v)
f0 <- function(v) sprintf("%.0f", v)

# 1 building form: the three human KPIs
p_scof <- kpi_panel("Scof", "Shape coefficient (m\u00b2/m\u00b3)\nlower = more compact", f2, "Plant-only", floor0 = FALSE)
p_w2w  <- kpi_panel("W2W", "Window-to-wall ratio\nhigher = more daylight", f2, "Plant-only", floor0 = FALSE)
p_svol <- kpi_panel("Svol", "Soil volume (m\u00b3)\nlower = less structural load", f0, "Plant-only")
# 2 microhabitats: the two plant KPIs and the resulting number of conditions
p_sdep <- kpi_panel("Sdep", "SD of soil depth (m)\nhigher = more heterogeneous", f2, "Human-only")
p_shd  <- kpi_panel("Shd", "SD of shading\nhigher = more heterogeneous", f2, "Human-only")
p_comb <- scen_panel(habitat %>% transmute(design, scenario, value = combinations),
                     "Unique shading \u00d7 soil-depth\ncombinations", f0,
                     absent = "Human-only", absent_label = "none\n(no soil)")
# 3 plant diversity
p_rich <- comm_panel(richness, "Mean richness\n(PFGs per vegetated planter)", function(v) sprintf("%.1f", v))
p_cmp  <- comm_panel(compositions, "Unique community compositions\nper design", function(v) sprintf("%g", v))
# legend for the community symbols
leg_comm <- get_plot_component(
  ggplot(data.frame(community = factor(names(comm_shape), names(comm_shape)), x = 1, y = 1),
         aes(x, y, shape = community)) +
    geom_point(size = 2.2, fill = "#bbbbbb", colour = "#555555", stroke = 0.4) +
    scale_shape_manual(values = comm_shape, name = NULL) +
    theme_minimal(base_size = 7.5, base_family = font) +
    theme(legend.position = "bottom", legend.text = element_text(colour = ink),
          legend.key.size = grid::unit(3, "mm"), legend.margin = margin(0, 0, 0, 0)),
  "guide-box-bottom")
p_pool <- ggdraw() +
  draw_label("Species pool", y = 0.8, size = 7.6, fontface = "bold", colour = ink, fontfamily = font) +
  draw_label("Every design with soil,\nplant-only and combined,\nsupports all PFGs:\n12 grassland and\n13 forest fringe",
             y = 0.42, size = 7, colour = ink, lineheight = 1.15, fontfamily = font) +
  theme(plot.background = element_rect(fill = "#f6f6f4", colour = NA))

# ---- key findings ----------------------------------------------------------------------------------------
med <- function(d, s, ...) median(filter(d, scenario == s, ...)$value)
kv  <- function(var, s) median(kpis[[var]][kpis$scenario == s])
rb  <- richness %>% filter(scenario == "Plant-only", community == "Forest fringe") %>% pull(value) %>% min()
ff_comb <- richness %>% filter(scenario == "Combined", community == "Forest fringe")
# compact designs among the combined designs with soil (the designs without soil are excluded)
with_soil <- habitat$design[habitat$scenario == "Combined" & habitat$planters > 0]
n_compact <- sum(kpis$Scof[kpis$scenario == "Combined" & kpis$design %in% with_soil] <= compact_limit)
findings <- list(
  "Human-only" = sprintf(paste0("Most compact (shape coefficient %.2f) and\nmost daylight (window-to-wall ratio %.2f),\n",
                                "but no soil: no plants can grow."), kv("Scof", "Human-only"), kv("W2W", "Human-only")),
  "Plant-only" = sprintf(paste0("Highest SDs and highest mean richness\n(%.1f grassland, %.1f forest-fringe PFGs),\n",
                                "but fewer conditions (%.0f combinations)\nand compositions (%g and %g)."),
                         med(richness, "Plant-only", community == "Grassland"),
                         med(richness, "Plant-only", community == "Forest fringe"),
                         med(habitat %>% rename(value = combinations), "Plant-only"),
                         med(compositions, "Plant-only", community == "Grassland"),
                         med(compositions, "Plant-only", community == "Forest fringe")),
  "Combined"   = sprintf(paste0("Most conditions (%.0f combinations) and\ncompositions (%g and %g); %d designs\n",
                                "as compact as human-only; forest-fringe\nrichness of %d of %d designs within the\nplant-only range."),
                         med(habitat %>% rename(value = combinations), "Combined"),
                         med(compositions, "Combined", community == "Grassland"),
                         med(compositions, "Combined", community == "Forest fringe"),
                         n_compact, sum(ff_comb$value >= rb), nrow(ff_comb))
)
box <- function(s) ggdraw() +
  theme(plot.background = element_rect(fill = "white", colour = scen_col[[s]], linewidth = 0.9)) +
  draw_label(s, x = 0.05, y = 0.86, hjust = 0, vjust = 1, size = 8, fontface = "bold", colour = scen_col[[s]],
             fontfamily = font) +
  draw_label(findings[[s]], x = 0.05, y = 0.62, hjust = 0, vjust = 1, size = 6.9, colour = ink,
             lineheight = 1.2, fontfamily = font)

# ---- assemble -------------------------------------------------------------------------------------------
col1 <- plot_grid(p_scof, p_w2w, p_svol, ncol = 1, labels = c("a", "b", "c"), label_size = 9)
col2 <- plot_grid(p_sdep, p_shd, p_comb, ncol = 1, labels = c("d", "e", "f"), label_size = 9)
col3 <- plot_grid(p_rich, p_cmp, plot_grid(NULL, p_pool, NULL, nrow = 1, rel_widths = c(0.12, 1, 0.12)),
                  ncol = 1, labels = c("g", "h", ""), label_size = 9)
top   <- plot_grid(col1, col2, col3, nrow = 1)
boxes <- plot_grid(box("Human-only"), NULL, box("Plant-only"), NULL, box("Combined"), nrow = 1,
                   rel_widths = c(1, 0.04, 1, 0.04, 1))

ytop <- 0.975
stage <- function(x, lab) draw_label(lab, x = x, y = ytop, size = 9.5, fontface = "bold", colour = ink,
                                     fontfamily = font)
sub   <- function(x, lab) draw_label(lab, x = x, y = ytop - 0.018, size = 7, colour = muted, fontfamily = font)
arrow_at <- function(x0, x1) draw_line(x = c(x0, x1), y = c(ytop, ytop), colour = "#444444", size = 0.5,
                                       arrow = grid::arrow(length = grid::unit(1.6, "mm"), type = "closed"))
fig <- ggdraw() +
  draw_plot(top,      x = 0,    y = 0.175, width = 1,    height = 0.76) +
  draw_plot(leg_comm, x = 0.68, y = 0.925, width = 0.32, height = 0.02) +
  draw_plot(boxes,    x = 0.01, y = 0.01,  width = 0.98, height = 0.13) +
  draw_label("Key findings", x = 0.012, y = 0.158, hjust = 0, size = 8.5, fontface = "bold", colour = ink,
             fontfamily = font) +
  stage(0.167, "1  Building form") + sub(0.167, "human KPIs") + arrow_at(0.285, 0.38) +
  stage(0.5,   "2  Microhabitats") + sub(0.5, "plant KPIs") + arrow_at(0.62, 0.715) +
  stage(0.833, "3  Plant diversity") + sub(0.833, "simulated")

ggsave("figures/main/Figure_summary.png", fig, width = 7.2, height = 8.6, dpi = 300, bg = "white",
       device = ragg::agg_png)  # special characters written as \u escapes so they also render in a C locale
message("Saved figures/main/Figure_summary.png")

# ---- extra figure: richness vs. planters on the combined front (candidate for S7) -------------------------
band <- richness %>% filter(scenario == "Plant-only") %>% group_by(community) %>%
  summarise(lo = min(value), hi = max(value), med = median(value), .groups = "drop")
comb <- richness %>% filter(scenario == "Combined") %>%
  left_join(habitat %>% filter(scenario == "Combined") %>% select(design, planters), by = "design") %>%
  left_join(kpis %>% filter(scenario == "Combined") %>% select(design, Scof), by = "design") %>%
  left_join(band, by = "community") %>%
  mutate(compact = Scof <= compact_limit, in_band = value >= lo)
planter_panel <- function(hab) {
  d <- comb %>% filter(community == hab)
  b <- band %>% filter(community == hab)
  ggplot(d, aes(planters, value)) +
    annotate("rect", xmin = 12, xmax = 6000, ymin = b$lo, ymax = b$hi, fill = scen_col["Plant-only"], alpha = 0.13) +
    annotate("segment", x = 12, xend = 6000, y = b$med, yend = b$med, colour = scen_col["Plant-only"],
             linewidth = 0.4, linetype = "22") +
    annotate("text", x = 13, y = b$hi, label = "range on the plant-only front", hjust = 0, vjust = -0.6,
             size = 2.2, colour = scen_col["Plant-only"], family = font) +
    geom_point(aes(shape = compact), colour = scen_col["Combined"], fill = scen_col["Combined"],
               size = 1.9, stroke = 0.7) +
    geom_text_repel(data = filter(d, compact), aes(label = design), size = 2.1, colour = muted, family = font,
                    min.segment.length = 0, segment.size = 0.2, seed = 1, box.padding = 0.3) +
    scale_shape_manual(values = c(`TRUE` = 21, `FALSE` = 1),
                       labels = c(`TRUE` = "as compact as human-only optimum", `FALSE` = "less compact"), name = NULL) +
    scale_x_log10(limits = c(12, 6000), breaks = c(20, 50, 200, 500, 2000, 5000), labels = scales::label_comma()) +
    expand_limits(y = c(0, b$hi * 1.09)) +
    labs(title = paste0(hab, ": ", sum(d$in_band), " of ", nrow(d), " combined designs within the plant-only range"),
         x = "Planters with soil (log scale)", y = "Mean richness (PFGs per vegetated planter)") +
    theme_sum + theme(axis.title = element_text(size = 7, colour = ink),
                      axis.line.y = element_line(colour = "#999999", linewidth = 0.3),
                      panel.grid.major.x = element_line(colour = "#f0f0f0", linewidth = 0.3),
                      legend.position = "bottom", legend.text = element_text(size = 6.8, colour = ink))
}
p_pg <- planter_panel("Grassland"); p_pf <- planter_panel("Forest fringe")
fig2 <- plot_grid(plot_grid(p_pg + theme(legend.position = "none"), p_pf + theme(legend.position = "none"),
                            nrow = 1, labels = c("a", "b"), label_size = 9),
                  get_plot_component(p_pf, "guide-box-bottom"), ncol = 1, rel_heights = c(1, 0.08))
ggsave("figures/other/Figure_summary_richness_vs_planters.png", fig2, width = 7.2, height = 3.4, dpi = 300,
       bg = "white", device = ragg::agg_png)
message("Saved figures/other/Figure_summary_richness_vs_planters.png")
