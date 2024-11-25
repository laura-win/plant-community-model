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

 // --------------------------------------------------------------------------
 // Authors and contributors to this file:
 // RFate team
 // JJ: added shading, complete restructuring and cleanup; calculate light passing through neighbour cells
 // ---------------------------------------------------------------------------


#include "Cell.h"
#include "GSP_PLANTS.h"

#include "FuncGroup.h"
#include "PFGDefs.h"
#include "PFG.h"
#include "FGUtils.h"

/** @cond */
#include <vector>
#include <string>
#include <map>
#include "easylogging++.h"
#include <string_view>
/** @endcond */

#include "rng.h"


//==============================================================================
//public

Cell::Cell(const GSP_PLANTS* const gsp_plants, const PFGDefs* pfgs,
	const double shade, const int depth, const std::vector<int>& commSize, const int poolSize):
	m_gsp_ptr(gsp_plants), m_shading(shade), m_depth(depth), m_LightR(gsp_plants->noStrata, RHigh){
			
			assert(commSize.size() == 4);
			m_funcGroups.reserve(pfgs->size());
			for (auto i : pfgs->getNames()){
				m_funcGroups.push_back(FuncGroup(&pfgs->getPFG(i), &pfgs->getDisturbance(i), commSize, poolSize, m_gsp_ptr->maxAbundLow, m_gsp_ptr->maxAbundMedium, m_gsp_ptr->maxAbundHigh));
			}
			m_EnvUnsuitability.resize(m_funcGroups.size());
}

/*----------------------------------------------------------------------------*/

void Cell::CreateHabSuit(bool killExisting, std::string_view soil){
	assert(m_funcGroups.size()>0);
	m_EnvSuitRefVal = UpdateEnvSuitRefVal();
	for (auto i = 0; i< m_funcGroups.size(); ++i){

		std::cout << "Looking at PFG: " << m_funcGroups[i].getName() << std::endl; //checking
		bool suitable = (!m_gsp_ptr->doesSoilDepth || m_funcGroups[i].checkSoilDepth(m_depth)) &&
			(!m_gsp_ptr->doesSoilClass || m_funcGroups[i].checkSoilClass(soil));
		std::cout << "Suitable: " << suitable << std::endl; //checking	
		m_EnvUnsuitability[i] = !suitable;

		if(killExisting && !suitable){
			m_funcGroups[i].remove();
		}
	}

}

void Cell::CreateDisturbances(const std::map<std::string, double>& dists){
	assert(dists.size()>0);
	if (m_disturbances.size() == 0){
		m_disturbances = dists;
	} else {
		for (auto it = dists.begin(); it != dists.end(); ++it){
			m_disturbances[it->first] = it->second;
		}
	}
}

std::map<std::string, int> Cell::DoSuccession(const std::map<std::string, int>& seeds_in){
	const std::vector<int> neighbour(m_gsp_ptr->noStrata, 0);
	return(DoSuccession(seeds_in, neighbour));
}
std::map<std::string, int> Cell::DoSuccession(const std::map<std::string, int>& seeds_in, const std::vector<int>& neighbour){
	assert(neighbour.size() == m_gsp_ptr->noStrata);
	unsigned noFG = m_funcGroups.size();
	std::map<std::string, int> SeedProd;  			//stores the number of seeds produced by each FG
	for (auto it = seeds_in.begin(); it != seeds_in.end(); ++it){
		SeedProd.insert(std::pair<std::string, int>(it->first, 0)); //copies only names!
	}

	if (noFG > 0){
		// 0. Apply disturbances
		std::cout << "########################################################################################################################################### Check if PFGs are disturbed" << std::endl; //checking
		if (m_gsp_ptr->doesDisturbance){
			for (unsigned fg = 0; fg<noFG; fg++){
				m_funcGroups.at(fg).beDisturbed(m_disturbances);}
		}

		// 1. Kill plants which cannot tolerate current light availability

		std::cout << "########################################################################################################################################### Check Survival in Light" << std::endl; //checking
		std::cout << "The light condition in each stratum is (this is the light condition from the last timestep or High in the initialization step 0)" << std::endl; //checking
		for (size_t stratum = 0; stratum < m_LightR.size(); ++stratum) { // checking
			std::cout << "Light value for stratum " << stratum << ": " << m_LightR.at(stratum) << std::endl; // checking
			switch (m_LightR.at(stratum)) {
				case RLow:
					std::cout << "Low light in this stratum" << std::endl;
					break;
				case RMedium:
					std::cout << "Medium light in this stratum" << std::endl;
					break;
				case RHigh:
					std::cout << "High light in this stratum" << std::endl;
					break;
				default:
					std::cout << "Unknown light in this stratum" << std::endl;
					break;
			}
		} // checking

		for (unsigned fg =0; fg<noFG; fg++){
			// for (const auto& element : m_LightR) {
    		// 	std::cout << element << " ";
			// }

			// if this is different than some cohorts have died 	
			
			std::cout << "We are in Cell::DoSuccession before check die (light); for " << m_funcGroups.at(fg).getName() << " getCount() is " << m_funcGroups.at(fg).getCount() << std::endl; //checking
			for (int stratum = 0; stratum < m_gsp_ptr->noStrata; ++stratum) { //checking
    			std::cout << "Stratum " << stratum << ": getStratAbund_LW = " << m_funcGroups.at(fg).getStratAbund_LW(stratum) << std::endl; //checking
				std::cout << "Stratum " << stratum << ": getStratAbund (accounts for light shade factor)= " << m_funcGroups.at(fg).getStratAbund(stratum) << std::endl; //checking
			} //checking	
			
			//std::cout << "the size of m_LightR is: " << m_LightR.size() << std::endl; //checking
			
			m_funcGroups.at(fg).die(m_LightR);

			std::cout << "after the check dying (light); for "<< m_funcGroups.at(fg).getName() << " getCount() is " << m_funcGroups.at(fg).getCount() << std::endl; //checking
			std::cout << "####" << std::endl; //checking

		}	

		
		
		// 2. Age cohorts and legions

		std::cout << "########################################################################################################################################### Check Abundance Before and after Aging" << std::endl; //checking
		std::cout << "We are in Cell::DoSuccession before aging on the FuncGroup is called and now we let the plants age" << std::endl; //checking
		std::cout << "the getCount() before and after aging can differ: can increase because some plants get mature and an decrease because some plants die of old age" << std::endl; //checking;
		for (unsigned fg = 0; fg<noFG; fg++){
			std::cout << std::endl; //checking
			std::cout << "For PFG: " << m_funcGroups.at(fg).getName() << std::endl; //checking
			std::cout << "the getCount() of the PFG before aging " << m_funcGroups.at(fg).getCount() << std::endl; //checking
			for (int stratum = 0; stratum < m_gsp_ptr->noStrata; ++stratum) { //checking
    			std::cout << "Stratum " << stratum << ": getStratAbund_LW = " << m_funcGroups.at(fg).getStratAbund_LW(stratum) << std::endl; //checking
				std::cout << "Stratum " << stratum << ": getStratAbund (accounts for light shade factor)= " << m_funcGroups.at(fg).getStratAbund(stratum) << std::endl; //checking
			} //checking

			m_funcGroups.at(fg).age();
			
			std::cout << "the getCount() of the PFG after aging " << m_funcGroups.at(fg).getCount() << std::endl; //checking
			for (int stratum = 0; stratum < m_gsp_ptr->noStrata; ++stratum) { //checking
    			std::cout << "Stratum " << stratum << ": getStratAbund_LW = " << m_funcGroups.at(fg).getStratAbund_LW(stratum) << std::endl; //checking
				std::cout << "Stratum " << stratum << ": getStratAbund (accounts for light shade factor)= " << m_funcGroups.at(fg).getStratAbund(stratum) << std::endl; //checking
			} //checking
		}

		// 3. Recalculate the environment

		std::cout << "neighbor is: [";    // checking
			for (size_t i = 0; i < neighbour.size(); ++i) { // checking
				std::cout << neighbour[i]; // checking
				if (i < neighbour.size() - 1) { // checking
					std::cout << ", "; // checking	
				} // checking
			} // checking
		std::cout << "] and light angle is: " << m_gsp_ptr->lightAngle << std::endl; // checking
		
		updateLight(neighbour, m_gsp_ptr->lightAngle);

		std::cout << "################################################### After Aging the Light Availability has been updated." << std::endl; //checking
		
		// 4. Calculate germination and recruitment

		int countme = 0;
		//m_funcGroups should become a map. until then it stays ugly.
		std::cout << "########################################################################################################################################### Germination" << std::endl; //checking
		std::cout << "We are in still in Cell::DoSuccession before germinateAndRecruit on FuncGroup is called" << std::endl; //checking
		for (auto foo : seeds_in){
			std::string fg = foo.first;
			
			std::cout << "++++++++++++++++++++ Looking at PFG: " << fg << std::endl; //checking
			std::cout << "********************************************************************** the getCount before Recruitment is " << m_funcGroups.at(countme).getCount() << std::endl; //checking
			
			m_funcGroups.at(countme).germinateAndRecruit(m_gsp_ptr, seeds_in.at(fg), m_LightR.at(0), m_EnvUnsuitability[countme]);
			countme++;
		} 

		// 5. Calculate fecundity
		countme = 0;
		for (auto foo : seeds_in){
			std::string fg = foo.first;
			SeedProd[fg] = std::max(0, m_funcGroups.at(countme).getFecund());
			countme++;
		}
	}
	return(SeedProd);
}



/*----------------------------------------------------------------------------*/


int Cell::getPFGabund(const int pfg) {
	assert(m_funcGroups.size()>0 && pfg < m_funcGroups.size());
	return(m_funcGroups.at(pfg).getCount());
}

// int Cell::getPFGabund_stratum(const int pfg) {
// 	assert(m_funcGroups.size()>0 && pfg < m_funcGroups.size());
// 	return(m_funcGroups.at(pfg).getStratAbund_LW());
// }


double Cell::getShadingInCell() {
	return(m_shading);
}


//==============================================================================
//private

double Cell::UpdateEnvSuitRefVal(){
	std::uniform_real_distribution<> ls{ 0.0, 1.0};
    double envSuitRefVal = ls(RNGs::mersenne);
  return (envSuitRefVal);
}


void Cell::updateLight(){
	const std::vector<int> unused = calcAbundances();
	assert(unused.size() == m_gsp_ptr->noStrata);
	updateLight(unused, 90); 
} 

// backup of the function to see if cellAbundances[Stm] will solve the out of bounds error in the light consition calculation
// void Cell::updateLight(const std::vector<int>& abundanceNeighbour, const int angle){
// 	assert(m_shading >= 0.0 && m_shading <= 1.0);
// 	assert(abundanceNeighbour.size() == m_gsp_ptr->noStrata);
// 	assert(m_gsp_ptr->strataHeight.size() == m_gsp_ptr->noStrata);
// 	std::vector<int> cellAbundances = calcAbundances();
// 	assert(cellAbundances.size() == m_gsp_ptr->noStrata);
	
// 	/* Work down the strata calculating */
// 	int XAbove = 0;
// 	m_LightR[m_gsp_ptr->noStrata-1] = RHigh;
// 	for (int Stm = m_gsp_ptr->noStrata-2; Stm > -1; Stm--){//with 4 strata, start at stratum "2" (which is the third one -0 ,1,2)
// 		XAbove = XAbove + calculateLight(cellAbundances[Stm+1], angle, abundanceNeighbour[Stm+1], m_gsp_ptr->strataHeight[Stm+1]); //here the function does not actually calculate light, but shade
// 		if (XAbove < m_gsp_ptr->lightThreshMedium * (1-m_shading)){
// 			m_LightR[Stm] = RHigh;
// 		} else if (XAbove < m_gsp_ptr->lightThreshLow * (1-m_shading)){
// 			m_LightR[Stm] = RMedium;
// 		} else{
// 			m_LightR[Stm] = RLow;
// 		}
// 	}
// } 


// In this version of the function I am just deleting the influence of m_shading otherwise it is the original function
// void Cell::updateLight(const std::vector<int>& abundanceNeighbour, const int angle){
// 	assert(m_shading >= 0.0 && m_shading <= 1.0);
// 	assert(abundanceNeighbour.size() == m_gsp_ptr->noStrata);
// 	assert(m_gsp_ptr->strataHeight.size() == m_gsp_ptr->noStrata);
// 	std::vector<int> cellAbundances = calcAbundances();
// 	assert(cellAbundances.size() == m_gsp_ptr->noStrata);
	
// 	/* Work down the strata calculating */
// 	int XAbove = 0;
// 	m_LightR[m_gsp_ptr->noStrata-1] = RHigh;
// 	for (int Stm = m_gsp_ptr->noStrata-2; Stm > -1; Stm--){//with 4 strata, start at stratum "2" (which is the third one -0 ,1,2)
// 		XAbove = XAbove + calculateLight(cellAbundances[Stm+1], angle, abundanceNeighbour[Stm+1], m_gsp_ptr->strataHeight[Stm+1]); //here the function does not actually calculate light, but shade
// 		if (XAbove < m_gsp_ptr->lightThreshMedium){
// 			m_LightR[Stm] = RHigh;
// 		} else if (XAbove < m_gsp_ptr->lightThreshLow){
// 			m_LightR[Stm] = RMedium;
// 		} else{
// 			m_LightR[Stm] = RLow;
// 		}
// 	}
// } 

//Backup for testing if 
// // in this version of the function I have deleted the m_shading variable. So the abundance above is dierctly compared to the thesholds set in the control file.
// // Added architectural shading as well 
// void Cell::updateLight(const std::vector<int>& abundanceNeighbour, const int angle){
// 	assert(abundanceNeighbour.size() == m_gsp_ptr->noStrata);
// 	assert(m_gsp_ptr->strataHeight.size() == m_gsp_ptr->noStrata);
// 	std::vector<int> cellAbundances = calcAbundances();
// 	assert(cellAbundances.size() == m_gsp_ptr->noStrata);
	
// 	/* Work down the strata calculating */
// 	int XAbove = 0;
// 	// m_LightR[m_gsp_ptr->noStrata-1] = RHigh;

// 	double Filter_Abundance;

// 	// Here add that depending on the shading in the cell we adapt the "abundance" of the filter 
// 	// Constants for readability and to avoid repeated calculations
// 	const double ONE_THIRD = 1.0 / 3.0;
// 	const double TWO_THIRDS = 2.0 / 3.0;
// 	const double EPSILON = 1e-6; // Small value for floating-point comparison

// 	// Adapt the "abundance" of the filter based on the shading in the cell
// 	if (std::fabs(m_shading - 0) < EPSILON) {
// 		Filter_Abundance = 0;
// 	} else if (std::fabs(m_shading - ONE_THIRD) < EPSILON) {
// 		Filter_Abundance = m_gsp_ptr->lightThreshMedium;
// 	} else if (std::fabs(m_shading - TWO_THIRDS) < EPSILON) {
// 		Filter_Abundance = m_gsp_ptr->lightThreshLow;
// 	} else if (std::fabs(m_shading - 1) < EPSILON) {
// 		Filter_Abundance = m_gsp_ptr->lightThreshMedium + m_gsp_ptr->lightThreshLow;
// 	} else if (0 < m_shading && m_shading < ONE_THIRD) {
// 		Filter_Abundance = m_shading * (m_gsp_ptr->lightThreshMedium / ONE_THIRD);
// 	} else if (ONE_THIRD < m_shading && m_shading < TWO_THIRDS) {
// 		Filter_Abundance = m_gsp_ptr->lightThreshMedium + (m_shading - ONE_THIRD) * ((m_gsp_ptr->lightThreshLow - m_gsp_ptr->lightThreshMedium) / ONE_THIRD);
// 	} else if (TWO_THIRDS < m_shading && m_shading < 1) {
// 		Filter_Abundance = m_gsp_ptr->lightThreshLow + (m_shading - TWO_THIRDS) * (m_gsp_ptr->lightThreshMedium / ONE_THIRD);
// 	} else {
// 		throw std::runtime_error("Error: architectural shading value is not between [0;1]");
// 	}

// 	std::cout << "################################################################################################################## Update the Light Condition in each Stratum after the cohorts have been aged" << std::endl; //checking
// 	std::cout << "The Filter Abundance calculated from m_shading is " << Filter_Abundance << std::endl; //checking
// 	std::cout << "XAbove before the architectural shading is added is " << XAbove << std::endl; //checking
	
// 	XAbove = XAbove + Filter_Abundance;
	
// 	std::cout << "XAbove after the architectural shading is added is " << XAbove << std::endl; //checking
// 	std::cout << "The light threshold medium is " << m_gsp_ptr->lightThreshMedium << std::endl; //checking
// 	std::cout << "The light threshold low is " << m_gsp_ptr->lightThreshLow << std::endl; //checking

// 	for (int Stm = m_gsp_ptr->noStrata-1; Stm > -1; Stm--){
// 		//if (m_gsp_ptr->doesNeighbourinfluence){ // modification by LW 
// 		std::cout << "m_gsp_ptr->noStrata: " << m_gsp_ptr->noStrata << std::endl; //checking
// 		std::cout << "Stm: " << Stm << std::endl; //checking
// 		std::cout << "cellAbundances[7]: " << cellAbundances[7] << std::endl; //checking
// 		std::cout << "cellAbundances[6]: " << cellAbundances[6] << std::endl; //checking
// 		std::cout << "cellAbundances[5]: " << cellAbundances[5] << std::endl; //checking
// 		std::cout << "cellAbundances[4]: " << cellAbundances[4] << std::endl; //checking
// 		std::cout << "cellAbundances[3]: " << cellAbundances[3] << std::endl; //checking
// 		std::cout << "cellAbundances[2]: " << cellAbundances[2] << std::endl; //checking
// 		std::cout << "cellAbundances[1]: " << cellAbundances[1] << std::endl; //checking
// 		std::cout << "cellAbundances[0]: " << cellAbundances[0] << std::endl; //checking
// 		std::cout << "cellAbundances[Stm+1]: " << cellAbundances[Stm+1] << std::endl; //checking
// 		std::cout << "angle: " << angle << std::endl; //checking
// 		std::cout << "abundanceNeighbour[Stm]: " << abundanceNeighbour[Stm] << std::endl; //checking
// 		std::cout << "abundanceNeighbour[Stm+1]: " << abundanceNeighbour[Stm+1] << std::endl; //checking
// 		std::cout << "m_gsp_ptr->strataHeight[Stm+1]: " << m_gsp_ptr->strataHeight[Stm+1] << std::endl; //checking
		
// 		XAbove = XAbove + calculateLight(cellAbundances[Stm+1], angle, abundanceNeighbour[Stm+1], m_gsp_ptr->strataHeight[Stm+1]); //here the function does not actually calculate light, but shade
	
// 		std::cout << "XAbove after the calculateLight was added account for shading by neighboring plants " << XAbove << std::endl; //checking
		
// 		if (XAbove < m_gsp_ptr->lightThreshMedium ){
// 			m_LightR[Stm] = RHigh;
// 			std::cout << "The light in stratum " << Stm << " is High" << std::endl; //checking
// 		} else if (XAbove < m_gsp_ptr->lightThreshLow){
// 			m_LightR[Stm] = RMedium;
// 			std::cout << "The light in stratum " << Stm << " is Medium" << std::endl; //checking
// 		} else{
// 			m_LightR[Stm] = RLow;
// 			std::cout << "The light in stratum " << Stm << " is Low" << std::endl; //checking
// 		}
// 	}
// }

// // in this version of the function I have deleted the m_shading variable. So the abundance above is dierctly compared to the thesholds set in the control file.
// // Added architectural shading as well 
void Cell::updateLight(const std::vector<int>& abundanceNeighbour, const int angle){
	assert(abundanceNeighbour.size() == m_gsp_ptr->noStrata);
	assert(m_gsp_ptr->strataHeight.size() == m_gsp_ptr->noStrata);
	std::vector<int> cellAbundances = calcAbundances();
	assert(cellAbundances.size() == m_gsp_ptr->noStrata);
	
	/* Work down the strata calculating */
	int XAbove = 0;
	// m_LightR[m_gsp_ptr->noStrata-1] = RHigh;

	double Filter_Abundance;

	// Here add that depending on the shading in the cell we adapt the "abundance" of the filter 
	// Constants for readability and to avoid repeated calculations
	const double ONE_THIRD = 1.0 / 3.0;
	const double TWO_THIRDS = 2.0 / 3.0;
	const double EPSILON = 1e-6; // Small value for floating-point comparison

	// Adapt the "abundance" of the filter based on the shading in the cell
	if (std::fabs(m_shading - 0) < EPSILON) {
		Filter_Abundance = 0;
	} else if (std::fabs(m_shading - ONE_THIRD) < EPSILON) {
		Filter_Abundance = m_gsp_ptr->lightThreshMedium;
	} else if (std::fabs(m_shading - TWO_THIRDS) < EPSILON) {
		Filter_Abundance = m_gsp_ptr->lightThreshLow;
	} else if (std::fabs(m_shading - 1) < EPSILON) {
		Filter_Abundance = m_gsp_ptr->lightThreshMedium + m_gsp_ptr->lightThreshLow;
	} else if (0 < m_shading && m_shading < ONE_THIRD) {
		Filter_Abundance = m_shading * (m_gsp_ptr->lightThreshMedium / ONE_THIRD);
	} else if (ONE_THIRD < m_shading && m_shading < TWO_THIRDS) {
		Filter_Abundance = m_gsp_ptr->lightThreshMedium + (m_shading - ONE_THIRD) * ((m_gsp_ptr->lightThreshLow - m_gsp_ptr->lightThreshMedium) / ONE_THIRD);
	} else if (TWO_THIRDS < m_shading && m_shading < 1) {
		Filter_Abundance = m_gsp_ptr->lightThreshLow + (m_shading - TWO_THIRDS) * (m_gsp_ptr->lightThreshMedium / ONE_THIRD);
	} else {
		throw std::runtime_error("Error: architectural shading value is not between [0;1]");
	}

	std::cout << "################################################################################################################## Update the Light Condition in each Stratum after the cohorts have been aged" << std::endl; //checking
	std::cout << "The Filter Abundance calculated from m_shading is " << Filter_Abundance << std::endl; //checking
	std::cout << "XAbove before the architectural shading is added is " << XAbove << std::endl; //checking
	
	XAbove = XAbove + Filter_Abundance;
	
	std::cout << "XAbove after the architectural shading is added is " << XAbove << std::endl; //checking
	std::cout << "The light threshold medium is " << m_gsp_ptr->lightThreshMedium << std::endl; //checking
	std::cout << "The light threshold low is " << m_gsp_ptr->lightThreshLow << std::endl; //checking

	std::cout << "cellAbundances[7]: " << cellAbundances[7] << std::endl; //checking
	std::cout << "cellAbundances[6]: " << cellAbundances[6] << std::endl; //checking
	std::cout << "cellAbundances[5]: " << cellAbundances[5] << std::endl; //checking
	std::cout << "cellAbundances[4]: " << cellAbundances[4] << std::endl; //checking
	std::cout << "cellAbundances[3]: " << cellAbundances[3] << std::endl; //checking
	std::cout << "cellAbundances[2]: " << cellAbundances[2] << std::endl; //checking
	std::cout << "cellAbundances[1]: " << cellAbundances[1] << std::endl; //checking
	std::cout << "cellAbundances[0]: " << cellAbundances[0] << std::endl; //checking
	std::cout << "m_gsp_ptr->noStrata: " << m_gsp_ptr->noStrata << std::endl; //checking

	for (int Stm = m_gsp_ptr->noStrata-1; Stm > 0; Stm--){
		//if (m_gsp_ptr->doesNeighbourinfluence){ // modification by LW 
		std::cout << std::endl; //checking
		std::cout << "Stm: " << Stm << std::endl; //checking
		std::cout << "cellAbundances[Stm+1]: " << cellAbundances[Stm+1] << std::endl; //checking
		std::cout << "cellAbundances[Stm]: " << cellAbundances[Stm] << std::endl; //checking
		std::cout << "angle: " << angle << std::endl; //checking
		std::cout << "abundanceNeighbour[Stm+1]: " << abundanceNeighbour[Stm+1] << std::endl; //checking
		std::cout << "abundanceNeighbour[Stm]: " << abundanceNeighbour[Stm] << std::endl; //checking
		std::cout << "m_gsp_ptr->strataHeight[Stm+1]: " << m_gsp_ptr->strataHeight[Stm+1] << std::endl; //checking
		std::cout << "m_gsp_ptr->strataHeight[Stm]: " << m_gsp_ptr->strataHeight[Stm] << std::endl; //checking

		XAbove = XAbove + calculateLight(cellAbundances[Stm], angle, abundanceNeighbour[Stm], m_gsp_ptr->strataHeight[Stm]); //here the function does not actually calculate light, but shade
	
		std::cout << "XAbove after the calculateLight was added account for shading by neighboring plants " << XAbove << std::endl; //checking
		
		if (XAbove < m_gsp_ptr->lightThreshMedium ){
			m_LightR[Stm-1] = RHigh;
			std::cout << "The light in stratum " << Stm << " is High" << std::endl; //checking
		} else if (XAbove < m_gsp_ptr->lightThreshLow){
			m_LightR[Stm-1] = RMedium;
			std::cout << "The light in stratum " << Stm << " is Medium" << std::endl; //checking
		} else{
			m_LightR[Stm-1] = RLow;
			std::cout << "The light in stratum " << Stm << " is Low" << std::endl; //checking
		}
	}
}

// when do Neighbor is deactivated the angle is 90 which means that x is 0 the ny is 1 and lightNeighbour is 0
int Cell::calculateLight(const int lightAbove, const int angle, const int lightNeighbour, const int height){
	assert(m_shading >= 0.0 && m_shading <= 1.0);
	assert(angle > 0 && angle <= 90);
	assert(lightAbove >= 0 && lightNeighbour >= 0);

	std::cout << "lightAbove: " << lightAbove << ", angle: " << angle << ", lightNeighbour: " << lightNeighbour << ", height: " << height << std::endl; // checking

	float x = std::min(1.0, height/100.0 * 1.0/tan(static_cast<float>(angle) * M_PI / 180.0));
	float y = 1.0-x;

	std::cout << "x: " << x << ", y: " << y << std::endl; // checking

	return static_cast<int> (lightNeighbour * x + lightAbove * y);
} 


std::vector<int> Cell::calcAbundances(){
	std::vector< int > stProfile(m_gsp_ptr->noStrata, 0);
	std::cout << std::endl; //checking

	std::cout << "we are in Cell::calcAbundances() which will be now used in Cell::updateLight()" << std::endl; //checking
	for (int fg=0; fg < m_funcGroups.size(); fg++){
		for (unsigned st=0; st<stProfile.size(); st++){
			stProfile[st] += m_funcGroups[fg].getStratAbund(st);
		}
	std::cout << "getStratAbund: " << m_funcGroups[fg].getName() << " in stratum " << 0 << " is: " << m_funcGroups[fg].getStratAbund(0) << std::endl; //checking
	std::cout << "getStratAbund: " << m_funcGroups[fg].getName() << " in stratum " << 1 << " is: " << m_funcGroups[fg].getStratAbund(1) << std::endl; //checking	
	std::cout << "getStratAbund: " << m_funcGroups[fg].getName() << " in stratum " << 2 << " is: " << m_funcGroups[fg].getStratAbund(2) << std::endl; //checking	
	std::cout << "getStratAbund: " << m_funcGroups[fg].getName() << " in stratum " << 3 << " is: " << m_funcGroups[fg].getStratAbund(3) << std::endl; //checking	
	std::cout << "getStratAbund: " << m_funcGroups[fg].getName() << " in stratum " << 4 << " is: " << m_funcGroups[fg].getStratAbund(4) << std::endl; //checking	
	std::cout << "getStratAbund: " << m_funcGroups[fg].getName() << " in stratum " << 5 << " is: " << m_funcGroups[fg].getStratAbund(5) << std::endl; //checking	
	std::cout << "getStratAbund: " << m_funcGroups[fg].getName() << " in stratum " << 6 << " is: " << m_funcGroups[fg].getStratAbund(6) << std::endl; //checking		
	std::cout << "getStratAbund: " << m_funcGroups[fg].getName() << " in stratum " << 7 << " is: " << m_funcGroups[fg].getStratAbund(7) << std::endl; //checking	
	std::cout << std::endl; //checking
	}
	// Print all elements of the stProfile vector //checking
    std::cout << "stProfile elements: "; //checking
    for (size_t i = 0; i < stProfile.size(); ++i) { //checking
        std::cout << stProfile[i] << " "; //checking
    } //checking
	std::cout << std::endl; //checking
	std::cout << "stProfile.size(): " << stProfile.size() << std::endl; //checking
	std::cout << "stProfile[6]: " << stProfile[6] << std::endl; //checking
	std::cout << std::endl; //checking

	return stProfile;
}

std::vector<int> Cell::calcAbundances_per_PFG(int fg){
	std::vector< int > stProfile(m_gsp_ptr->noStrata, 0);
	// for (int fg=0; fg < m_funcGroups.size(); fg++){
		for (unsigned st=0; st<stProfile.size(); st++){
			stProfile[st] += m_funcGroups[fg].getStratAbund_LW(st);
		}
	return stProfile;
}
