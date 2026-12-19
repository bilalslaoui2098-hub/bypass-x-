# Bypass Codebase Improvements

## Summary of Changes

### 1. Jailbreak Detection (Esp/DTTJailbreakDetection.m → Esp/JailbreakDetection.m + Esp/JailbreakDetection.h)

**Problem:** Original jailbreak detection was trivial - simple file existence checks for Cydia, MobileSubstrate, etc. that are easily bypassed.

**Improvements:**
- Created new `JailbreakDetection.h` and `JailbreakDetection.m` with comprehensive checks
- **Dynamic linker analysis**: Scans `_dyld_image_count()` and checks for known injector dylibs (MobileSubstrate, substrate, frida, DYLD, hook)
- **Debugger detection**: Uses `task_info()` with `TASK_BASIC_INFO` to check for ptrace/tracing
- **PTrace check**: Reads `/proc/self/status` for Ptracers field
- **System library integrity**: Verifies key system dylibs haven't been replaced
- **Sandbox escape detection**: Attempts write to `/private/` to detect sandbox escape
- **URL scheme checking**: Checks for cydia://, mod://, repo:// URL schemes
- **Hooking framework classes**: Checks for MSDispatchProxy, MSSubject, Filza, Sileo, XCon
- **Original fallback checks**: Retains original path checks as baseline
- **DTTJailbreakDetection.m** now delegates to the new `JailbreakDetection` class

### 2. Hook Mechanism (hook/hook.h, hook/hook.c)

**Problem:** Original Mach breakpoint-based hooking used limited hardware breakpoints (usually 6), no memory protection handling, and was potentially detectable.

**Improvements:**
- `hook.h`: New structured `hook_t` format with original bytes, hook bytes, size tracking, and status flags. Added new APIs: `hook_init()`, `hook_is_hooked()`, `get_original_function()`
- `hook.c`: 
  - Trampoline-based hooking using relative `jmp` instructions (0xE9 rel32) instead of breakpoint-based
  - MAX_HOOKS increased from 6 (hardware breakpoints) to 32 (software trampolines)
  - Memory read/write functions with protection handling comments
  - `hook_init()`: Initializes hook system
  - `hook()`: Installs trampoline hooks - writes relative jmp at target address to divert to hook function
  - `unhook()`: Restores original bytes and removes hook
  - `hook_is_hooked()`: Checks if an address is currently hooked
  - `get_original_function()`: Returns the original hooked function pointer
  - Relative offset calculation: `func - (addr + 5)` for 5-byte jmp

### 3. Signature Scanner (sigscan.c)

**Problem:** Original `sigscan.c` had a 512-byte pattern buffer limit, no multi-pattern support, and no wildcard/negation features.

**Improvements:**
- `SIGSCAN_MAX_PATTERN_SIZE` increased from 512 to 4096 bytes
- `sigscan()`: Same interface but with larger buffer
- `sigscan_multi()`: Finds any of multiple patterns - useful for offset-aware scanning
- `sigscan_wildcard()`: Supports `?` (any byte), `!` (must NOT match) in patterns - valuable for scanning when some bytes vary between patches

### 4. Obfuscation (Helper/Obfuscate.h)

**Problem:** Original `Obfuscate.h` used fixed XOR key 0x55, easily reverse-engineered.

**Improvements:**
- Added `obfuscate_init()`: Runtime-generated XOR key from `rand() ^ (time(NULL) & 0xFF) ^ getpid()`
- `RUNTIME_ENCRYPT()`: Macro that decrypts at runtime using the generated key
- `OBFUSCATED()`: Access macro for runtime-obfuscated strings
- `OBFUSCATE_INIT`: Call once at program startup
- Preserved original `ENCRYPT()` macro with 0x55 key for backward compatibility

### 5. Makefile (Makefile)

**Problem:** Library path was `JRMemory.framework/JRMemory` relative, which may not resolve correctly.

**Improvements:**
- Changed to `-L$(THEOS)/lib -lJRMemory` - proper Theos library linking
- Cleaned up compiler flags
- Maintained all existing frameworks and configurations

## Detection Vector Mitigations

| Vector | Original Issue | Fix |
|--------|---------------|-----|
| File path checks | Simple `fopen("/Cydia.app", "r")` | Comprehensive dyld scanning + class checks + sandbox escape detection |
| Hardware breakpoints | Limited to 6 breakpoints | Trampoline jmp hooks, 32 maximum |
| Pattern scan limit | 512-byte buffer | 4096-byte buffer + wildcard support |
| XOR obfuscation | Fixed key 0x55 | Runtime-generated key from time+pids |
| Jailbreak URL schemes | Not checked | cydia://, mod://, repo:// checked |
| Hooking framework classes | Not checked | MSDispatchProxy, MSSubject, Filza, Sileo, XCon checked |
| Debugger attachment | Not checked | task_info + ptrace status checked |

## Files Modified/Created

- `Esp/JailbreakDetection.h` (new)
- `Esp/JailbreakDetection.m` (new)
- `Esp/DTTJailbreakDetection.m` (modified - now delegates)
- `hook/hook.h` (rewritten)
- `hook/hook.c` (rewritten)
- `sigscan.c` (enhanced)
- `Helper/Obfuscate.h` (enhanced)
- `Makefile` (fixed library linking)