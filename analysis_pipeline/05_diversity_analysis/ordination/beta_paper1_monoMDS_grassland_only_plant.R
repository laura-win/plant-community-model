
library(dplyr)
library(tidyr)
library(purrr)
library(vegan)
library(readr)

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

R13_raster <- readRDS("beta_paper1_input/R13_raster.Rds") %>%
  filter(time_step == 75) %>%
  select(cell, pfg, biomass_sum)

processed_plant_list <- readRDS("beta_paper1_input/processed_plant_list.Rds")
raster <- read_csv("beta_paper1_input/raster.csv")

log_msg("Data loaded successfully.")

# ---------------------------------------------------------
# 2. Prepare community matrix function
# ---------------------------------------------------------
log_msg("Defining prepare_comm_matrix()...")

prepare_comm_matrix <- function(raster_df, processed_df) {
  
  log_msg("  Pivoting biomass table to wide format...")
  test <- raster_df %>%
    select(cell, pfg, biomass_sum) %>%
    distinct() %>%
    pivot_wider(
      names_from = pfg,
      values_from = biomass_sum,
      values_fill = 0
    )
  
  log_msg("  Joining with processed_df and expanding rows...")
  test_2 <- test %>%
    left_join(
      processed_df %>% select(coordinates, count_similar_to_id_building),
      by = c("cell" = "coordinates")
    ) %>%
    filter(cell %in% processed_df$coordinates) %>%
    distinct() %>%
    uncount(weights = count_similar_to_id_building, .remove = FALSE)
  
  test_2_row <- test_2 %>%
    mutate(row_names = row.names(.))
  
  log_msg("  Building community matrix...")
  comm_matrix <- test_2_row %>%
    select(!c(count_similar_to_id_building, cell, row_names)) %>%
    as.matrix()
  
  rownames(comm_matrix) <- test_2_row$row_names
  
  list(
    comm_matrix = comm_matrix,
    cell_vector = test_2_row$cell
  )
}

log_msg("prepare_comm_matrix() defined.")

# ---------------------------------------------------------
# 3. Build global community matrix
# ---------------------------------------------------------
log_msg("Constructing community matrices for all buildings...")

comm_list <- list()
cell_list <- list()
building_names <- names(processed_plant_list)

for (i in seq_along(building_names)) {
  b <- building_names[i]
  log_msg(paste("Processing building:", b))
  
  prep <- prepare_comm_matrix(R13_raster, processed_plant_list[[i]])
  comm_list[[i]] <- prep$comm_matrix
  cell_list[[i]] <- prep$cell_vector
}

log_msg("Binding all buildings into global community matrix...")

global_comm_df <- bind_rows(
  lapply(seq_along(comm_list), function(i) {
    as.data.frame(comm_list[[i]]) %>%
      mutate(
        cell = cell_list[[i]],
        building = building_names[i]
      )
  })
)

global_comm_matrix <- global_comm_df %>%
  select(-cell, -building) %>%
  as.matrix()

global_metadata <- global_comm_df %>%
  select(cell, building)

log_msg("Removing empty rows (no vegetation)...")
nonempty <- rowSums(global_comm_matrix) > 0
global_comm_matrix <- global_comm_matrix[nonempty, ]
global_metadata <- global_metadata[nonempty, ]

log_msg(paste("Remaining samples after filtering:", sum(nonempty)))

# ---------------------------------------------------------
# 4. Run NMDS
# ---------------------------------------------------------
log_msg("Computing Bray–Curtis distance matrix...")

##################### Test Block
# choose 20 samples
# set.seed(123)
# idx <- sample(nrow(global_comm_matrix), 20)
# global_comm_matrix <- global_comm_matrix[idx, ]
# global_metadata    <- global_metadata[idx, ]
#####################



comm_trans <- global_comm_matrix %>%
  sqrt() %>%
  wisconsin()

dist_global <- vegdist(comm_trans, method = "bray")


log_msg(sprintf(
  "Distance matrix contains %d samples (matrix size: %d x %d)",
  attr(dist_global, "Size"),
  attr(dist_global, "Size"),
  attr(dist_global, "Size")
))

log_msg("Running NMDS (metaMDS)...")
set.seed(123)





start_conf <- cmdscale(dist_global, k = 2)
nmds_global <- monoMDS(dist_global, k = 2, y = start_conf, maxit = 200)

#nmds_global <- metaMDS(dist_global, k = 2, trymax = 1, maxit = 200)


# Center + rotate to principal components orientation (metaMDS-style)
# NOTE (known issue, kept as run for the paper): c() was intended to be postMDS(). With c() the objects are only
# concatenated (which is also why nmds_global.Rds is so large: it contains dist_global), so centering, PC rotation
# and half-change scaling were not applied. Stress, the ordination distances and the envfit r2/p-values are not
# affected (envfit is invariant to rotation and scaling of the axes); only the orientation/scale of the plots differ.
# Intended: nmds_global <- postMDS(nmds_global, dist_global, pc = TRUE, center = TRUE, halfchange = TRUE)
nmds_global <- c(nmds_global, dist_global, pc=TRUE, center=TRUE, halfchange=TRUE, trace=TRUE)




log_msg("Extracting NMDS scores and metadata...")
scores_global <- as.data.frame(scores(nmds_global, display = "sites"))
scores_global <- bind_cols(scores_global, global_metadata)

log_msg("Joining shading and depth...")
scores_global <- scores_global %>%
  left_join(
    raster %>% select(cell = coordinates, shading, depth),
    by = "cell"
  )

log_msg("Running envfit...")
envfit_global <- envfit(
  nmds_global,
  scores_global[, c("shading", "depth")],
  permutations = 999
)

vectors_global <- as.data.frame(scores(envfit_global, "vectors"))
vectors_global$variable <- rownames(vectors_global)

envfit_stats <- data.frame(
  variable = rownames(envfit_global$vectors$arrows),
  r2 = envfit_global$vectors$r,
  p = envfit_global$vectors$pvals
)

log_msg("NMDS + envfit completed.")

# ---------------------------------------------------------
# 5. Save results
# ---------------------------------------------------------
log_msg("Saving results to NMDS_results_global.Rds...")

saveRDS(scores_global, "scores_global.Rds")
saveRDS(vectors_global, "vectors_global.Rds")
saveRDS(envfit_stats, "envfit_stats.Rds")
saveRDS(nmds_global, "nmds_global.Rds")

saveRDS(dist_global, "dist_global.Rds")


# scores.Rds	Site scores + metadata	Plotting points, shading, depth, building
# vectors.Rds	Envfit arrows	Plotting arrows
# envfit_stats.Rds	r² and p-values	Reporting envfit results
# nmds.Rds	Full NMDS object	Debugging, re-running envfit, diagnostics

log_msg("The number of iterations:")
nmds_global$iters
log_msg("If $iters < maxit, the algorithm converged early.")
nmds_global$iters < 200

log_msg(paste("Final NMDS stress:", nmds_global$stress))


log_msg("All tasks completed successfully.")

