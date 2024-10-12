#https://bash-intro.rsquaredacademy.com/r-command-line
library(dplyr)
library(jsonlite)
library(stringr)
source("../functions_script.R")


####################################################################### All Timesteps, depth 100, all shading classes in cell
# for now I do not need a runner script for this because I do not need samples currently 

controlfile_directory <- "IN/check_light_calculation_Jens_shading/"
save_directory <- "/home/haussperling/plantmodel/run_model/OUT/check_light_calculation_Jens_shading/"

#####
##### Run the Model 


########################################### Species 1, 11 and 21 together in the raster file all shading conditions are present while the soil depth is: 100 for all cells

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_Species1_11_21_Jens_shading_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_Species1_Jens_shading_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)


system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_Species11_Jens_shading_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)


system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_Species21_Jens_shading_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)



