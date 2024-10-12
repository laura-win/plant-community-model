#https://bash-intro.rsquaredacademy.com/r-command-line
library(dplyr)
library(jsonlite)
library(stringr)
source("../functions_script.R")


####################################################################### 


controlfile_directory <- "IN/test_one_alternative_paper_2024/"

#####
##### Run the Model 


system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_test_one_alternative_paper_2024_R13_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)


















####
#### Make an Rds file from the output 


# if (file.exists("../Rds_files/test_one_alternative_paper_2023.Rds")) {
#   print("Remove old Rds file")
#   file.remove("../Rds_files/test_one_alternative_paper_2023.Rds")
# }
# 
# 
# 
# #make_df_from_json_strata <- function(controlfile_directory, save_directory, sim_name, noCells, sample)
# saveRDS(make_df_from_json_strata (controlfile_directory = controlfile_directory, 
#                                   save_directory ="../../../run_model/OUT/test_one_alternative_paper_2023/", # the last folder has the sim_name!
#                                   sim_name = "test_one_alternative_paper_2023", 
#                                   noCells = 1, 
#                                   sample = 1), 
#         file = "../Rds_files/test_one_alternative_paper_2023.Rds")



# for manual debugging of make_df_from_json_strata: 
# controlfile_directory <- "IN/comparison_with_RFate/"
# save_directory <- "../../../run_model/OUT/comparison_with_RFate/validation_no_shading_300/"
# sim_name <- "validation_no_shading_300"
# noCells <- 1
# sample <- 1
# file <- "../Rds_files/comparison_RFate_suitable.Rds"
