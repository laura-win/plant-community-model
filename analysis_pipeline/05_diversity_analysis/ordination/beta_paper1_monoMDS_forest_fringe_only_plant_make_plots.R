
library(dplyr)
library(tidyr)
library(purrr)
library(vegan)
library(readr)
library(ggplot2)

# ---------------------------------------------------------
# Helper: timestamped message
# ---------------------------------------------------------
log_msg <- function(txt) {
  message(sprintf("[%s] %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S"), txt))
}





# ---------------------------------------------------------
# 1. Load data
# ---------------------------------------------------------
log_msg("Loading raster and processed_plant_list data...")

R51_raster <- readRDS("beta_paper1_input/R51_raster.Rds") %>%
  filter(time_step == 75) %>%
  select(cell, pfg, biomass_sum)

processed_plant_list <- readRDS("beta_paper1_input/processed_plant_list.Rds")
raster <- read_csv("beta_paper1_input/raster.csv")


envfit_stats <- readRDS(file = "beta_paper1_output/only_plant_forest_fringe/envfit_stats.Rds")
# NOTE (repository version): nmds_global.Rds (0.5-2 GB) is not included; it is only inspected with str()
# and not used for the plots, so it is not loaded here.
# nmds_global <- readRDS(file = "beta_paper1_output/only_plant_forest_fringe/nmds_global.Rds")
scores_global <- readRDS(file = "beta_paper1_output/only_plant_forest_fringe/scores_global.Rds")
vectors_global <- readRDS(file = "beta_paper1_output/only_plant_forest_fringe/vectors_global.Rds")

# Structure (compact)
str(envfit_stats)
# str(nmds_global)
str(scores_global)
str(vectors_global)
# 
# # Glimpse (tidyverse-friendly)
# dplyr::glimpse(envfit_stats)
# dplyr::glimpse(nmds_global)
# dplyr::glimpse(scores_global)
# dplyr::glimpse(vectors_global)
# 
# # Print first rows
# head(envfit_stats)
# head(nmds_global)
# head(scores_global)
# head(vectors_global)



log_msg("Data loaded successfully.")


ndms_plot_global <-ggplot(scores_global, aes(MDS1, MDS2)) +
  geom_point(
    aes(
      colour = shading,
      shape = as.factor(depth),
      size = shading
    ),
    alpha = 0.4
  ) +
  scale_size_continuous(range = c(1, 3), guide = "none") +
  geom_segment(
    data = vectors_global,
    aes(x = 0, y = 0, xend = MDS1, yend = MDS2),
    arrow = arrow(length = unit(0.3, "cm")),
    colour = "black"
  ) +
  geom_text(
    data = vectors_global,
    aes(x = MDS1, y = MDS2, label = variable),
    colour = "black",
    vjust = -0.5
  ) +
  coord_fixed() +
  theme_minimal() +
  scale_colour_viridis_c(option = "inferno", direction = -1, limits = c(0, 1)) +
  labs(
    title = "title",
    subtitle = "Colour = shading gradient; Shape = soil depth",
    colour = "Shading",
    shape = "Depth", 
    x = "NMDS1", 
    y = "NMDS2"
  )

ggsave(
  filename = "ndms_plot_global.png",
  plot = ndms_plot_global,
  width = 9,
  height = 4
)



plot_highlight_building <- function(scores_global, vectors_global, target_building) {
  
  scores_global <- scores_global %>%
    mutate(is_target = building == target_building)
  
  ggplot() +
    # grey background points
    geom_point(
      data = scores_global %>% filter(!is_target),
      aes(MDS1, MDS2, shape = as.factor(depth)),
      colour = "grey70",
      size = 2,
      alpha = 0.4
    ) +
    
    # coloured target building
    geom_point(
      data = scores_global %>% filter(is_target),
      aes(
        MDS1, MDS2,
        colour = shading,
        shape = as.factor(depth)
      ),
      size = 2,
      alpha = 0.8
    ) +
    
    scale_colour_viridis_c(option = "inferno", direction = -1, limits = c(0, 1)) +
    
    geom_segment(
      data = vectors_global,
      aes(x = 0, y = 0, xend = MDS1, yend = MDS2),
      arrow = arrow(length = unit(0.3, "cm")),
      colour = "black"
    ) +
    geom_text(
      data = vectors_global,
      aes(x = MDS1, y = MDS2, label = variable),
      colour = "black",
      vjust = -0.5
    ) +
    
    coord_fixed() +
    theme_minimal() +
    labs(
      title = paste("NMDS – Highlighting", target_building),
      subtitle = "Highlighted building coloured by shading; all others in grey",
      x = "NMDS1",
      y = "NMDS2",
      colour = "Shading",
      shape = "Depth"
    )
}


all_buildings <- unique(scores_global$building)

plots <- lapply(all_buildings, function(b) {
  plot_highlight_building(scores_global, vectors_global, b)
})

names(plots) <- all_buildings


for (b in all_buildings) {
  ggsave(
    filename = paste0("NMDS_highlight_", b, ".png"),
    plot = plots[[b]],
    width = 9,
    height = 4
  )
}


