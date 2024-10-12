#https://bash-intro.rsquaredacademy.com/r-command-line
library(dplyr)
library(jsonlite)
library(stringr)
source("../functions_script.R")

vector_light <- c("s_fs","s_hs","s_fl")
vector_depth <- c(5, 20, 30, 50, 70, 100)
sample_size <- 1



####################################################################### All Timesteps, depth 100, all shading classes in cell
# for now I do not need a runner script for this because I do not need samples currently 

controlfile_directory <- "IN/check_light_calculation/"
save_directory <- "/home/haussperling/plantmodel/run_model/OUT/check_light_calculation/"


#### Make an Rds file from the output 
# Here also put the name that you define later in the saveRDS!

#make_df_from_json_strata <- function(controlfile_directory, sim_name, noCells, sample)
#sim_name <- paste0(simulation_prefix, "_", light,"_", depth)



# here I need the sim_name, number of cells and the sampleID, controlfile directory and saving directory are given at the bginning of this file 

############################## Species 1 alone
df <- make_df_from_json_strata(controlfile_directory, save_directory,"Species1_alone_s_fl_100", 1, 1)
# here put in df, the abiotic data json and the name of the Rds file, I will take the simname 
add_abiotic_data_simulation_and_make_Rds(df,
                                         "s_fl_100.json",
                                         "Species1_alone_s_fl_100")


df <- make_df_from_json_strata(controlfile_directory, save_directory,"Species1_alone_s_hs_100", 1, 1)
# here put in df, the abiotic data json and the name of the Rds file, I will take the simname 
add_abiotic_data_simulation_and_make_Rds(df,
                                         "s_hs_100.json",
                                         "Species1_alone_s_hs_100")

df <- make_df_from_json_strata(controlfile_directory, save_directory,"Species1_alone_s_fs_100", 1, 1)
# here put in df, the abiotic data json and the name of the Rds file, I will take the simname 
add_abiotic_data_simulation_and_make_Rds(df,
                                         "s_fs_100.json",
                                         "Species1_alone_s_fs_100")

system2(command = "echo",
        args    = "Made df and Rds for Simulation for Species 1",
        stdout = TRUE)

############################## Species 11 alone
df <- make_df_from_json_strata(controlfile_directory, save_directory,"Species11_alone_s_fl_100", 1, 1)
# here put in df, the abiotic data json and the name of the Rds file, I will take the simname 
add_abiotic_data_simulation_and_make_Rds(df,
                                         "s_fl_100.json",
                                         "Species11_alone_s_fl_100")

df <- make_df_from_json_strata(controlfile_directory, save_directory,"Species11_alone_s_hs_100", 1, 1)
# here put in df, the abiotic data json and the name of the Rds file, I will take the simname 
add_abiotic_data_simulation_and_make_Rds(df,
                                         "s_hs_100.json",
                                         "Species11_alone_s_hs_100")

df <- make_df_from_json_strata(controlfile_directory, save_directory,"Species11_alone_s_fs_100", 1, 1)
# here put in df, the abiotic data json and the name of the Rds file, I will take the simname 
add_abiotic_data_simulation_and_make_Rds(df,
                                         "s_fs_100.json",
                                         "Species11_alone_s_fs_100")

system2(command = "echo",
        args    = "Made df and Rds for Simulation for Species 11",
        stdout = TRUE)

############################## Species 21 alone
df <- make_df_from_json_strata(controlfile_directory, save_directory,"Species21_alone_s_fl_100", 1, 1)
# here put in df, the abiotic data json and the name of the Rds file, I will take the simname 
add_abiotic_data_simulation_and_make_Rds(df,
                                         "s_fl_100.json",
                                         "Species21_alone_s_fl_100")

df <- make_df_from_json_strata(controlfile_directory, save_directory,"Species21_alone_s_hs_100", 1, 1)
# here put in df, the abiotic data json and the name of the Rds file, I will take the simname 
add_abiotic_data_simulation_and_make_Rds(df,
                                         "s_hs_100.json",
                                         "Species21_alone_s_hs_100")

df <- make_df_from_json_strata(controlfile_directory, save_directory,"Species21_alone_s_fs_100", 1, 1)
# here put in df, the abiotic data json and the name of the Rds file, I will take the simname 
add_abiotic_data_simulation_and_make_Rds(df,
                                         "s_fs_100.json",
                                         "Species21_alone_s_fs_100")


system2(command = "echo",
        args    = "Made df and Rds for Simulation for Species 21",
        stdout = TRUE)

############################## Species 1, Species 11 and Species 21 together 
df <- make_df_from_json_strata(controlfile_directory, save_directory,"Species1_11_21_s_fl_100", 1, 1)
# here put in df, the abiotic data json and the name of the Rds file, I will take the simname 
add_abiotic_data_simulation_and_make_Rds(df,
                                         "s_fl_100.json",
                                         "Species1_11_21_s_fl_100")

df <- make_df_from_json_strata(controlfile_directory, save_directory,"Species1_11_21_s_hs_100", 1, 1)
# here put in df, the abiotic data json and the name of the Rds file, I will take the simname 
add_abiotic_data_simulation_and_make_Rds(df,
                                         "s_hs_100.json",
                                         "Species1_11_21_s_hs_100")

df <- make_df_from_json_strata(controlfile_directory, save_directory,"Species1_11_21_s_fs_100", 1, 1)
# here put in df, the abiotic data json and the name of the Rds file, I will take the simname 
add_abiotic_data_simulation_and_make_Rds(df,
                                         "s_fs_100.json",
                                         "Species1_11_21_s_fs_100")


system2(command = "echo",
        args    = "Made df and Rds for Simulation for Species 1, 11 and 21 together",
        stdout = TRUE)

