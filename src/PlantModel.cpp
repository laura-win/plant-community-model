/*------------------------------------------------------------------------------
Copyright (C)  2022 - present  Studio Animal-Aided Design

This file is part of the ECOLOPES PLANT MODEL.

ECOLOPES PLANT MODEL is free software: you can redistribute it and/or modify 
it under the terms of the GNU General Public License as published by the 
Free Software Foundation, either version 3 of the License, or (at your option) any later version.

ECOLOPES PLANT MODEL is distributed in the hope that it will be useful, 
but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY 
or FITNESS FOR A PARTICULAR PURPOSE. See the GNU General Public License for more details.

You should have received a copy of the GNU General Public License along with ECOLOPES PLANT MODEL. 
If not, see <https://www.gnu.org/licenses/>. */

// --------------------------------------------------------------------------
 /* ECOLOPES PLANT MODEL is derived, modified and extended from FATE, https://github.com/leca-dev/RFate.git/ 
 * Copyright (C) 2021 Isabelle Boulangeat, Damien Georges, Maya Guéguen, Wilfried Thuiller 
 * For contributions to this particular file, see section "Authors and contributors".*/
// --------------------------------------------------------------------------

 // ----------------------------------------------------------------------------
 // Authors and contributors to this file:
 // RFate team: provide original code
 // JJ: split SimulMap into a PlantModel class and a EcolopesLand class (different project); 
 //     rewrote habitat suitability and disturbance functions
 //     functions to exchange data with other models
 // VMVC: functions to exchange data with other models
 // ----------------------------------------------------------------------------

#include "PlantModel.h"

#include "Landscape.h"
#include "g_Inputs.h"
#include "GSP_PLANTS.h"
#include "Data_PLANTS.h"
#include "rng.h"
#include "config.h"
#include "ConficVerbose.h"



#include "PFG.h"
#include "Cell.h"
/** @cond */
#include <vector>
#include <string>
#include <map>
#include "easylogging++.h"
/** @endcond */

#ifndef DEFAULT_WD
std::string def_WD = "";
#else
std::string def_WD= DEFAULT_WD;
#endif

//==============================================================================
//public

PlantModel::PlantModel(const std::string& inputFile, const std::string& logConfig, bool FixRNG){
	GSP_PLANTS config{inputFile}; // instance of the GSP_PLANTS class named config
	Data_PLANTS data{inputFile, config};
	m_plantInputs_ptr = new const Inputs_P(config, data); // typedef  if the Inputs template

    el::Configurations conf;
	conf  =  logConfig.empty()? el::Configurations(data.logger) : el::Configurations(logConfig);
    el::Loggers::reconfigureAllLoggers(conf); 
    std::cout << "Model version " << VERSION << "\n";
    LOG(INFO) << "model version: " << VERSION;


	std::string WD = def_WD;

	assert(m_plantInputs_ptr);
	std::vector<std::string> keys = m_plantInputs_ptr->data.keyList.getKeys(); // keyList is a member of the Data_BASE class, it is a Landscape created form the mask file
	assert(m_plantInputs_ptr->checkKeys());
	assert(m_plantInputs_ptr->config.noStrata != 0); //checks that GSP wasn't default-constructed

	LOG(INFO) << "Building Plant model";

	if (FixRNG){
    LOG(INFO) << "fix RNG with seed 2230";
    RNGs::mersenne = std::mt19937{2230};
  }

	//-----------------------------------------------------------------------------
	const std::vector<std::string>& RegionalModel= m_plantInputs_ptr->data.listPlantFunctionalGroups; // curecntly only used to get the PFG names for SeedMap
	assert(RegionalModel.size()>0); 

	LOG(DEBUG) << "no. plant FGs:" << RegionalModel.size();
	LOG(INFO) << "--create data structures";

	// if submodels are switched on, their variables get zero-d. Otherwise they are default-intialized(empty, not 0).
	// LW: I do not see where this empty case would be created? 
	if (m_plantInputs_ptr->config.doesPlantDispersal){
		for (int i = 0; i< RegionalModel.size(); i++){
			m_SeedMap.emplace(RegionalModel.at(i), Landscape<int>(keys)); // instantiate a Landscape object with keys and fill with 0
		}
	}

	std::map<std::string, Cell* > cellModels;
	for (auto it = keys.begin(); it != keys.end(); ++it){
		//use inputs or make inputs 0, depending on doesSubModel entries in config
		double shading = m_plantInputs_ptr->config.doesShadingPercentages ? m_plantInputs_ptr->data.shading.at(*it) : 0.0;
		int depth = m_plantInputs_ptr->config.doesSoilDepth ? m_plantInputs_ptr->data.soilDepth.at(*it) : 0;


				std::cout << "####################" << std::endl; //checking
				std::cout << "We are in the PlantModel::PlantModel constructor and now we are creating all Cell objects, we are currecntly at the cell: " << *it << std::endl; //checking
				cellModels.emplace(*it, new Cell(&m_plantInputs_ptr->config, 
					&m_plantInputs_ptr->data.PFGDefinitions, shading, depth,
					std::vector<int>{100,0,1,1}, 10));
	}

	m_cells = Landscape <Cell*> (cellModels);

	std::cout << "####################" << std::endl; //checking
	std::cout << "We are at the very end of the PlantModel constructor" << std::endl; //checking
	std::cout << "getPFGabund:" << std::endl; //checking
	for (auto it = m_cells.begin(); it != m_cells.end(); ++it) { //checking
    	std::cout << "We are looking at cell" << it->first << std::endl; //checking
  
		std::vector<std::string> pfgNames = m_plantInputs_ptr->data.PFGDefinitions.getNames(); //checking
		for (size_t i = 0; i < m_plantInputs_ptr->data.PFGDefinitions.getNames().size(); ++i) { //checking
			std::cout << "We are looking at PFG " << pfgNames[i] << std::endl; //checking
			std::cout << "getPFGabund is " << it->second->getPFGabund(i) << std::endl; //checking
		}	//checking
	} //checking
}

//--------------------------------------------------------------------------

void PlantModel::initialize(int years){
	assert(years>=0);
	// using the ternary operator to check if the submodels are activated, if not use default constrcutor for Landscape -> 0s 
	const Landscape<std::string>& HabSuitMap = m_plantInputs_ptr->config.doesSoilClass? 
		m_plantInputs_ptr->data.soilClass : Landscape<std::string>(m_plantInputs_ptr->data.keyList.getKeys());
    const Landscape<std::map<std::string, double>>& DisturbanceMap =  m_plantInputs_ptr->config.doesDisturbance?
        m_plantInputs_ptr->data.management : Landscape<std::map<std::string, double>>(m_plantInputs_ptr->data.keyList.getKeys());
	createInputMaps(HabSuitMap, DisturbanceMap, true);

	LOG(INFO) << "let the plants grow for " << years << " years ";
	for (int i =0; i< years; i++){
		LOG(DEBUG) << "year: " << i;
		TPlusOne_JJ();
		appendCsv(i);
		//appendCsv(); // here we would need to write a new version of the funtion that does not check for the save years but saves all initalization steps
		LOG(INFO) << SECTIONBREAK << SECTIONBREAK << SECTIONBREAK; //checking
	}
	LOG(DEBUG) << "done.";
}



void PlantModel::TPlusOne_JJ(){
	LOG(INFO) << "--Succession";

	if (!m_plantInputs_ptr->config.doesNeighbourinfluence) {
		for (auto cell: m_cells) Dosuccession(cell.first);
	} else{
		std::vector<int> neighbour( m_plantInputs_ptr->config.noStrata, 0);  //for testing, a fake neighbouring cell
		for (auto cell: m_cells){
			std::string IDent = cell.first;
			int x = std::stoi(IDent.substr(1, IDent.find(",")-1)) - 1;
			std::string neighbourcell = "(" + std::to_string(x) + IDent.substr(IDent.find(","));
			if (m_cells.contains(neighbourcell)){
				neighbour = m_cells.at(neighbourcell)->calcAbundances();}
			else {neighbour = std::vector<int>(m_plantInputs_ptr->config.noStrata, 0);}

		 	DoSuccession(cell.first, neighbour); 
		}
	}
	//this seems like an ideal place for parallelization. Instead of the lines above we could do:
	// std::vector<std::string> cellnames;
	// 	for (auto cell : mask){ 
	// 	cellnames.push_back(cell.first);
	// 	}
	// 	#pragma omp parallel for
	// 		for (int i=0; i<cellnames.size();i++){
	// 			if (m_plantInputs_ptr->config.doesAnimalDisturbance){disturbAnimals(cellnames[i]);}
	// 			DoSuccession(cellnames[i]);
	// 		}
	//parallelization does not seem to win any time here, probably because of the small number of cells. 
	//Need to test again later with a larger sample
	LOG(INFO) << "--Dispersal";
	if ( m_plantInputs_ptr->config.doesPlantDispersal) {disperse();};

	std::cout << "We are in PlantModel::TPlusOne_JJ()" << std::endl; // checking
	for (auto& cellPair : m_cells) {
		auto& cell = cellPair.second;
		std::cout << "################## SeedMap now already conatains the new seeds that have been produced in this timesetp and the seeds from regional seed pool" << std::endl; // checking
		std::cout << "SeedMap for cell " << cellPair.first << " after Dispersal:" << std::endl; // checking

		for (auto it = m_SeedMap.begin(); it != m_SeedMap.end(); ++it) { // checking
			std::cout << "Functional Group: " << it->first << ", Seed Count: " << it->second.at(cellPair.first) << std::endl; // checking
		} // checking
	} // checking
}


//--------------------------------------------------------------------------


void PlantModel::createInputMaps(const Landscape<std::string>& soils, const Landscape<std::map<std::string, double>>& disturbance, bool init){
	LOG(INFO) << "Creating habitat suitability";
	if (m_plantInputs_ptr->config.doesSoilClass) {
		assert (soils.getTotncell() == m_cells.getTotncell()); //quick check. should probably better check all keys here.
		for (auto cell: m_cells) {
			cell.second->CreateHabSuit(init, soils.at(cell.first));}; //at initialization it will killExisting plants in !suitable cells
	} else {
		for (auto cell: m_cells) {
			std::cout << "We are in cell: " << cell.first << std::endl; //checking
			std::cout << "########################################################################################################################################### Create suitability maps called from PlantModel::initialize" << std::endl; //checking
			cell.second->CreateHabSuit(init);};
	}
	if (m_plantInputs_ptr->config.doesDisturbance){
		assert(disturbance.getTotncell() == m_cells.getTotncell());  //quick check. should probably better check all keys here.
		LOG(INFO) << "Creating disturbance";
		for (auto cell: m_cells) {
			cell.second->CreateDisturbances(disturbance.at(cell.first));};
	}
}

void PlantModel::savePFG(int id, std::string fileName){
	assert(id >= 0);
	assert(id < m_plantInputs_ptr->data.listPlantFunctionalGroups.size());
	if (fileName == "") fileName = m_plantInputs_ptr->data.listPlantFunctionalGroups.at(id) + ".json";
	Landscape<double> abundances = getPFGabund(id);
	abundances.write_json(m_plantInputs_ptr->data.savingDir + fileName);

}

void PlantModel::savePFG(const std::string& pfg, std::string fileName){
	assert(pfg != "");
	if (fileName == "") fileName = pfg + ".json";
	const std::vector<std::string>& names = m_plantInputs_ptr->data.PFGDefinitions.getNames();
	for (int i = 0; i < names.size(); i++){
		if (names.at(i) == pfg){
			savePFG(i, fileName);
			return;
		}
	}
	LOG(ERROR) << "Error when saving. PFG " << pfg << " not found";
}

void PlantModel::savePFG(const std::string& pfg, int year, std::string fileName){
	if (fileName == "") fileName = pfg + "_" + std::to_string(year) + ".json";
	auto& saveYears = m_plantInputs_ptr->config.m_saveYears;
	if (std::find(saveYears.begin(), saveYears.end(), year) != saveYears.end()){
		LOG(INFO) << "SAVING";
		savePFG(pfg, fileName);
	}
	else {LOG(DEBUG) << "not saving";}
}

void PlantModel::saveAll(int year, std::string fileName){
	auto& saveYears = m_plantInputs_ptr->config.m_saveYears;
	if (std::find(saveYears.begin(), saveYears.end(), year) != saveYears.end()){
		if (fileName == "") fileName = "biomass_" + std::to_string(year) + ".json";
		LOG(INFO) << "SAVING";
		saveAll(fileName);
	}
	else {LOG(DEBUG) << "not saving";}
}

void PlantModel::saveAll(std::string fileName){
	if (fileName == "") fileName = "biomass.json";
	Landscape<std::map<std::string,double>> biomass(m_plantInputs_ptr->data.keyList.getKeys());
	// for (const auto& pfg: m_plantInputs_ptr->data.listPlantFunctionalGroups){
		//for (auto cell){... getPFGabund(pfg);} //does not work yet because getPFGabund uses int
	// }
	//use int-based for loop instead:
	int noPFGs = m_plantInputs_ptr->data.listPlantFunctionalGroups.size();
	for (int i = 0; i < noPFGs; i++){
		const std::string& pfgName = m_plantInputs_ptr->data.listPlantFunctionalGroups.at(i);
		for (auto cell = m_cells.begin(); cell != m_cells.end(); ++cell){
			biomass.insertValue(cell->first, pfgName, cell->second->getPFGabund(i));
		}	
	}
	biomass.write_json(m_plantInputs_ptr->data.savingDir + fileName);	
}

void PlantModel::saveAll_strata(int year, std::string fileName){
	auto& saveYears = m_plantInputs_ptr->config.m_saveYears;
	if (std::find(saveYears.begin(), saveYears.end(), year) != saveYears.end()){
		if (fileName == "") fileName = "biomass_" + std::to_string(year) + "_stratum" +".json";
		LOG(INFO) << "SAVING";
		saveAll_strata(fileName);
	}
	else {LOG(DEBUG) << "not saving";}
}


void PlantModel::saveAll_strata(std::string fileName){
	nlohmann::json j;
	if (fileName == "") fileName = "biomass_stratum.json";
	int noPFGs = m_plantInputs_ptr->data.listPlantFunctionalGroups.size();
	for (int i = 0; i < noPFGs; i++){
		const std::string& pfgName = m_plantInputs_ptr->data.listPlantFunctionalGroups.at(i);
		for (auto cell = m_cells.begin(); cell != m_cells.end(); ++cell){
			j[cell->first][pfgName] = cell->second->calcAbundances_per_PFG(i);
		}	
	}
	// Write the JSON object to a file
    std::ofstream file(m_plantInputs_ptr->data.savingDir + fileName);
    file << j.dump(4);	
}


void PlantModel::appendCsv(int year){
	auto& saveYears = m_plantInputs_ptr->config.m_saveYears;
	if (std::find(saveYears.begin(), saveYears.end(), year) != saveYears.end()){

		std::string fileName = "biomass_stratum.csv";
		std::ofstream file(m_plantInputs_ptr->data.savingDir + fileName, std::ios::app);
		if (!file.is_open()) {
			LOG(ERROR) << "Failed to open file for appending: " << fileName;
			return;
		}

		// Check if the file is new by seeking to the end and checking the position
		file.seekp(0, std::ios::end);
		if (file.tellp() == 0) {
			// File is new, write column names
			file << "cell;time_step;pfg;biomass;stratum" << std::endl;
		}

		// Reset the position to continue writing data
		file.seekp(0, std::ios::end);

        
		int noPFGs = m_plantInputs_ptr->data.listPlantFunctionalGroups.size();
		for (int i = 0; i < noPFGs; i++){
			const std::string& pfgName = m_plantInputs_ptr->data.listPlantFunctionalGroups.at(i);
			for (auto cell = m_cells.begin(); cell != m_cells.end(); ++cell){

					for (unsigned st=0; st < m_plantInputs_ptr->config.noStrata; st++){
						// Write the specified columns to the CSV
						file << cell->first << ";" << year << ";" << pfgName << ";";
						// Assuming calcAbundances_per_PFG returns a single value or the specific element can be accessed here
						file << cell->second->calcAbundances_per_PFG(i).at(st) << ";" << st << std::endl;
					}
			}  
		}
			file.close();
			LOG(INFO) << "Data appended to CSV: " << fileName;
	}
    else {
        LOG(DEBUG) << "Year not in saveYears, not appending data to CSV";
    }
	std::cout << "Used my appendCsv() function for year " << year << std::endl; //checking
}

void PlantModel::deleteIfExists(std::string fileName) {
    std::string fullPath = m_plantInputs_ptr->data.savingDir + fileName;
    std::ifstream file(fullPath);
    if (file) {
        // File exists, close the ifstream
        file.close();
        // Attempt to delete the file
        if (std::remove(fullPath.c_str()) == 0) {
            std::cout << "File deleted successfully: " << fileName << std::endl;
        } else {
            std::cerr << "Error deleting file: " << fileName << std::endl;
        }
    } else {
        std::cout << "CSV File does not exist yet: " << fileName << "Proceed as normal" << std::endl;
    }
}


//==============================================================================
//private
void PlantModel::Dosuccession(std::string cell){
	const std::vector<int> unused(m_plantInputs_ptr->config.noStrata, 0);
	DoSuccession(cell, unused);
}
void PlantModel::DoSuccession(std::string cell, const std::vector<int>& neighbour){
		if (m_plantInputs_ptr->config.doesPlantDispersal) {assert(m_SeedMap.size() == m_plantInputs_ptr->data.listPlantFunctionalGroups.size());}
		assert(cell != "");
		assert(neighbour.size() == m_plantInputs_ptr->config.noStrata);
		// seedMap format: {PFG1: {(0,0,0): 5, (0,0,1): 10...}, PFG2: {(0,0,0): 8, (0,0,1): 9...}, ...}
		// succession model needs {(0,0,0): {PFG1: 4, PFG2: 5, ...}} -> conversion necessary
		std::map<std::string, int> seeds_in;  // map<fg, seeds>. seeds_in does not contain the spatial information of what cell the seeds are in but the seeds_in is kind of a temporary varaiable that is then directly passed on to Cell::DoSuccession
		
		std::cout << "We are in PlantModel::DoSuccession" "*****************************************************************************************************************************************for the cell " << cell << " with a shading value of: " <<  m_cells.at(cell)->getShadingInCell() << std::endl; //checking
		std::cout << "We will now insert the seeds from SeedMap into seeds_in which is a map<fg,seeds> for the PFG: "<< std::endl; //checking
		std::cout << "If this not the first timestep then count of SeedMap for the cells will be roughly 100 (from region) + count of last timestep." << std::endl; //checking
		std::cout << "The seed rain from the region happens in PlantModel::disperse() at the end of PlantModel::TPlusOne_JJ() of the last timestep" << std::endl; //checking
		
		for(auto it = m_SeedMap.begin(); it != m_SeedMap.end(); ++it){
			std::string fg = it->first;
			seeds_in.insert(std::pair<std::string, int>(fg, it->second.at(cell)));

		// Print the keys and values of the SeedMap landscape
		std::cout << "###################################################" << std::endl; //checking
		std::cout << "seeds from SeedMap: " << it->second.at(cell) << " for "<< fg << std::endl; //checking
		}

		std::cout << "We are still in PlantModel::DoSuccession in the same cell before Cell::DoSuccession is called:" << std::endl; //checking
		std::cout << "Checking getPFGabund() before Cell::DoSuccession is called. In the fist initialization step this should be the same as getPFGabund() at the end of the PlantModel ctor." << std::endl; //checking
		std::cout << "Otherwise it should be the same as getPFGabund after Cell::DoSuccession of the last timestep" << std::endl; //checking
		std::cout << std::endl; //checking
		for (size_t i = 0; i < m_plantInputs_ptr->data.PFGDefinitions.size(); ++i) { //checking
        	std::cout << "PFG " << i << ", which is " << m_plantInputs_ptr->data.PFGDefinitions.getNames()[i] << " getPFGabund() before Cell::DoSuccession: " << m_cells.at(cell)->getPFGabund(i) << std::endl; //checking
			std::cout << "### Next PFG ###" << std::endl; //checking			
		} //checking

		std::map<std::string, int> seeds_out = m_cells.at(cell)-> DoSuccession(seeds_in, neighbour);
		//convert back:
		for (auto it = m_SeedMap.begin(); it != m_SeedMap.end(); ++it){
			it->second.setValue(cell, seeds_out.at(it->first));
		}

		std::cout << std::endl; //checking
		for (size_t i = 0; i < m_plantInputs_ptr->data.PFGDefinitions.size(); ++i) { //checking
        	std::cout << "PFG " << i << " abundance with getPFGabund after Cell::DoSuccession: " << m_cells.at(cell)->getPFGabund(i) << std::endl; //checking
    	} //checking

		// Print the keys and values of the SeedMap landscape
		std::cout << "We are back in the DoSuccession function of PlantModel" << std::endl; //checking
    	std::cout << "SeedMap for cell " << cell << " after Cell::DoSuccession:" << std::endl; //checking
    	for (auto it = m_SeedMap.begin(); it != m_SeedMap.end(); ++it){ //checking
        	std::cout << "Functional Group: " << it->first << ", Seed Count: " << it->second.at(cell) << std::endl; //checking
    	} //checking

}

void PlantModel::disperse(){
	std::map<std::string, Landscape <int>> newSeeds = DoDispersalPacket(m_SeedMap, (m_plantInputs_ptr->config.seedInput));
	m_SeedMap = newSeeds;
}

std::map<std::string, Landscape<int>> PlantModel::DoDispersalPacket(const std::map<std::string, Landscape<int>>& m_SeedMapIn, int regionalSeeds){
	std::map<std::string, Landscape<int>> m_SeedMapOut;

	std::uniform_int_distribution<> ls{ 0, static_cast<int>(m_SeedMapIn.begin()->second.getTotncell() - 1 )};

	//loop over FGs in m_SeedMapIn
	for(auto const& f: m_SeedMapIn){ 
		std::string pfg = f.first;

		//get total seeds for this PFG
		int total = 0;
		for(auto const& cell: f.second){
			total += cell.second;
		}
		total += regionalSeeds * f.second.getTotncell();

		//create vector of cells where the seeds could land (currently everywhere on site)
		std::vector<std::string> keys;
		for(auto const& cell: f.second){
			keys.push_back(cell.first);
		}

		//place seeds randomly on site
		Landscape<int> temp(keys);
		for (int s = 0; s < total; s++){
			const std::string& key = keys[ls(RNGs::mersenne)]; //pick random key
			temp.setValue(key, temp.at(key) + 1); //ad 1 seed to this cell
		}
		m_SeedMapOut.insert(std::pair<std::string, Landscape<int>> (pfg , temp));
	} //next FG
	return m_SeedMapOut;
}



//--------------------------------------------------------------------------

Landscape<double> PlantModel::getPFGabund(int PFG_id){
	std::map<std::string, double> abundances;
	for (auto it : m_cells){
		abundances[it.first] = (static_cast<double> (it.second->getPFGabund(PFG_id)));
	}
	return (Landscape<double>(abundances));
}

