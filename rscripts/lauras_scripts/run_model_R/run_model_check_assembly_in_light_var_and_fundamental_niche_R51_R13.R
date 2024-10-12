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
        args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_0_shading_1100_depth_R51_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_0.17_shading_1100_depth_R51_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_0.5_shading_1100_depth_R51_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_0.83_shading_1100_depth_R51_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_1_shading_1100_depth_R51_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)



system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_0_shading_1100_depth_R13_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_0.17_shading_1100_depth_R13_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_0.5_shading_1100_depth_R13_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_0.83_shading_1100_depth_R13_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)

system2(command = "../../../out/Model_Linux_1.0.2",
        args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_1_shading_1100_depth_R13_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
        wait = TRUE)

PFGs_species_R13_in_pfg_file <- readRDS(file = "../../../run_model/IN/fundamental_niche_R13_R51/PFGs_species_R13_in_pfg_file.Rds") 
PFGs_species_R51_in_pfg_file <- readRDS(file = "../../../run_model/IN/fundamental_niche_R13_R51/PFGs_species_R51_in_pfg_file.Rds") 
PFGs_species_R13_in_pfg_file<- sub(" ", "_", PFGs_species_R13_in_pfg_file)
PFGs_species_R51_in_pfg_file<- sub(" ", "_", PFGs_species_R51_in_pfg_file)

both_habitats <- c(PFGs_species_R13_in_pfg_file, PFGs_species_R51_in_pfg_file) %>% unique()

for (i in both_habitats){
  
  system2(command = "../../../out/Model_Linux_1.0.2",
          args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_0_shading_1100_depth_", i, "_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
          wait = TRUE)
  
  system2(command = "../../../out/Model_Linux_1.0.2",
          args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_0.17_shading_1100_depth_", i, "_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
          wait = TRUE)
  
  system2(command = "../../../out/Model_Linux_1.0.2",
          args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_0.5_shading_1100_depth_", i ,"_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
          wait = TRUE)
  
  system2(command = "../../../out/Model_Linux_1.0.2",
          args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_0.83_shading_1100_depth_", i, "_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
          wait = TRUE)
  
  system2(command = "../../../out/Model_Linux_1.0.2",
          args    = c(paste0("-f ",controlfile_directory,"controlfile_one_cell_1_shading_1100_depth_", i ,"_1.json"), "-w /home/haussperling/plantmodel/run_model/"),
          wait = TRUE)
}
     

"../../../run_model/OUT/fundamental_niche_R13_R51/"

all <- c(both_habitats, "R13", "R51")

csv_folder_name <- c()
for (i in all){
  csv_folder_name <- c(csv_folder_name, paste0("one_cell_0_shading_1100_depth_",i,"/"))
  csv_folder_name <- c(csv_folder_name, paste0("one_cell_0.17_shading_1100_depth_",i,"/"))
  csv_folder_name <- c(csv_folder_name, paste0("one_cell_0.5_shading_1100_depth_",i,"/"))
  csv_folder_name <- c(csv_folder_name, paste0("one_cell_0.83_shading_1100_depth_",i,"/"))
  csv_folder_name <- c(csv_folder_name, paste0("one_cell_1_shading_1100_depth_",i,"/"))
}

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

saveRDS(output_df_all, "../../../run_model/OUT/fundamental_niche_R13_R51/output_df_all_PFGs_R13_R51_fundamental_niche_and_assembly_habitat.Rds")

