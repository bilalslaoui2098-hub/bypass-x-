#include <stdint.h>
#include <stddef.h>
#include <string.h>

// Increased buffer size from 512 to 4096 bytes
#define SIGSCAN_MAX_PATTERN_SIZE 4096

static inline int hexval(char c) {
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}

// Pattern scan with configurable base/size and larger pattern buffer
uintptr_t sigscan(const void *base, size_t size, const char *pattern) {
    if (!base || !pattern) return 0;

    uint8_t bytes[SIGSCAN_MAX_PATTERN_SIZE];
    char mask[SIGSCAN_MAX_PATTERN_SIZE];
    int n = 0;

    const char *p = pattern;
    while (*p && n < SIGSCAN_MAX_PATTERN_SIZE) {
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

// Multi-pattern scan - find any of several patterns
uintptr_t sigscan_multi(const void *base, size_t size, const char **patterns, int count) {
    if (!base || !patterns || count <= 0) return 0;

    for (int p = 0; p < count; p++) {
        uintptr_t result = sigscan(base, size, patterns[p]);
        if (result != 0) return result;
    }
    return 0;
}

// Scan with wildcards - ? matches any byte, ! negates (must NOT match)
uintptr_t sigscan_wildcard(const void *base, size_t size, const char *pattern) {
    if (!base || !pattern) return 0;

    uint8_t bytes[SIGSCAN_MAX_PATTERN_SIZE];
    char mask[SIGSCAN_MAX_PATTERN_SIZE]; // 'x' = exact, '?' = any, '!' = must not match
    int n = 0;

    const char *p = pattern;
    while (*p && n < SIGSCAN_MAX_PATTERN_SIZE) {
        while (*p == ' ') p++;
        if (!*p) break;
        if (*p == '?') {
            mask[n] = '?'; n++;
            p++;
            if (*p == '?') p++;
            continue;
        }
        if (*p == '!') {
            mask[n] = '!'; n++;
            p++;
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
            if (mask[j] == '!' && data[i + j] == bytes[j]) { ok = 0; break; }
        }
        if (ok) return (uintptr_t)(data + i);
    }
    return 0;
}