#include <stdint.h>
#include <stddef.h>
#include <string.h>

static inline int hexval(char c) {
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}

uintptr_t sigscan(const void *base, size_t size, const char *pattern) {
    if (!base || !pattern) return 0;
    uint8_t bytes[512];
    char mask[512];
    int n = 0;

    const char *p = pattern;
    while (*p && n < 512) {
        while (*p == ' ') p++;
        if (!*p) break;
        if (*p == '?') {
            bytes[n] = 0; mask[n] = '?'; n++;
            p++;
            if (*p == '?') p++;
            continue;
        }
        int hi = hexval(*p); if (hi < 0) { p++; continue; }
        int lo = hexval(*(p + 1)); if (lo < 0) { p++; continue; }
        bytes[n] = (uint8_t)((hi << 4) | lo);
        mask[n] = 'x';
        n++;
        p += 2;
    }
    if (n == 0) return 0;

    const uint8_t *data = (const uint8_t *)base;
    for (size_t i = 0; i + (size_t)n <= size; i++) {
        int ok = 1;
        for (int j = 0; j < n; j++) {
            if (mask[j] == 'x' && data[i + j] != bytes[j]) { ok = 0; break; }
        }
        if (ok) return (uintptr_t)(data + i);
    }
    return 0;
}