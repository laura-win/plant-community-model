
library(dplyr)
library(readr)
library(jsonlite)
library(purrr)
library(ggplot2)
library(stringr)
library(stringr)
library(scales)
library(tidyr)
library(vegan)



print("load in data") 

# path updated for the repository (file is in inputs/); not used further in this script
parameters <- read.delim(file = "inputs/parameters_after_grenoble_january_potentail_fecundity_calculated_mean.csv", sep = ",")

# raster abiotic data
# path updated for the repository (identical file in raster/); not used further in this script
raster <- read_csv("raster/raster.csv")


subfolders <- c("raster/R13_raster/OUT/",
                "raster/R51_raster/OUT/")


R13_raster <- read_delim("raster/R13_raster/OUT/biomass_stratum.csv",
           delim = ";", escape_double = FALSE, trim_ws = TRUE)
R51_raster <- read_delim("raster/R51_raster/OUT/biomass_stratum.csv",
                         delim = ";", escape_double = FALSE, trim_ws = TRUE)


R13_raster <- R13_raster %>% mutate(habitat = "R13")
R51_raster <- R51_raster %>% mutate(habitat = "R51")


R13_raster <- R13_raster %>%
  mutate(cell = as.factor(cell),
         time_step = as.factor(time_step),
         pfg = as.factor(pfg))

R51_raster <- R51_raster %>%
  mutate(cell = as.factor(cell),
         time_step = as.factor(time_step),
         pfg = as.factor(pfg))


print("Calculate the presence and absence of the pfgs in the output") 
# Calculate the presence and absence of the pfgs in the output 
calculate_presence <- function(data) {
  
  data <- data %>%
    filter(stratum > 0) %>% 
    group_by(cell, time_step, pfg) %>%
    unique() %>% 
    mutate(biomass_sum = sum(biomass, na.rm = TRUE)) %>% 
    mutate(presence = ifelse(biomass_sum > 0, 1, 0)) %>%
    ungroup()
  
  return(data)
}

######## Use calculate_presence
R13_raster <- calculate_presence(R13_raster)
R51_raster <- calculate_presence(R51_raster)



calculate_richness <- function(df, df_name) {
  # Calculate alpha richness per cell and time_step
  df_alpha <- df %>%
    filter(presence == 1) %>%
    group_by(cell, time_step) %>%
    summarise(alpha_cell_richness = n_distinct(pfg), .groups = "drop")
  
  # Join/mutate the alpha richness into the original dataframe
  df_final <- df %>%
    left_join(df_alpha, by = c("cell", "time_step")) %>%
    mutate(alpha_cell_richness = replace_na(alpha_cell_richness, 0))  # 0 if no pfg present
  
  df_final <- df_final %>% ungroup()
  
  # Global assign
  return(df_final)
}

######## Use calculate_richness
R13_raster <- calculate_richness(R13_raster)
R51_raster <- calculate_richness(R51_raster)


calculate_hill <- function(df) {
  # Ensure unique rows per cell, time_step, pfg
  df_short <- df %>%
    select(cell, time_step, pfg, biomass_sum) %>%
    distinct()
  
  # Pivot to wide format
  community_wide <- df_short %>%
    pivot_wider(names_from = pfg, values_from = biomass_sum, values_fill = 0)
  
  # Prepare community matrix (drop identifiers)
  comm_matrix <- as.matrix(community_wide %>% select(-cell, -time_step))
  
  # Calculate Hill numbers
  hill_0 <- specnumber(comm_matrix)
  hill_1 <- exp(diversity(comm_matrix, index = "shannon"))
  hill_2 <- diversity(comm_matrix, index = "invsimpson")
  
  # Build output tibble with metadata and metrics
  hill_df <- community_wide %>%
    select(cell, time_step) %>%
    mutate(hill_0 = hill_0,
           hill_1 = hill_1,
           hill_2 = hill_2)
  
  return(hill_df)
}

######## Use calculate_hill
hill_R13_raster <- calculate_hill(R13_raster)

# NOTE (repository version): this line was missing in the script version used, although hill_R51_raster is saved below.
# hill_R51_raster.Rds was computed with this same function; recomputing it from outputs/R51_raster.Rds reproduces
# the provided file exactly (all.equal() == TRUE, checked Nov 2026).
hill_R51_raster <- calculate_hill(R51_raster)


# Save the data
saveRDS(R13_raster, "R13_raster.Rds")
saveRDS(R51_raster, "R51_raster.Rds")


saveRDS(hill_R13_raster, "hill_R13_raster.Rds")
saveRDS(hill_R51_raster, "hill_R51_raster.Rds")

