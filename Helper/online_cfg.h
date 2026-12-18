#pragma once
#include <stdint.h>
#include <stdbool.h>
#include "Mem.h"

#ifdef __cplusplus
extern "C" {
#endif
uint64_t online_cfg_get(const char *name);
bool     online_cfg_init(void);
#ifdef __cplusplus
}
#endif

static inline uint64_t getOffsetByName(const char *name, uint64_t fallback_rva) {
    uint64_t r = online_cfg_get(name);
    return getRealOffset(r ? r : fallback_rva);
}