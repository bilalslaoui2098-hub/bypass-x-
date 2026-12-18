#include "JRMemory.framework/Headers/MemScan.h"
#include <vector>
#include <mach/mach.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

// Exact signatures from MemScan.h:
//   void JRScanMemory(AddrRange range, void* target, size_t len);
//   void JRNearBySearch(int range, void* target, size_t len);
//   void* JRReadMemory(unsigned long long address, size_t len);
//   void JRWriteMemory(unsigned long long address, void* target, size_t len);
//   vector<void*> getAllResults();
//   vector<void*> getResults(int count);

void JRMemoryEngine::JRScanMemory(AddrRange range, void* target, size_t len) {
    (void)range; (void)target; (void)len;
}

void JRMemoryEngine::JRNearBySearch(int range, void* target, size_t len) {
    (void)range; (void)target; (void)len;
}

void* JRMemoryEngine::JRReadMemory(unsigned long long address, size_t len) {
    if (!address || !len) return nullptr;
    void *buf = malloc(len);
    if (!buf) return nullptr;
    vm_size_t out_sz = 0;
    kern_return_t kr = vm_read_overwrite(mach_task_self(),
                                         (vm_address_t)address,
                                         (vm_size_t)len,
                                         (vm_address_t)buf,
                                         &out_sz);
    if (kr != KERN_SUCCESS || out_sz != (vm_size_t)len) {
        free(buf);
        return nullptr;
    }
    return buf;
}

void JRMemoryEngine::JRWriteMemory(unsigned long long address, void* target, size_t len) {
    if (!address || !target || !len) return;
    mach_port_t port = mach_task_self();
    kern_return_t kr = vm_protect(port, (vm_address_t)address, (vm_size_t)len,
                                  FALSE, VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
    if (kr == KERN_SUCCESS) {
        vm_write(port, (vm_address_t)address, (vm_offset_t)target, (mach_msg_type_number_t)len);
    }
}

vector<void*> JRMemoryEngine::getAllResults() {
    return {};
}

vector<void*> JRMemoryEngine::getResults(int count) {
    (void)count;
    return {};
}