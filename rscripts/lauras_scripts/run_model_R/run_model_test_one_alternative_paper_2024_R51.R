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
        args    = c(paste0("-f ",controlfile_directory,"controlfile_test_one_alternative_paper_2024_R51_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)

