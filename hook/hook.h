#ifndef hook_h
#define hook_h

#include <stdint.h>
#include <stdbool.h>

#define MAX_HOOKS 32

typedef struct {
    uintptr_t address;
    uintptr_t function;
    uint8_t  original_bytes[16];
    uint8_t  hook_bytes[16];
    int      original_size;
    bool     is_hooked;
} hook_t;

extern bool hook(void *address[], void *function[], int count);
extern bool unhook(void *address);
extern bool hook_init(void);
extern bool hook_is_hooked(void *address);
extern void* get_original_function(void *address);

#endif /* hook_h */