// AUTO-GENERATED JRMemoryEngine stubs
#include "JRMemory.framework/Headers/MemScan.h"
#include <vector>
#include <string>
#include <map>
#include <unordered_map>
#include <mach/mach.h>
#include <stdint.h>

void JRMemoryEngine::JRNearBySearch(int a0, void * a1, size_t a2) {
}

void JRMemoryEngine::JRWriteMemory(unsigned long long a0, void * a1, size_t a2) {
    mach_port_t port = mach_task_self();
    vm_address_t addr = (vm_address_t)a0;
    vm_size_t sz = (vm_size_t)a2;
    kern_return_t kr = vm_protect(port, addr, sz, FALSE, VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
    if (kr == KERN_SUCCESS) kr = vm_write(port, addr, (vm_offset_t)a1, (mach_msg_type_number_t)sz);
    (void)kr;
}

vector<void*> JRMemoryEngine::getAllResults() {
    return {};
}

vector<void*> JRMemoryEngine::getResults(int a0) {
    return {};
}

