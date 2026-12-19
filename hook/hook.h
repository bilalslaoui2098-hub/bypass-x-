#ifndef hook_h
#define hook_h

#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>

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

// Path redirection helpers (defined in hook.c)
extern bool redirect_to_clean_c(const char *path, char *out, size_t outlen);
extern bool is_suspicious(const char *p);
extern bool is_ufw_path(const char *p);
extern bool is_game_bundle_path(const char *p);

#endif /* hook_h */