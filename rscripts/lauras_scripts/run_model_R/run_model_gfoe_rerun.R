#https://bash-intro.rsquaredacademy.com/r-command-line
library(dplyr)
library(jsonlite)
library(stringr)
source("../functions_script.R")

sample_size <- 1



####################################################################### All Timesteps, depth 100, all shading classes in cell
# for now I do not need a runner script for this because I do not need samples currently 

controlfile_directory <- "IN/gfoe_rerun_in_new_model/"
output_directory <- "gfoe_rerun_in_new_model"

#####
##### Run the Model 

########################################### Full Light 

system2(command = "../../../out/Model_Linux_1.0.2",
          args    = c(paste0("-f ",controlfile_directory,"controlfile_gfoe_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
          wait = TRUE)



####
#### Make an Rds file from the output 

#make_df_from_json_strata <- function(controlfile_directory, sim_name, noCells, sample)
if (file.exists("../Rds_files/gfoe_rerun.Rds")) {
  print("Remove old Rds file")
  file.remove("../Rds_files/.Rds")
}
saveRDS(make_df_from_json_strata (controlfile_directory, paste0("../../../run_model/OUT/",output_directory ,"/"),"gfoe", 1, 1), file = "../Rds_files/gfoe_rerun")