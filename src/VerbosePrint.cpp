#include "VerbosePrint.h"
#include <iostream>

// Function to print verbose messages
void verbosePrint(bool verbose, const std::string& message) {
    if (verbose) {
        std::cout << message << std::endl;
    }
}