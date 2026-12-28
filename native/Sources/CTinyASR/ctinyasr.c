// Anchor translation unit so SwiftPM compiles the C target (it has
// only headers otherwise) and links libtinyasr.a.
#include "tinyasr.h"

unsigned int ctinyasr_abi_version(void) {
    return tinyasr_version();
}
