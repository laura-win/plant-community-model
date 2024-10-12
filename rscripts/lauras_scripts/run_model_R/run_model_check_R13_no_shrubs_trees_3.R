#https://bash-intro.rsquaredacademy.com/r-command-line
library(dplyr)
library(jsonlite)
library(stringr)
library(readr)
source("../functions_script.R")


####################################################################### 


controlfile_directory <- "IN/fundamental_niche_R13_R51/"

#####
##### Run the Model 


# system2(command = "../../../out/Model_Linux_1.0.2",
#         args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_0_shading_1100_depth_R13_no_shrubs_trees_3_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
#         wait = TRUE)
# 
# system2(command = "../../../out/Model_Linux_1.0.2",
#         args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_0.17_shading_1100_depth_R13_no_shrubs_trees_3_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
#         wait = TRUE)
# 
# system2(command = "../../../out/Model_Linux_1.0.2",
#         args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_0.5_shading_1100_depth_R13_no_shrubs_trees_3_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
#         wait = TRUE)
# 
# system2(command = "../../../out/Model_Linux_1.0.2",
#         args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_0.83_shading_1100_depth_R13_no_shrubs_trees_3_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
#         wait = TRUE)
# 
# system2(command = "../../../out/Model_Linux_1.0.2",
#         args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_1_shading_1100_depth_R13_no_shrubs_trees_3_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
#         wait = TRUE)




csv_folder_name <- c()
  csv_folder_name <- c(csv_folder_name, paste0("one_cell_0_shading_1100_depth_R13_no_shrubs_trees_3/"))
  csv_folder_name <- c(csv_folder_name, paste0("one_cell_0.17_shading_1100_depth_R13_no_shrubs_trees_3/"))
  csv_folder_name <- c(csv_folder_name, paste0("one_cell_0.5_shading_1100_depth_R13_no_shrubs_trees_3/"))
  csv_folder_name <- c(csv_folder_name, paste0("one_cell_0.83_shading_1100_depth_R13_no_shrubs_trees_3/"))
  csv_folder_name <- c(csv_folder_name, paste0("one_cell_1_shading_1100_depth_R13_no_shrubs_trees_3/"))


output_df_all <- data.frame()
for (folder_name in csv_folder_name){

  output <- read_delim(paste0("../../../run_model/OUT/fundamental_niche_R13_R51/",folder_name, "biomass_stratum.csv"),delim = ";", escape_double = FALSE, trim_ws = TRUE)
  output <- output %>% mutate(simulation = folder_name)
  number_before_shading <- sub(".*_(\\d+\\.?\\d*)_shading.*", "\\1", folder_name)
  output <- output %>% mutate(shading = number_before_shading)
  output_df_all <- rbind(output_df_all, output)

  # Use sub to remove everything before and including "depth_" and the trailing slash
  output_df_all$simulation <- sub(".*depth_", "", output_df_all$simulation)
  output_df_all$simulation <- sub("/$", "", output_df_all$simulation)
}

saveRDS(output_df_all, "../../../run_model/OUT/fundamental_niche_R13_R51/output_df_R13_no_shrubs_trees_3.Rds")

