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
 // JJ complete restructuring and cleanup; reimplementation of disturbance and soil checks
 // --------------------------------------------------------------------------


#include "FuncGroup.h"

#include "GSP_PLANTS.h"

#include "PropPool.h"
#include "PFG.h"
#include "FGUtils.h"
#include "Cohort.h"
#include "PFGdisturbance.h"

#include "rng.h"
/** @cond */
#include <vector>
#include <string>
#include "easylogging++.h"
#include <string_view>
#include <random>
/** @endcond */

//==============================================================================
//public:
FuncGroup::FuncGroup(): m_FGparams_ptr(nullptr), m_FGdist_ptr(nullptr), m_pools(std::vector<PropPool> { PropPool(0, false, 0), PropPool(0, true, 0)}), m_MaxA_value(0){}

FuncGroup::FuncGroup(const FuncGroup& other): 
	m_FGparams_ptr(other.m_FGparams_ptr), m_FGdist_ptr(other.m_FGdist_ptr), m_pools(other.m_pools), m_cohorts(other.m_cohorts), m_MaxA_value(other.m_MaxA_value){}

    // FuncGroup(const PFG* pfg, const PFGDisturbances* disturbance, const std::vector<int>& cohortSize, const int poolSize, const std::vector<Resource>& lightR);
    // // Other members...


FuncGroup::FuncGroup(const PFG* pfg, const PFGDisturbances* disturbance, const std::vector<int>& cohortSize, const int poolSize, const std::vector<Resource>& lightR): //to do: pack these into a vector
		m_FGparams_ptr(pfg), m_FGdist_ptr(disturbance),
		m_pools(std::vector<PropPool> { PropPool(0, false, 0), PropPool(poolSize, true, 0)}),
		m_MaxA_value(pfg->MaxA_value),
		m_LightR(lightR)
{
			
			std::cout << "Constructor: m_MaxA_value = " << m_MaxA_value << std::endl << std::flush; //checking
			//very simple way to create random starting distribution (random abundances)
			std::uniform_int_distribution<> dis(0, cohortSize[0]);
			
			

			assert (cohortSize.size() == 4); //note that cohorts[3] is silently ignored!
			assert(poolSize>= 0);
			int r = dis(RNGs::mersenne);
			// r = dis(RNGs::mersenne);
			m_cohorts.reserve(1);
			m_cohorts.push_back(Cohort{r, cohortSize[1], cohortSize[2]}); // when we check the abundance of the new plants, for the 0 year old ones it will be: ImmSize*r and for the 1 year old ones also if maturity is > 1, otherwise abundance will be r*1, the getCount() will give us the sum. 

			std::cout << "check minAge of the cohorts before possible removal" << m_cohorts.front().Ay << std::endl  << std::flush; //checking
			std::cout << "check maxAge of the cohorts before possible removal" <<m_cohorts.back().Ao << std::endl  << std::flush; //checking




			std::cout << "We are at the end of the FuncGroup::FuncGroup constructor" << std::endl << std::flush; //checking
			std::cout << std::endl; //checking
			std::cout << "Looking at PFG: " << pfg->name << std::endl << std::flush; //checking
			std::cout << "Cohort size (r) of the new cohort that was added: " << r << "; Age Ay: " << cohortSize[1] << "; Age Ao: "<< cohortSize[2] << std::endl << std::flush; //checking
			std::cout << "ImmSize is " << m_FGparams_ptr->ImmSize << std::endl << std::flush; //checking
			std::cout << "Maturity is " << m_FGparams_ptr->M << std::endl << std::flush; //checking
			std::cout << "abdundance with getCount is " << getCount() << std::endl << std::flush; //checking
			std::cout << "Max_Abund_value is in the Funcgroup ctr is " << m_MaxA_value << std::endl << std::flush; //checking
			std::cout << "pfg->MaxA_value used for the Funcgroup ctr is" << pfg->MaxA_value << std::endl << std::flush; //checking
			std::cout << "check if abdundance with getCount is calculated as I think as r*2*ImmSize=  " << r*2*m_FGparams_ptr->ImmSize << "  (this is only true if maturity is not 1, otherwise getCount should be r*1+r*ImmSize)" <<  std::endl << std::flush; //checking


			// Added that the cohorts that are placed during the initialization step are removed if they can not germinate or tolerate the architecture shading as a 0 or 1 year old plant
			if (!m_FGparams_ptr->LightTolerance[LifeStage::Germinant][lightR[0]]) {
				std::cout << "We are still in the FuncGroup ctr" << std::endl << std::flush;
				std::cout << "The light condition lightR[0] is " << lightR[0] << std::endl;
				std::cout << "and the light tolerance for Germinant for this conidtion is " << m_FGparams_ptr->LightTolerance[LifeStage::Germinant][lightR[0]] << std::endl << std::flush;
				std::cout << "Light tolerance for Germinant does not match the condition for " << pfg->name << std::endl << std::flush;
				std::cout << "The germinant plants of this PFG will be removed at the end of the FuncGroup ctr" << std::endl << std::flush;
				removeCohort(0, 0);
			}

			if (m_FGparams_ptr->M > 1){
				if (!m_FGparams_ptr->LightTolerance[LifeStage::Immature][lightR[1]]) {
					std::cout << "We are still in the FuncGroup ctr" << std::endl << std::flush;
					std::cout << "The light condition lightR[1] is " << lightR[1] << std::endl << std::flush;
					std::cout << "and the light tolerance for Immatures (M > 1) for this condition is " << m_FGparams_ptr->LightTolerance[LifeStage::Immature][lightR[1]] << std::endl << std::flush;
					std::cout << "Light tolerance for Immatures does not match the condition for" << pfg->name << std::endl << std::flush;
					std::cout << "The cohort 1-1 will be removed at the end of the FuncGroup ctr" << std::endl << std::flush;
					removeCohort(1, 1);
				}
			}

			if (m_FGparams_ptr->M == 1){
				if (!m_FGparams_ptr->LightTolerance[LifeStage::Mature][lightR[1]]) {
					std::cout << "We are still in the FuncGroup ctr" << std::endl << std::flush;
					std::cout << "The light condition lightR[1] is " << lightR[1] << std::endl << std::flush;
					std::cout << "and the light tolerance for Matures (M == 1) for this condition is " << m_FGparams_ptr->LightTolerance[LifeStage::Mature][lightR[1]] << std::endl << std::flush;
					std::cout << "Light tolerance for Matures does not match the condition for" << pfg->name << std::endl << std::flush;
					std::cout << "The cohort 1-1 will be removed at the end of the FuncGroup ctr" << std::endl << std::flush;
					removeCohort(1, 1);
				}
			}


			if (m_cohorts.empty()) { // added by laura because of error segmentation fault because the m_cohorts vector was empty
				std::cout << "Attention! we are at the end of the FuncGroup ctr and removing the cohort(s) leads to m_cohorts being empty" << std::endl << std::flush; //checking
				std::cout << "We are adding an empty cohort with Csize 0 and age 0-0" << std::endl << std::flush; //checking
				m_cohorts.push_back(Cohort{0, 0, 0}); // added by laura becasue I got an error that I an segmentation fault because the m_cohorts vector was empty
			}

			std::cout << "check minAge of the cohorts after possible removal" << m_cohorts.front().Ay << std::endl  << std::flush; //checking
			std::cout << "check maxAge of the cohorts after possible removal" <<m_cohorts.back().Ao << std::endl  << std::flush; //checking

}

FuncGroup::FuncGroup(const PFG* pfg, const PFGDisturbances* disturbance, const std::vector<int>& cohortSize, const int poolSize, int n): //to do: pack these into a vector
		m_FGparams_ptr(pfg), m_FGdist_ptr(disturbance),
		m_pools(std::vector<PropPool> { PropPool(0, false, 0), PropPool(poolSize, true, 0)}),
		m_MaxA_value(pfg->MaxA_value)
{
			
			std::cout << "Constructor: m_MaxA_value = " << m_MaxA_value << std::endl; //checking
			//very simple way to create random starting distribution (random abundances)
			std::uniform_int_distribution<> dis(0, cohortSize[0]);


			std::cout << "Max_Abund_value is in the Funcgroup ctr is" << m_MaxA_value << std::endl; //checking
			std::cout << "pfg->MaxA_value used for the Funcgroup ctr is" << pfg->MaxA_value << std::endl; //checking
			assert (cohortSize.size() == 4); //note that cohorts[3] is silently ignored!
			assert(poolSize>= 0);
			int r = dis(RNGs::mersenne);
			// r = dis(RNGs::mersenne);
			m_cohorts.reserve(1);
			m_cohorts.push_back(Cohort{n, cohortSize[1], cohortSize[2]});
}


/*----------------------------------------------------------------------------*/
//main functions

// Getter function definition
int FuncGroup::getMaxAValue() const {
    return m_MaxA_value;
}

void FuncGroup::germinateAndRecruit(
	const GSP_PLANTS* const gsp, const int seeds_in, const Resource& R0, const bool affected_by_env ){

	// check the youngest and oldest individual 
	// m_cohorts
		
	std::cout << "The m_MaxA_value in germinateAndRecruit is: " << m_MaxA_value << std::endl; //checking
	assert(seeds_in >= 0);
	assert(R0 >= 0 && R0 < Rcount);
	assert(gsp != nullptr);
	assert(m_FGparams_ptr);
	PropPool* App_ptr = &m_pools.at(PoolType::ActiveP);
	PropPool* Dpp_ptr = &m_pools.at(PoolType::DormantP);

	//1. calculate available seeds (seed pool, regional model, and dispersed seeds) 
	int SeedInput = seeds_in;
	int AvailSeeds = App_ptr->getSize() + SeedInput;
	
	//2. calculate germination rate
	// const std::vector<int> abunds{gsp->maxAbundLow,gsp->maxAbundMedium, gsp->maxAbundHigh}; // make MaxAbund continous
	// double GerminRate = static_cast<double>(std::min(abunds[static_cast<int>(m_FGparams_ptr->MaxA)-1], AvailSeeds)) ; // make MaxAbund continous
	double GerminRate = static_cast<double>(std::min(m_MaxA_value, AvailSeeds)) ;
	
	std::cout << "The GerminRate is: " << GerminRate << std::endl; //checking
	std::cout << "The AvailSeeds is: " << AvailSeeds << std::endl; //checking
	// if (gsp->doesLightInteraction){
		assert(m_FGparams_ptr->LightActiveGerm[R0] < Fract::Fcount);
		GerminRate *= FractToDouble(m_FGparams_ptr->LightActiveGerm[R0]);


	std::cout << "FractToDouble(m_FGparams_ptr->LightActiveGerm[R0]): " << FractToDouble(m_FGparams_ptr->LightActiveGerm[R0]) << std::endl; //checking
	std::cout << "LightActiveGerm[R0]: " << m_FGparams_ptr->LightActiveGerm[R0] << std::endl; //checking
	std::cout << "The GerminRate after LightActiveGerminationwas applied is: " << GerminRate << std::endl; //checking
	// }
	/* 3. put inactive seeds back */
	App_ptr->EmptyPool();
	App_ptr->PutSeedInPool(AvailSeeds - GerminRate);

	std::cout << "(AvailSeeds - GerminRate): " << AvailSeeds - GerminRate << std::endl; //checking

	/* 4. Recruitment */
	// if (!gsp->doesLightInteraction) doRecruitment(AvailSeeds, gsp, R0, affected_by_env);
	// else{
	std::cout << "The Light Condition is: " << R0 << " in stratum 0 and light tolerance for germination the PFG in stratum 0 is: " <<  m_FGparams_ptr->LightTolerance[LifeStage::Germinant].at(R0) << std::endl; // checking
		if (m_FGparams_ptr->LightTolerance[LifeStage::Germinant].at(R0)){
			doRecruitment(GerminRate, gsp, R0, affected_by_env);
			std::cout << "We are in FuncGroup::germinateAndRecruit after FuncGroup::doRecruitment()" << std::endl; //checking"
			std::cout << "********************************************************************** the getCount after Recruitment is " << getCount() << std::endl; //checking"
		} else{} //die
	// }  
	// 5. age inactive seeds
	//seed dormancy is deactivated for now. I suggest first rewriting the PropPool class. 
	App_ptr->AgePool1(m_FGparams_ptr->PoolL[PoolType::ActiveP]);
	// if (m_FGparams_ptr->innateDormancy){Dpp_ptr->AgePool1((m_FGparams_ptr->PoolL[PoolType::ActiveP]));}
}

/*-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=*/

void FuncGroup::age(int maxAge){
	assert(maxAge >= -1);
	if (maxAge == -1) maxAge = m_FGparams_ptr->L;

	if (m_cohorts.size() > 0){
		for (unsigned i=0; i<m_cohorts.size(); i++){
			m_cohorts[i].Ay += 1;
			m_cohorts[i].Ao = std::min( m_cohorts[i].Ao + 1,  maxAge);  //JJ Ao cannot exceed maxAge!
		}
		/* check that maximum age has not been exceeded in the last cohort */  //<<<<-----  JJ: are the cohorts guaranteed to be sorted by Age??
		/* if it is the case, remove the last cohort */
		if (m_cohorts.back().Ay >  m_cohorts.back().Ao){
			m_cohorts.pop_back();
		}
	}
}
//potentially better version:
// void FuncGroup::age(){
// 	for (unsigned i=0; i<m_cohorts.size(); i++){
// 		m_cohorts[i].Ay += 1;
// 		if (m_cohorts[i].Ay >  m_FGparams_ptr->L){
// 			m_cohorts.erase(m_cohorts.begin()+i); // in contrast to above, this version does not mind the sorting. If indeed at the end of the vector, there is no performance diff
// 		} else{
// 			m_cohorts[i].Ao = std::min( m_cohorts[i].Ao + 1,  m_FGparams_ptr->L);
// 		}
// 	}
// }



/*-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=*/

void FuncGroup::die(const std::vector<Resource>& light){
	if (m_cohorts.size()== 0){ return; }

	/* Fill the stratum according to Cohorts of each PFG */
	int co = 0;
	while (co < m_cohorts.size()){
		int ayTemp = m_cohorts[co].Ay;
		int aoTemp = m_cohorts[co].Ao;

		/* Get the first stratum which cohort filled */
		int st = 0;
		// std::cout << "light.size() = " << light.size() << "  m_FGparams_ptr->Strata.size() = " << m_FGparams_ptr->Strata.size() << std::endl;
		// std::cout << m_FGparams_ptr->Strata.size();
		// std::cout << light.size();

		std::cout << "m_FGparams_ptr->Strata.size() =" << m_FGparams_ptr->Strata.size() << std::endl; //checking
		std::cout << "light.size()+1 =" << light.size()+1 << std::endl; //checking	
		
		assert(m_FGparams_ptr->Strata.size() == (light.size()+1));
		while (ayTemp >= m_FGparams_ptr->Strata[st+1]) { st++; }

		/* only matures or only immature plants in this cohort */
		if (ayTemp >= m_FGparams_ptr->M || aoTemp <m_FGparams_ptr->M){ 
			/* check if plants are able to survive in this strata */
			bool survival = ayTemp >= m_FGparams_ptr->M ? 
				m_FGparams_ptr->LightTolerance[LifeStage::Mature][light.at(st)] :
				m_FGparams_ptr->LightTolerance[LifeStage::Immature][light.at(st)];

			if (survival){
				if (aoTemp < m_FGparams_ptr->Strata[st+1]) {co++;} /* All Plants are in the same stratum, The whole group survives */
				else{ /* Plants covered more than a lone stratum */
					splitCohort(co, m_FGparams_ptr->Strata[st+1]-1);
					co++;
					}
			} else{  //no survival
				// std::cout << "We are in FuncGroup::die right before FuncGroup::removeCohort() and the getCount() is: " << getCount() << std::endl; //checking
				removeCohort(ayTemp, std::min(aoTemp, m_FGparams_ptr->Strata[st+1]-1));
				// std::cout << "We are in FuncGroup::die after FuncGroup::removeCohort() and the getCount() is: " << getCount() << std::endl; //checking
			}
		} else{  /* If there are both immatures and matures plants in this cohort */
			splitCohort(co, m_FGparams_ptr->M -1);
			co++;
		}
	} //end of cohorts
	pickupCohorts();
} 

/*-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-*/


void FuncGroup::beDisturbed(const std::map<std::string, double>& dist){
	// LOG(DEBUG) << "PFG " << getName();
	// LOG(DEBUG) << "Disturbances from animal model ";
	// for (auto& d : dist){
	// 	LOG(DEBUG) << "Disturbance type: "<< d.first << " with magnitude "<< d.second;
	// }
	
	if (m_FGdist_ptr->distResponse.contains(LifeStage::Immature)){
		// LOG(DEBUG) << "Disturbances known for immatures of PFG "<< getName()<< ": " << m_FGdist_ptr->distResponse.at(LifeStage::Immature).size();
		std::map<std::string, const Dist> temp = m_FGdist_ptr->distResponse.at(LifeStage::Immature);
		// LOG(DEBUG) << "Disturbances known for immatures: " << temp.size();
		for (auto& p : temp){
			// LOG(DEBUG) << "Disturbance type: "<< p.first << " with magnitude "<< p.second.propKilled;
			if (dist.contains(p.first) ){
				reduceCohort(0, (m_FGparams_ptr->M-1), (1- p.second.propKilled * dist.at(p.first)));
				//reduce seed pool by seedsKilled
				//ignore resprouting
				// LOG(DEBUG) << "Disturbed.";
			}
			// else {LOG(DEBUG) << "no Disturbance found";}
		}
	}
	// else {LOG(DEBUG) << "No disturbances known (immatures) for PFG " << getName();}
	
	//same for matures
	if (m_FGdist_ptr->distResponse.contains(LifeStage::Mature)){
		// LOG(DEBUG) << "Disturbances known for matures of PFG "<< getName()<< ": " << m_FGdist_ptr->distResponse.at(LifeStage::Mature).size();
		std::map<std::string, const Dist> temp = m_FGdist_ptr->distResponse.at(LifeStage::Mature);
		for (auto& p : temp){
			// LOG(DEBUG) << "Disturbance type: "<< p.first << " with magnitude "<< p.second.propKilled;
			if (dist.contains(p.first)){
				reduceCohort(m_FGparams_ptr->M, m_FGparams_ptr->L, (1- p.second.propKilled * dist.at(p.first)));
				// LOG(DEBUG) << "Disturbed.";
			}
			// else {LOG(DEBUG) << "no Disturbance found";}
		}
	}
	// else {LOG(DEBUG) << "No disturbances known (Matures) for PFG " << getName();}
}

/*----------------------------------------------------------------------------*/
//getters

int FuncGroup::getCount(int Age0, int Age1) const {
	int MaturityAge = m_FGparams_ptr->M;
	assert(Age0 >=0 && Age1 >= 0);
	if (Age0 > Age1) std::swap(Age0, Age1);
	if (m_cohorts.size() == 0){return(0);}

	/* initialize count to 0 */
	int CsizeTot = 0;
	for (int i=0; i<m_cohorts.size(); i++){
		int Ay = m_cohorts.at(i).Ay;
		int Ao = m_cohorts.at(i).Ao;


		if (Age0 > Ao || Age1 < Ay){ continue; } /* check if cohort is concerned */
		else{
			int Csize = m_cohorts.at(i).CSize;

			if (Ao >= MaturityAge && Age1>= MaturityAge){ // some matures in this cohort
				int matLegPart = std::min(Ao, Age1) - std::max(MaturityAge, std::max(Ay, Age0) ) + 1;
				CsizeTot += matLegPart * Csize;
			}

			if (Ay < MaturityAge && Age0 < MaturityAge){ // some immatures in this cohort
				int immLegPart = std::min(MaturityAge -1, std::min(Ao, Age1) ) - std::max(Ay,Age0) + 1;
				CsizeTot += (immLegPart * Csize * m_FGparams_ptr->ImmSize);
			}

		}
	} // end of loop on cohorts
	return CsizeTot;
} 

int FuncGroup::getCount() const{
	return getCount( 0, m_FGparams_ptr->L );
}


int FuncGroup::getStratAbund(int stratum) const{
	assert(stratum >= 0);
	if (stratum > m_FGparams_ptr->MaxStratum ) return 0;

	const std::vector<int>& Strata {m_FGparams_ptr->Strata};
	int youngest = Strata[stratum];
	int oldest;

	// make sure that the function does not overestimate the abundnace of PFGs that skip a stratum 	
	// Check if Strata[stratum] == Strata[stratum + 1], modification by LW 
    if (Strata[stratum] == Strata[stratum + 1]) { // modification by LW 
       return 0;	// modification by LW
    }	

	if (stratum == m_FGparams_ptr->MaxStratum) oldest = m_FGparams_ptr->L; else oldest = Strata[stratum+1] - 1;
	return static_cast<int> (getCount(youngest, oldest) * m_FGparams_ptr->LightShadeFactor);
}

// Light Shade Factor is not taken into account- this function is used for outputting the abundance per stratum in the csv files
int FuncGroup::getStratAbund_LW(int stratum) const{
	assert(stratum >= 0);
	if (stratum > m_FGparams_ptr->MaxStratum ) return 0;

	const std::vector<int>& Strata {m_FGparams_ptr->Strata};
	int youngest = Strata[stratum];
	int oldest;

	// make sure that the function does not overestimate the abundnace of PFGs that skip a stratum
	// Check if Strata[stratum] == Strata[stratum + 1], modification by LW 
    if (Strata[stratum] == Strata[stratum + 1]) { // modification by LW 
       return 0;	// modification by LW
    }	

	if (stratum == m_FGparams_ptr->MaxStratum) oldest = m_FGparams_ptr->L; else oldest = Strata[stratum+1] - 1;
	return static_cast<int> (getCount(youngest, oldest));
}



int FuncGroup::getFecund() const{
	int matAbund =0;
	/* get mature Abundance = any individual between maturation and max life span*/
	if (m_FGparams_ptr->M < m_FGparams_ptr->L){
	  matAbund = getCount(m_FGparams_ptr->M, m_FGparams_ptr->L);
	 }
//	 logg.debug("matAbund = ", matAbund, "  m_abundLimit = ", m_abundLimit, "  m_FGparams->getPotentialFecund() = ", m_FGparams->getPotentialFecund());
	return std::min(matAbund, m_MaxA_value) * m_FGparams_ptr->potentialFecundity;
}

std::string FuncGroup::getName() const{return(m_FGparams_ptr->name);}


void FuncGroup::show() const{
	LOG(DEBUG) << "FunctGroup :" << "\nFG = " << m_FGparams_ptr->name;
	for (unsigned i =0; i<m_cohorts.size(); i++){
		LOG(DEBUG) << "SIZE: " << m_cohorts[i].CSize << "  AY: " << m_cohorts[i].Ay << " AO: " << m_cohorts[i].Ao;
	}
	for (unsigned i=0; i<m_pools.size();i++){
		m_pools[i].show();
	}
}


bool FuncGroup::checkSoilClass(std::string_view soilClass) const{
	if (m_FGparams_ptr->soilTol.size()==0){LOG(FATAL) << "This PFG has no soil tolerance";}

	for (int i = 0; i < m_FGparams_ptr->soilTol.size(); i++) {
		if (m_FGparams_ptr->soilTol[i] == soilClass) return true;
	}
	return false;
}

bool FuncGroup::checkSoilDepth(int soilDepth) const{
	assert (soilDepth >= 0);
	if (soilDepth < m_FGparams_ptr->DepthReq) return false;
	else return true;
}

void FuncGroup::remove(){
	removeCohort(0, m_FGparams_ptr->L);
}

//==============================================================================
//private

/*----------------------------------------------------------------------------*/
//functions to perform the main tasks

void FuncGroup::AgePool1(const PoolType& pt){
	assert(pt < PoolType::PTcount); 
	
	m_pools[pt].AgePool1(m_FGparams_ptr->PoolL[pt]);
}

void FuncGroup::AgePool1(){
	for (int pt=0; pt<PTcount; pt++){
		this->AgePool1((PoolType) pt);
	}
}

int FuncGroup::getMatTime(bool affected_by_env){
	assert (!affected_by_env); //function is a relic from FATE and I dont like it.
	
	if (affected_by_env) {return m_FGparams_ptr->L;} 	// affected by environment
	else {return m_FGparams_ptr->M;} 					// not affected by environment
}


// Version in which the getStratum was exchanged for getCount
int FuncGroup::doRecruitment(int seeds, const GSP_PLANTS* const gsp, const Resource& R0, const bool affected_by_env){
	std::cout << "We are in FuncGroup::doRecruitment" << std::endl; //checking
	std::cout << "The number of seeds is: "<< seeds << std::endl; //checking
	assert(seeds >= 0);
	if (affected_by_env) return 0;
	// do recruitment only if abundance of the PFG in the whole cell is <  max abund * (1 + ImmSize)
	//const std::vector<int> abunds{gsp->maxAbundLow,gsp->maxAbundMedium, gsp->maxAbundHigh};

	std::cout << "->" << std::endl; //checking
	std::cout << "We are in FuncGroup::doRecruitment" << std::endl; //checking
	std::cout << "Name of the PFG: " << m_FGparams_ptr->name << "; ImmSize: "<< m_FGparams_ptr->ImmSize << "; MaxAbund " << m_MaxA_value << std::endl; //checking


	if(getCount() >= ((1+ m_FGparams_ptr->ImmSize) * m_MaxA_value)){ //checking
		std::cout << "The getCount() is > than the max abund * (1 + ImmSize) and No seeds of this PFG can germinate" << std::endl; //checking
		std::cout << "The getCount() is: " << getCount() << std::endl; //checking
		std::cout << "The max threshold is: " << ((1+ m_FGparams_ptr->ImmSize) * m_MaxA_value) << std::endl; //checking
		std::cout << "The number of seeds would have been " << seeds << std::endl; //checking
		std::cout << "   ### Next PFG ###   " << std::endl; //checking
	};	
	if(getCount() >= ((1+ m_FGparams_ptr->ImmSize) * m_MaxA_value)) return 0;

	else {
		
		std::cout << "The getCount() is < than the max abund * (1 + ImmSize) and seeds of this PFG can germinate" << std::endl; //checking
		int getCountbeforeSuccession = getCount(); //checking
		std::cout << "getCount() before the seeds have been added " << getCountbeforeSuccession << std::endl; //checking
		std::cout << "The seeds variable itself " << seeds << std::endl; //checking

		addCohort( static_cast<int>(seeds), 0, 0);

		std::cout << "getCount() after the seeds have been added " << getCount() << std::endl; //checking
		int expectedCount = static_cast<int>(getCountbeforeSuccession + m_FGparams_ptr->ImmSize * seeds); //checking
		bool doIUnderstandGetCount = (expectedCount == getCount()); //checking
		std::cout << "Check if it is the same as getCountbefore + ImmSize * seeds: " << (doIUnderstandGetCount ? "True" : "False") << std::endl; //checking
		std::cout << "The Csize of the new Cohort is exactly seeds but when we calculate getCount() we have to account for the Immature Size of the PFGs" << std::endl; //checking
		std::cout << "CSize of the new cohort at position [0], should be the same as seeds, CSize:  " << m_cohorts[0].CSize << " and seeds: " << seeds << std::endl; //checking
		std::cout << "   ### Next PFG ###   " << std::endl; //checking
		
		return seeds;

	}
}


// Backup of the doRecruitment function
// in this function I have added that for the building the light consumption value stops at a specific carrying capacity. 
// int FuncGroup::doRecruitment(int seeds, const GSP_PLANTS* const gsp, const Resource& R0, const bool affected_by_env){
// 	assert(seeds >= 0);
// 	if (affected_by_env) return 0;
// 	// do recruitment only if abundance in stratum 0 is <  max abund * (1 + ImmSize)
// 	const std::vector<int> abunds{gsp->maxAbundLow,gsp->maxAbundMedium, gsp->maxAbundHigh};
// 	if(getName() != "building" && getStratAbund(0) >= ((1+ m_FGparams_ptr->ImmSize) * abunds[static_cast<int>(m_FGparams_ptr->MaxA)-1])) return 0;

// 	// add a while loop, while the getcount for for building is below car. pac. add cohorts. 

// 	// added next line with Viky
// 	// not use getStratAbund() becasue this way I can only check for one stratum but I need all the strata that are above a pfg
// 	// so that means for full shade plants I need all light consumption that is above > stratum 0
// 	// and for the half shade plants I need all light consumption that is above > stratum 1
// 	// first try of with getCount(0, 299)
// 	// add a for loop to add cohorts until the getStratAbund(4) is reached.
// 	if(getName() == "building"){ 
// 		while (getCount(0, 299) < (abunds[static_cast<int>(m_FGparams_ptr->MaxA)-1]))
// 		{
// 			addCohort( static_cast<int>(seeds), 0, 0);
// 		}
// 	}

// 	if(getName() == "building" && getCount(0, 299) >= (abunds[static_cast<int>(m_FGparams_ptr->MaxA)-1])){ 
// 				return 0;
// 		}

// 	// for a half shade building it has to be: x > MedThreshold && x < LowThreshold
// 	// for a full shade building it has to be: >= LowThreshold
// 	// a no shade building is not needed. 
// 	// currently also the most upper startum with building is hardcoded to 4. 

// 	if (getName() != "building"){
// 		addCohort( static_cast<int>(seeds), 0, 0);
// 		return seeds;
// 	}

// 	return 0; 
// }

// This is a backup of the function
// int FuncGroup::doRecruitment(int seeds, const GSP_PLANTS* const gsp, const Resource& R0, const bool affected_by_env){
// 	assert(seeds >= 0);
// 	if (affected_by_env) return 0;
// 	// do recruitment only if abundance in stratum 0 is <  max abund * (1 + ImmSize)
// 	const std::vector<int> abunds{gsp->maxAbundLow,gsp->maxAbundMedium, gsp->maxAbundHigh};
// 	if(getStratAbund(0) >= ((1+ m_FGparams_ptr->ImmSize) * abunds[static_cast<int>(m_FGparams_ptr->MaxA)-1])) return 0;

// 	else {
// 		addCohort( static_cast<int>(seeds), 0, 0);
// 		return seeds;
// 	}
// }




/*----------------------------------------------------------------------------*/
	//functions to manipulate cohorts


void FuncGroup::addCohort(const int& cSize, int ay, int ao){
	if (ay > ao) std::swap(ay, ao);
	assert(cSize >= 0 && ay >= 0 && ao >= 0	);
		//each cohort has a minimum age (ay) and a maximum age (ao);
		//if the new cohort is younger than the minimum age of any cohort, it is added at the beginning of the vector
		//if it is older than the maximum age of the any cohort, it is added at the end of the vector
		//if it is within the range of the cohorts, then the cohort is disassembled into individual ages, 
		//the new cohort is added, and the thing is put back together again
	if (cSize == 0){ return;}
	int tempCSize = cSize;

	// if (m_cohorts.empty()) { // added by laura becasue I got an error that I an segmentation fault because the m_cohorts vector was empty
    //     std::cout << "attention m_cohorts is empty" << std::endl; //checking
	// 	std::cout << "We are adding an empty cohort with Csize 0 and age 0-0" << std::endl; //checking
	// 	m_cohorts.push_back(Cohort{0, 0, 0}); // added by laura becasue I got an error that I an segmentation fault because the m_cohorts vector was empty
    // }

	std::cout << "m_cohorts.front().Ay = " << m_cohorts.front().Ay << std::endl; //checking
	std::cout << "m_cohorts.back().Ao = " << m_cohorts.back().Ao << std::endl; //checking

	int minAge = m_cohorts.front().Ay;
	int maxAge = m_cohorts.back().Ao;

	if (ao < minAge) m_cohorts.insert(m_cohorts.begin(), Cohort{tempCSize, ay, ao}); //new cohort is younger
	else if (ay > maxAge) m_cohorts.push_back(Cohort{tempCSize, ay, ao}); //new cohort is older
	else { //disassembly required
		std::vector<int> tempCohortList(std::max(ao, maxAge)+1, 0);
		for (auto it = m_cohorts.begin(); it != m_cohorts.end(); it++){
			for (int i = it->Ay; i <= it->Ao; i++){
				tempCohortList[i] += it->CSize; //+= in case there are overlapping cohorts
			}
		}
		//add the new cohort to the vector
		for (int i = ay; i <= ao; i++){
			tempCohortList[i] += tempCSize;
		}
		//merge the vector into a new cohort list
		m_cohorts.clear();
		for (int i = 0; i < tempCohortList.size(); i++){
			if (tempCohortList[i] > 0) m_cohorts.push_back(Cohort{tempCohortList[i], i, i});
		}
		pickupCohorts();
	}
}

/*-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-*/

void FuncGroup::removeCohort(int ay, int ao){
	assert(ay >= 0 && ao >= 0);
	if (ay > ao) std::swap(ay, ao);

	int minAge = m_cohorts.front().Ay;
	int maxAge = m_cohorts.back().Ao;

	//distinguish three cases:
	//1: ay and ao are outside the cohorts range: delete nothing
	//2: all cohorts falls fully inside ay, ao: delete the whole cohort
	//3: cohorts are partially within ay, ao: ignore the cohorts that are outside the range, 
	//	cut the cohorts that are partially in the range

	if (ay > maxAge || ao < minAge)  return; //case 1
	else if (ay <= minAge && ao >= maxAge){ ///case 2
		m_cohorts.clear();
		return;
	} else {  //case 3
		for (auto it = m_cohorts.begin(); it != m_cohorts.end();){
			if (it->Ao < ay || it->Ay > ao){ //ignore cohorts outside the range
				++it;
			} else if (it->Ao <= ao && it->Ay >= ay){ //delete cohorts fully within the range
				it = m_cohorts.erase(it);
			} else {   //cut cohorts partially within the range
				if (it->Ay < ay){
					it->Ao = ay - 1;
				}
				if (it->Ao > ao){
					it->Ao = ao;
				}
			}
		}
	}

}

/*-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-*/

void FuncGroup::reduceCohort(int ay, int ao, const double& multiplyBy){
	assert(ay >= 0 && ao >= 0 && multiplyBy >= 0 && multiplyBy <= 1);
	if (m_cohorts.size() == 0){ return;}

	//need to split the cohorts around the ay/ao values, so that cohorts get differentially affected
	for (unsigned co=0; co<m_cohorts.size(); co++){
		if (m_cohorts[co].Ay > ao){ // no more concerned cohort : ao < getAy
			break;
		}
		if (m_cohorts[co].Ao < ay){ // makes the loop jump until we get to the first concerned cohort
			continue;
		}
		if (m_cohorts[co].Ay < ay){ // INSIDE THE COHORT : ay > getAy : split the cohort and call recursively
			this->splitCohort(co, ay-1);
			continue;
		}
		if (m_cohorts[co].Ao > ao){ // INSIDE THE COHORT : ao < getAo : split the cohort and call recursively
			this->splitCohort(co, ao);
		}

		unsigned newSize = (unsigned) ( m_cohorts[co].CSize * multiplyBy );
		if (newSize > 0){ /* 2. REDUCE THIS cohort ABUNDANCE + CONTINUE THE LOOP */
			m_cohorts[co].CSize = newSize;
		} else{ /* 3. REMOVE THE COHORT */
			this->removeCohort(m_cohorts[co].Ay, m_cohorts[co].Ao);
			co--;
		}
	}
	/* pick up cohorts (optional) */
	this->pickupCohorts();
}

/*-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-*/

void FuncGroup::splitCohort(const int& i, const int& age){
	assert(i >= 0 && age >= 0);
	std::vector< Cohort >::iterator it = m_cohorts.begin() + i + 1;
	Cohort newCohort{m_cohorts[i].CSize, age + 1, m_cohorts[i].Ao}; //copy but age +1
	m_cohorts[i].Ao = age; //original
	m_cohorts.insert(it, newCohort);
}

/*-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-*/

void FuncGroup::pickupCohorts(){
	if (m_cohorts.size()<= 1){ return; }
	for (unsigned co=0; co<m_cohorts.size()-1; co++){
		//check if successive cohorts have the same abundance and are juxtaposed (ao + 1 = ay)
		if ((m_cohorts[co].CSize == m_cohorts[co+1].CSize && (m_cohorts[co].Ao + 1) == m_cohorts[co+1].Ay)){
				m_cohorts[co].Ao  = m_cohorts[co+1].Ao; 
				m_cohorts.erase(m_cohorts.begin() + co + 1 ); 
				pickupCohorts();
		}
	}
}
