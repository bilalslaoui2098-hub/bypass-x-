#ifndef Obfuscate_h
#define Obfuscate_h

#include <stdint.h>
#include <stdlib.h>
#include <time.h>

/* Runtime-generated XOR key - initialized once at program start */
static uint8_t obf_key = 0;

/* Initialize obfuscation key from system entropy at runtime */
static inline void obfuscate_init(void) {
    // Use time + random bytes to generate key
    obf_key = (uint8_t)(rand() ^ ((time(NULL) & 0xFF) << 4));
    // Mix in getpid for additional entropy
    obf_key ^= (uint8_t)(getpid() & 0xFF);
}

/* Compile-time XOR string - uses compile-time key (original behavior) */
#define ENCRYPT(str) (XorStr<sizeof(str), 0x55>(str).decrypt())

/* Parse an obfuscated hex offset string into a number */
#define ENCRYPTOFFSET(Str) strtoull(ENCRYPT(Str), NULL, 0)
#define oxo(Str) ENCRYPTOFFSET(Str)

/* XOR string class with compile-time key */
template <size_t N, uint8_t KEY>
struct XorStr {
    char data[N];

    constexpr XorStr(const char (&str)[N]) : data{} {
        for (size_t i = 0; i < N; ++i) {
            data[i] = str[i] ^ (KEY + i);
        }
    }

    const char* decrypt(void) {
        for (size_t i = 0; i < N; ++i) {
            data[i] = data[i] ^ (KEY + i);
        }
        return data;
    }
};

/* Runtime-obfuscated string - uses runtime-generated key */
#define RUNTIME_ENCRYPT(str) ({ \
    static char _decrypted[256]; \
    static bool _init = false; \
    if (!_init) { \
        obfuscate_init(); \
        size_t _l = sizeof(str) - 1; \
        if (_l > 255) _l = 255; \
        for (size_t i = 0; i < _l; i++) \
            _decrypted[i] = str[i] ^ obf_key ^ (obf_key + (uint8_t)i); \
        _decrypted[_l] = '\0'; \
        _init = true; \
    } \
    _decrypted; \
})

/* Obfuscated constant string access with runtime key */
#define OBFUSCATED(str) RUNTIME_ENCRYPT(str)

/* Initialize obfuscation - call once at program startup */
#define OBFUSCATE_INIT obfuscate_init()

#endif /* Obfuscate_h */
