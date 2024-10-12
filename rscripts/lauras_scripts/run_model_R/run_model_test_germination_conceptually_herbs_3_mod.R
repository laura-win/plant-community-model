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


system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_0_shading_1100_depth_herbs_3_mod_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = FALSE)

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_0.17_shading_1100_depth_herbs_3_mod_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = FALSE)

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_0.5_shading_1100_depth_herbs_3_mod_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = FALSE)

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_0.83_shading_1100_depth_herbs_3_mod_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = FALSE)

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_1_shading_1100_depth_herbs_3_mod_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = FALSE)



# output_df_all <- rbind(output_0 <- read_delim(paste0("../../../run_model/OUT/fundamental_niche_R13_R51/","one_cell_0_shading_1100_depth_herbs_3_mod/", "biomass_stratum.csv"),delim = ";", escape_double = FALSE, trim_ws = TRUE),
#                        output_0.17 <- read_delim(paste0("../../../run_model/OUT/fundamental_niche_R13_R51/","one_cell_0.17_shading_1100_depth_herbs_3_mod/", "biomass_stratum.csv"),delim = ";", escape_double = FALSE, trim_ws = TRUE),
#                        output_0.5 <- read_delim(paste0("../../../run_model/OUT/fundamental_niche_R13_R51/","one_cell_0.5_shading_1100_depth_herbs_3_mod/", "biomass_stratum.csv"),delim = ";", escape_double = FALSE, trim_ws = TRUE),
#                        output_0.83 <- read_delim(paste0("../../../run_model/OUT/fundamental_niche_R13_R51/","one_cell_0.83_shading_1100_depth_herbs_3_mod/", "biomass_stratum.csv"),delim = ";", escape_double = FALSE, trim_ws = TRUE),
#                        output_1 <- read_delim(paste0("../../../run_model/OUT/fundamental_niche_R13_R51/","one_cell_1_shading_1100_depth_herbs_3_mod/", "biomass_stratum.csv"),delim = ";", escape_double = FALSE, trim_ws = TRUE))
# 
# 
# saveRDS(output_df_all, "../../../run_model/OUT/fundamental_niche_R13_R51/output_df_herb_3_mod.Rds")
# 
# 
# 







