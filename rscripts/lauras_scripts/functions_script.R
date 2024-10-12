library(dplyr)
library(jsonlite)

# controlfile_directory <- "IN/vary_shading_and_soil_depth/"
# sim_name <- "vary_s_fl_5"
# sample <- "1"
# save_directory <- "//wsl.localhost/Ubuntu//home/haussperling/plantmodel/run_model/OUT/vary_shading_and_soil_depth/"
# t <- 1
# noPFG <- 16
# noStratum <- 8
# noCells <- 1


# When this function is failing, have you provided the sample in the controlfile name, this is necessary also when only running one file?

make_df_from_json_strata <- function(controlfile_directory, save_directory, sim_name, noCells, sample){
  
  df_all <- data.frame("cell" = c(),
                       "time_step" = c(),
                       "pfg" = c(),
                       "biomass" = c(),
                       "stratum" = c())

    #controlfile <- jsonlite::fromJSON(txt = paste0("//wsl.localhost/Ubuntu/home/haussperling/plantmodel/run_model/",controlfile_directory ,"controlfile_", sim_name,"_",sample,".json"), simplifyVector = TRUE, flatten = TRUE)
    controlfile <- jsonlite::fromJSON(txt = paste0("../../../run_model/",controlfile_directory ,"controlfile_", sim_name,"_",sample,".json"), simplifyVector = TRUE, flatten = TRUE)
  
    # system2(command = "echo",
    #         args    = c("################## Controlfile was read in successfully to make a Dataframe out of the Plant Model Output ####################################"),
    #         wait = TRUE)
    
  for (t in controlfile$SaveYears){ # these are the timesteps saved

      file_name <- paste0(save_directory, "biomass_", t, "_stratum.json")

      # Read in the output json file
      json_plantbiomass <- jsonlite::fromJSON(txt = paste0(file_name))
      
      
      cells <- rep(names(json_plantbiomass[1]), length(controlfile$listPlantFunctionalGroups)*controlfile$NoStrata)
      timestep <- rep(t, length(controlfile$listPlantFunctionalGroups)*controlfile$NoStrata)
      
      species_vector <- c()
      
      for (j in 1:length(controlfile$listPlantFunctionalGroups)){
        species_vector <- c(species_vector, rep(names(json_plantbiomass[[1]][j]), controlfile$NoStrata) )
      }

      strata <- 0:(controlfile$NoStrata-1)
      
      biomass_vector <- c()
      
      for (i in 1:noCells){
        for (j in 1:length(controlfile$listPlantFunctionalGroups)){
          for(s in 1:controlfile$NoStrata){
            biomass_vector <- c(biomass_vector, json_plantbiomass[[i]][[j]][s])  
          }
        }
      }
      
      
      
      ##### create a data frame from the vectors
      
      plant_model_df <- data.frame("cell" = cells,
                                   "time_step" = timestep,
                                   "pfg" = species_vector,
                                   "biomass" = biomass_vector,
                                   "stratum" = strata)
      
      plant_model_df <- plant_model_df %>% mutate_at(vars(cell, 
                                                          time_step, 
                                                          pfg), factor)
      
      plant_model_df
      
      
      df_all <- rbind(df_all, plant_model_df) 
      
      
  }
    
    df_all
}
  






#################################################

# Save the df with the abiotic data in the cell 
# this function is also used in the run_model Rscripts as in .... the Rds file "Species1_alone_s_hs_100" will be overridden ....

# df <- make_df_from_json_strata(controlfile_directory, save_directory,"Species1_alone_s_hs_100", 1, 1)
# # here put in df, the abiotic data json and the name of the Rds file, I will take the simname 
# add_abiotic_data_simulation_and_make_Rds(df,
#                                          "s_hs_100.json",
#                                          "Species1_alone_s_hs_100")

add_abiotic_data_simulation_and_make_Rds <- function(df, json_shading_soil_depth, Rds_fil_name){
  
  #abiotic_data <- jsonlite::fromJSON(txt = paste0("//wsl.localhost/Ubuntu/home/haussperling/plantmodel/tests/IN/nine.json"), simplifyVector = TRUE, flatten = TRUE)
  abiotic_data <- jsonlite::fromJSON(txt = paste0("../../../run_model/IN/", json_shading_soil_depth), simplifyVector = TRUE, flatten = TRUE)
  

  shading_vector <- c()
  depth_vector <- c()
  cell_vector <- c()
  
  for (i in 1:length(abiotic_data)){
    depth_vector <- c(depth_vector, abiotic_data[[i]]["DEPTH"])
    shading_vector <- c(shading_vector, abiotic_data[[i]]["SHADING"])
    cell_vector <- names(abiotic_data)[i]
  }
  
  df_abiotic <- data.frame("shading" = shading_vector,
                           "depth" = depth_vector, 
                           "cell" = cell_vector)
                           
  
  
  df <- df %>% left_join(df_abiotic, by = "cell")
  
  file_name <- paste0("../Rds_files/",Rds_fil_name, ".Rds")
  
  if (file.exists(file_name)) {
    print("Remove old Rds file")
    file.remove(file_name)
  }
  
  saveRDS(df, file = file_name)
  
}



