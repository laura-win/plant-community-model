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

controlfile_directory <- "IN/vary_shading_and_soil_depth/"

#####
##### Run the Model 

########################################### Full Light 

system2(command = "../../../out/Model_Linux_1.0.2",
          args    = c(paste0("-f ",controlfile_directory,"controlfile_vary_s_fl_5_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
          wait = TRUE)

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_vary_s_fl_20_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_vary_s_fl_30_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)


system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_vary_s_fl_50_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)


system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_vary_s_fl_70_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)


system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_vary_s_fl_100_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)


########################################### Half Shade

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_vary_s_hs_5_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_vary_s_hs_20_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_vary_s_hs_30_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)


system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_vary_s_hs_50_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)


system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_vary_s_hs_70_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)


system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_vary_s_hs_100_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)


########################################### Full Shade


system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_vary_s_fs_5_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_vary_s_fs_20_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_vary_s_fs_30_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)


system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_vary_s_fs_50_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)


system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_vary_s_fs_70_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)


system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_vary_s_fs_100_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)


####
#### Make an Rds file from the output 

#make_df_from_json_strata <- function(controlfile_directory, sim_name, noCells, sample)
if (file.exists("../Rds_files/vary_s_fl_5.Rds")) {
  print("Remove old Rds file")
  file.remove("../Rds_files/vary_s_fl_5.Rds")
}
saveRDS(make_df_from_json_strata (controlfile_directory, "../../../run_model/OUT/vary_shading_and_soil_depth/","vary_s_fl_5", 1, 1), file = "../Rds_files/vary_s_fl_5.Rds")