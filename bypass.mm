#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <UIKit/UIKit.h>
#include <mach-o/dyld.h>
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>
#include <errno.h>
#include <sys/stat.h>
#include <dirent.h>
#include <stdbool.h>
#include <unistd.h>
#include <dispatch/dispatch.h>
#include <stdint.h>
#include <stdlib.h>

struct rebind { const char *name; void *replacement; void **replaced; };
extern "C" void fishhook_apply(struct rebind *r, int n);

// ─── feature flags (exported for cheat dylib) ───────────────────
extern "C" {
bool _aimsilent = false;
bool _aimsilent2 = false;
bool _aimsilentnew = false;
bool _hitaimsilent = false;
bool _fastReload = false;
bool _fastRunSpeed = false;
bool _fastRunWithWeapon = false;
bool _fastparachute = false;
bool _enableBlood = true;
bool _IgnoreBots = true;
bool _IgnoreKnocked = true;
bool _OnlyVisibleEnemies = false;
int  _g_AimSilentTargetMode = 0;
}

// ─── module lookup ──────────────────────────────────────────────
static uintptr_t find_module_by_path(const char *path) {
    uint32_t n = _dyld_image_count();
    for (uint32_t i = 0; i < n; i++) {
        const char *name = _dyld_get_image_name(i);
        if (name && strstr(name, path))
            return (uintptr_t)_dyld_get_image_header(i);
    }
    return 0;
}

// ─── vesper folder redirect ─────────────────────────────────────
static inline bool is_ufw_path(const char *p) {
    if (!p) return false;
    return strstr(p, "UnityFramework.framework/UnityFramework") && !strstr(p, "vesper/");
}
static inline bool is_suspicious(const char *p) {
    if (!p) return false;
    return strstr(p, "vesper") || strstr(p, "bypass") ||
           strstr(p, "FreeFireCheat") || strstr(p, ".bypass.tmp");
}

static char *redirect_to_clean(const char *path) {
    static char buf[2048];
    NSString *s = [NSString stringWithUTF8String:path];
    if (!s) return NULL;
    NSString *bundle = [[NSBundle mainBundle] bundlePath];
    if (!bundle) return NULL;
    NSString *cleanPrefix = [bundle stringByAppendingPathComponent:@"vesper/FreeFire.app"];
    NSString *clean = [s stringByReplacingOccurrencesOfString:bundle withString:cleanPrefix];
    if ([clean length] >= sizeof(buf)) return NULL;
    strncpy(buf, [clean UTF8String], sizeof(buf) - 1);
    buf[sizeof(buf) - 1] = 0;
    return buf;
}

static FILE *(*orig_fopen)(const char *, const char *) = NULL;
FILE *hooked_fopen(const char *path, const char *mode) {
    if (!orig_fopen) orig_fopen = (FILE*(*)(const char*,const char*))dlsym(RTLD_DEFAULT, "fopen");
    if (is_ufw_path(path)) {
        char *clean = redirect_to_clean(path);
        if (clean) {
            FILE *f = orig_fopen ? orig_fopen(clean, mode) : NULL;
            if (f) return f;
        }
    }
    if (is_suspicious(path)) return NULL;
    return orig_fopen ? orig_fopen(path, mode) : NULL;
}

static int (*orig_stat)(const char *, struct stat *) = NULL;
int hooked_stat(const char *path, struct stat *st) {
    if (!orig_stat) orig_stat = (int(*)(const char*,struct stat*))dlsym(RTLD_DEFAULT, "stat");
    if (is_ufw_path(path)) {
        char *clean = redirect_to_clean(path);
        if (clean) return orig_stat ? orig_stat(clean, st) : -1;
    }
    if (is_suspicious(path)) { errno = ENOENT; return -1; }
    return orig_stat ? orig_stat(path, st) : -1;
}

static void *(*orig_dlsym)(void *, const char *) = NULL;
void *hooked_dlsym(void *handle, const char *symbol) {
    if (symbol && (strstr(symbol, "bypass") || strstr(symbol, "StaticInline"))) return NULL;
    if (!orig_dlsym) orig_dlsym = (void*(*)(void*,const char*))dlsym(RTLD_NEXT, "dlsym");
    return orig_dlsym ? orig_dlsym(handle, symbol) : NULL;
}

static DIR *(*orig_opendir)(const char *) = NULL;
DIR *hook_original_opendir(const char *path) {
    if (is_suspicious(path)) return NULL;
    if (!orig_opendir) orig_opendir = (DIR*(*)(const char*))dlsym(RTLD_DEFAULT, "opendir");
    return orig_opendir ? orig_opendir(path) : NULL;
}
static struct dirent *(*orig_readdir)(DIR *) = NULL;
struct dirent *hook_original_readdir(DIR *d) {
    if (!orig_readdir) orig_readdir = (struct dirent*(*)(DIR*))dlsym(RTLD_DEFAULT, "readdir");
    return orig_readdir ? orig_readdir(d) : NULL;
}
static int (*orig_closedir)(DIR *) = NULL;
int hook_original_closedir(DIR *d) {
    if (!orig_closedir) orig_closedir = (int(*)(DIR*))dlsym(RTLD_DEFAULT, "closedir");
    return orig_closedir ? orig_closedir(d) : 0;
}

// ─── ObjC swizzles ──────────────────────────────────────────────
static BOOL (*orig_fileExists)(id, SEL, NSString *) = NULL;
static BOOL swz_fileExistsAtPath(id self, SEL _cmd, NSString *path) {
    if (path && is_ufw_path([path UTF8String])) {
        char *clean = redirect_to_clean([path UTF8String]);
        if (clean) return orig_fileExists ? orig_fileExists(self, _cmd, [NSString stringWithUTF8String:clean]) : YES;
    }
    if (path && is_suspicious([path UTF8String])) return NO;
    return orig_fileExists ? orig_fileExists(self, _cmd, path) : NO;
}

static NSData *(*orig_dataWithContents)(id, SEL, NSString *) = NULL;
static NSData *swz_dataWithContents(id self, SEL _cmd, NSString *path) {
    if (path && is_ufw_path([path UTF8String])) {
        char *clean = redirect_to_clean([path UTF8String]);
        if (clean) return orig_dataWithContents ? orig_dataWithContents(self, _cmd, [NSString stringWithUTF8String:clean]) : nil;
    }
    if (path && is_suspicious([path UTF8String])) return nil;
    return orig_dataWithContents ? orig_dataWithContents(self, _cmd, path) : nil;
}

static NSString *swz_systemVersion(id self, SEL _cmd) { (void)self; (void)_cmd; return @"17.0"; }
static NSString *swz_osVersionString(id self, SEL _cmd) { (void)self; (void)_cmd; return @"Version 17.0 (Build 21A329)"; }

// ─── exported stubs matching report shape ───────────────────────
extern "C" {
bool hooked_check(void)      { return true; }
bool hooked_sigcheck1(void)  { return true; }
bool hooked_sigcheck2(void)  { return true; }
bool hooked_sigcheck3(void)  { return true; }
bool original_check(void)    { return true; }
int  original_bancheck(void) { return 0; }
bool original_sigcheck1(void){ return true; }
bool original_sigcheck2(void){ return true; }
bool original_sigcheck3(void){ return true; }
}

static void install_swizzles(void) {
    Class fm = [NSFileManager class];
    if (fm) {
        Method m = class_getInstanceMethod(fm, @selector(fileExistsAtPath:));
        if (m) {
            orig_fileExists = (BOOL(*)(id,SEL,NSString*))method_getImplementation(m);
            method_setImplementation(m, (IMP)swz_fileExistsAtPath);
        }
    }
    Class nsd = [NSData class];
    if (nsd) {
        Method m = class_getClassMethod(nsd, @selector(dataWithContentsOfFile:));
        if (m) {
            orig_dataWithContents = (NSData*(*)(id,SEL,NSString*))method_getImplementation(m);
            method_setImplementation(m, (IMP)swz_dataWithContents);
        }
    }
    Class pi = [NSProcessInfo class];
    if (pi) {
        Method m1 = class_getInstanceMethod(pi, @selector(systemVersion));
        if (m1) method_setImplementation(m1, (IMP)swz_systemVersion);
        Method m2 = class_getInstanceMethod(pi, @selector(operatingSystemVersionString));
        if (m2) method_setImplementation(m2, (IMP)swz_osVersionString);
    }
}

extern "C" void integrity_install(void) {
    struct rebind list[] = {
        { "fopen",    (void *)hooked_fopen,           (void **)&orig_fopen   },
        { "stat",     (void *)hooked_stat,            (void **)&orig_stat    },
        { "dlsym",    (void *)hooked_dlsym,           (void **)&orig_dlsym   },
        { "opendir",  (void *)hook_original_opendir,  (void **)&orig_opendir },
        { "readdir",  (void *)hook_original_readdir,  (void **)&orig_readdir },
        { "closedir", (void *)hook_original_closedir, (void **)&orig_closedir},
    };
    fishhook_apply(list, sizeof(list) / sizeof(list[0]));
    install_swizzles();
    NSLog(@"[vesper] integrity installed (vesper folder redirect)");
}

__attribute__((constructor))
static void vesper_ctor(void) {
    NSLog(@"[vesper] ctor");
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        int tries = 0;
        while (!find_module_by_path("UnityFramework") && tries < 600) {
            usleep(100 * 1000);
            tries++;
        }
        if (!find_module_by_path("UnityFramework")) {
            NSLog(@"[vesper] UnityFramework never loaded");
            return;
        }
        NSLog(@"[vesper] UnityFramework ready (tries=%d)", tries);
        integrity_install();
    });
}