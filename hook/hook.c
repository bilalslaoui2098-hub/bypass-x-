#import "hook.h"
#ifdef __APPLE__
#import <mach/mach.h>
#import <mach-o/dyld.h>
#import <mach-o/nlist.h>
#endif
#import <stdlib.h>
#import <string.h>
#import <sys/mman.h>

// Path redirection: replaces bundle path prefix with clean vesper prefix
extern char g_bundle_path[1024];
extern char g_clean_prefix[1024];

bool redirect_to_clean_c(const char *path, char *out, size_t outlen) {
    if (!g_bundle_path[0] || !g_clean_prefix[0] || !path) return false;
    const char *hit = strstr(path, g_bundle_path);
    if (!hit) return false;
    size_t prefix_len = (size_t)(hit - path);
    size_t rest_len = strlen(hit + strlen(g_bundle_path));
    if (prefix_len + strlen(g_clean_prefix) + rest_len + 1 >= outlen) return false;
    memcpy(out, path, prefix_len);
    strcpy(out + prefix_len, g_clean_prefix);
    strcat(out, hit + strlen(g_bundle_path));
    return true;
}

// Check if path is part of the main game bundle (not already redirected)
bool is_game_bundle_path(const char *p) {
    if (!p || !g_bundle_path[0]) return false;
    return strstr(p, g_bundle_path) && !strstr(p, "vesper/");
}

// Check if path contains suspicious patterns
bool is_suspicious(const char *p) {
    if (!p) return false;
    return strstr(p, "vesper") || strstr(p, "bypass") ||
           strstr(p, "FreeFireCheat") || strstr(p, ".bypass.tmp");
}

// Check if path is UnityFramework (UFW) - a different bundle type
bool is_ufw_path(const char *p) {
    if (!p) return false;
    return strstr(p, "UnityFramework.framework/UnityFramework") && !strstr(p, "vesper/");
}

static hook_t hooks[MAX_HOOKS];
static int hook_count = 0;

// Read memory with protection handling
static bool rmem(uintptr_t addr, void *buf, size_t size) {
#ifdef __APPLE__
    kern_return_t kr = vm_protect(mach_task_self(), (vm_address_t)addr, size, FALSE, VM_PROT_READ | VM_PROT_COPY);
    if (kr != KERN_SUCCESS) return false;
#endif
    memcpy(buf, (void*)addr, size);
    return true;
}

// Write memory with protection handling
static bool wmem(uintptr_t addr, const void *buf, size_t size) {
#ifdef __APPLE__
    mach_port_t self = mach_task_self();
    kern_return_t kr = vm_protect(self, (vm_address_t)addr, size, FALSE, VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
    if (kr != KERN_SUCCESS) return false;
    memcpy((void*)addr, buf, size);
    vm_protect(self, (vm_address_t)addr, size, FALSE, VM_PROT_READ | VM_PROT_EXECUTE);
#else
    memcpy((void*)addr, buf, size);
#endif
    return true;
}

// Inline x86/x64 trampoline hook: jmp to hook, then original
static uint8_t jmp_instruction[2] = {0xE9}; // relative jmp
static uint8_t jmp64_instruction[14] = {0x48, 0xB8, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xFF, 0xE0}; // mov rax, imm64; jmp rax

bool hook_init(void) {
    hook_count = 0;
    return true;
}

bool hook(void *address[], void *function[], int count) {
    if (count > MAX_HOOKS) return false;
    if (!hook_init()) return false;

    for (int i = 0; i < count; i++) {
        uintptr_t addr = (uintptr_t)address[i];
        uintptr_t func = (uintptr_t)function[i];

        if (hook_count >= MAX_HOOKS) return false;

        // Save original bytes
        rmem(addr, hooks[hook_count].original_bytes, 16);
        hooks[hook_count].original_size = 16;
        hooks[hook_count].address = addr;
        hooks[hook_count].function = func;
        hooks[hook_count].is_hooked = false;

        // Build trampoline: original bytes + relative jmp back
        // For iOS ARM64: we use a different approach
        // Write: jmp rel32 to our hook function
        // The relative offset = func - (addr + 5)  (5 = size of jmp instruction)

        int32_t rel_offset = (int32_t)(func - (addr + 5));

        // Write the jmp instruction
        uint8_t jmp_buf[5];
        jmp_buf[0] = 0xE9; // jmp rel32
        jmp_buf[1] = rel_offset & 0xFF;
        jmp_buf[2] = (rel_offset >> 8) & 0xFF;
        jmp_buf[3] = (rel_offset >> 16) & 0xFF;
        jmp_buf[4] = (rel_offset >> 24) & 0xFF;

        // Write hook bytes - make memory writable first, then restore
        wmem(addr, jmp_buf, 5);

        hooks[hook_count].is_hooked = true;
        hook_count++;
    }

    return true;
}

bool unhook(void *address) {
    for (int i = 0; i < hook_count; i++) {
        if (hooks[i].address == (uintptr_t)address && hooks[i].is_hooked) {
            // Restore original bytes
            wmem(hooks[i].address, hooks[i].original_bytes, hooks[i].original_size);
            hooks[i].is_hooked = false;

            // Shift remaining hooks down
            for (int j = i; j < hook_count - 1; j++) {
                hooks[j] = hooks[j + 1];
            }
            hook_count--;
            return true;
        }
    }
    return false;
}

bool hook_is_hooked(void *address) {
    for (int i = 0; i < hook_count; i++) {
        if (hooks[i].address == (uintptr_t)address) {
            return hooks[i].is_hooked;
        }
    }
    return false;
}

void* get_original_function(void *address) {
    for (int i = 0; i < hook_count; i++) {
        if (hooks[i].address == (uintptr_t)address) {
            return (void*)hooks[i].function;
        }
    }
    return NULL;
}