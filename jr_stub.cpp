// jr_stub.cpp — local implementations of JRMemoryEngine symbols
// fixes dyld "symbol not found in flat namespace __ZN14JRMemoryEngine13JRWriteMemoryEyPvm"
#include <mach/mach.h>
#include <mach/mach_vm.h>
#include <stdint.h>
#include <string.h>
#include <stdlib.h>

class JRMemoryEngine {
public:
    static bool JRWriteMemory(unsigned long long address, void *buffer, unsigned long size);
    static bool JRReadMemory(unsigned long long address, void *buffer, unsigned long size);
};

static bool do_write(unsigned long long address, void *buffer, unsigned long size) {
    if (!address || !buffer || !size) return false;
    mach_port_t port = mach_task_self();
    kern_return_t kr = vm_protect(port,
                                  (mach_vm_address_t)address,
                                  (mach_vm_size_t)size,
                                  FALSE,
                                  VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
    if (kr != KERN_SUCCESS) return false;
    kr = vm_write(port,
                  (mach_vm_address_t)address,
                  (vm_offset_t)buffer,
                  (mach_msg_type_number_t)size);
    return kr == KERN_SUCCESS;
}

static bool do_read(unsigned long long address, void *buffer, unsigned long size) {
    if (!address || !buffer || !size) return false;
    mach_port_t port = mach_task_self();
    vm_size_t out_size = 0;
    kern_return_t kr = vm_read_overwrite(port,
                                         (mach_vm_address_t)address,
                                         (mach_vm_size_t)size,
                                         (mach_vm_address_t)buffer,
                                         &out_size);
    return kr == KERN_SUCCESS && out_size == size;
}

bool JRMemoryEngine::JRWriteMemory(unsigned long long address, void *buffer, unsigned long size) {
    return do_write(address, buffer, size);
}

bool JRMemoryEngine::JRReadMemory(unsigned long long address, void *buffer, unsigned long size) {
    return do_read(address, buffer, size);
}