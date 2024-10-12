#https://bash-intro.rsquaredacademy.com/r-command-line
library(dplyr)
library(jsonlite)
library(stringr)
source("../functions_script.R")


####################################################################### 


controlfile_directory <- "IN/plant_optimization/"

#####
##### Run the Model 


system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_plant_final_GfÖ_building_R51_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)














