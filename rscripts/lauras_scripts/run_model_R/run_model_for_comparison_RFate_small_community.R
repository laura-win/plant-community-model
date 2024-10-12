#https://bash-intro.rsquaredacademy.com/r-command-line
library(dplyr)
library(jsonlite)
library(stringr)
source("../functions_script.R")


####################################################################### 


controlfile_directory <- "/IN/comparison_with_RFate/"

#####
##### Run the Model 

########################################### Full Light 

system2(command = "../../../out/Model_Linux_1.0.2",
          args    = c(paste0("-f ",controlfile_directory,"controlfile_validation_small_community_no_shading_300_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
          wait = TRUE)





