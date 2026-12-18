#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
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
#import "M3SBInAppGate.h"
#import "M3SBV3TweakBridge.h"
extern "C" bool online_cfg_init(void);

struct rebind { const char *name; void *replacement; void **replaced; };
extern "C" void fishhook_apply(struct rebind *r, int n);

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

static char g_bundle_path[1024] = {0};
static char g_clean_prefix[1024] = {0};

static void cache_paths(void) {
    NSString *b = [[NSBundle mainBundle] bundlePath];
    if (!b) return;
    strncpy(g_bundle_path, [b UTF8String], sizeof(g_bundle_path) - 1);
    NSString *c = [b stringByAppendingPathComponent:@"vesper/FreeFire.app"];
    strncpy(g_clean_prefix, [c UTF8String], sizeof(g_clean_prefix) - 1);
    NSLog(@"[vesper] bundle=%s clean=%s", g_bundle_path, g_clean_prefix);
}

static uintptr_t find_module_by_path(const char *path) {
    uint32_t n = _dyld_image_count();
    for (uint32_t i = 0; i < n; i++) {
        const char *name = _dyld_get_image_name(i);
        if (name && strstr(name, path))
            return (uintptr_t)_dyld_get_image_header(i);
    }
    return 0;
}

static inline bool is_ufw_path(const char *p) {
    if (!p) return false;
    return strstr(p, "UnityFramework.framework/UnityFramework") && !strstr(p, "vesper/");
}
static inline bool is_suspicious(const char *p) {
    if (!p) return false;
    return strstr(p, "vesper") || strstr(p, "bypass") ||
           strstr(p, "FreeFireCheat") || strstr(p, ".bypass.tmp");
}

static bool redirect_to_clean_c(const char *path, char *out, size_t outlen) {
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

static FILE *(*orig_fopen)(const char *, const char *) = NULL;
FILE *hooked_fopen(const char *path, const char *mode) {
    if (!orig_fopen) return NULL;
    if (is_ufw_path(path)) {
        char clean[2048];
        if (redirect_to_clean_c(path, clean, sizeof(clean))) {
            FILE *f = orig_fopen(clean, mode);
            if (f) return f;
        }
    }
    if (is_suspicious(path)) return NULL;
    return orig_fopen(path, mode);
}

static int (*orig_stat)(const char *, struct stat *) = NULL;
int hooked_stat(const char *path, struct stat *st) {
    if (!orig_stat) { errno = ENOENT; return -1; }
    if (is_ufw_path(path)) {
        char clean[2048];
        if (redirect_to_clean_c(path, clean, sizeof(clean))) return orig_stat(clean, st);
    }
    if (is_suspicious(path)) { errno = ENOENT; return -1; }
    return orig_stat(path, st);
}

static DIR *(*orig_opendir)(const char *) = NULL;
DIR *hook_original_opendir(const char *path) {
    if (is_suspicious(path)) return NULL;
    if (!orig_opendir) return NULL;
    return orig_opendir(path);
}
static struct dirent *(*orig_readdir)(DIR *) = NULL;
struct dirent *hook_original_readdir(DIR *d) {
    if (!orig_readdir) return NULL;
    return orig_readdir(d);
}
static int (*orig_closedir)(DIR *) = NULL;
int hook_original_closedir(DIR *d) {
    if (!orig_closedir) return 0;
    return orig_closedir(d);
}

static BOOL (*orig_fileExists)(id, SEL, NSString *) = NULL;
static BOOL swz_fileExistsAtPath(id self, SEL _cmd, NSString *path) {
    if (!orig_fileExists) return NO;
    if (path) {
        const char *p = [path UTF8String];
        if (is_ufw_path(p)) {
            char clean[2048];
            if (redirect_to_clean_c(p, clean, sizeof(clean)))
                return orig_fileExists(self, _cmd, [NSString stringWithUTF8String:clean]);
        }
        if (is_suspicious(p)) return NO;
    }
    return orig_fileExists(self, _cmd, path);
}

static NSData *(*orig_dataWithContents)(id, SEL, NSString *) = NULL;
static NSData *swz_dataWithContents(id self, SEL _cmd, NSString *path) {
    if (!orig_dataWithContents) return nil;
    if (path) {
        const char *p = [path UTF8String];
        if (is_ufw_path(p)) {
            char clean[2048];
            if (redirect_to_clean_c(p, clean, sizeof(clean)))
                return orig_dataWithContents(self, _cmd, [NSString stringWithUTF8String:clean]);
        }
        if (is_suspicious(p)) return nil;
    }
    return orig_dataWithContents(self, _cmd, path);
}

static NSString *swz_systemVersion(id self, SEL _cmd) { (void)self; (void)_cmd; return @"17.0"; }
static NSString *swz_osVersionString(id self, SEL _cmd) { (void)self; (void)_cmd; return @"Version 17.0 (Build 21A329)"; }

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

// --
// DataDome evasion -- hide cheat artifacts from fingerprint
// --
#include <sys/sysctl.h>

static const char* (*orig_dyld_img_name)(uint32_t) = NULL;
static const char* hooked_dyld_img_name(uint32_t idx) {
    const char *n = orig_dyld_img_name ? orig_dyld_img_name(idx) : NULL;
    if (n && (strstr(n, "vesper") || strstr(n, "FreeFireCheat") || strstr(n, "bypass")))
        return "/usr/lib/libobjc.A.dylib";
    return n;
}

static int (*orig_sysctl)(int*, u_int, void*, size_t*, void*, size_t) = NULL;
static int hooked_sysctl(int *name, u_int namelen, void *oldp, size_t *oldlenp, void *newp, size_t newlen) {
    if (!orig_sysctl) return -1;
    int rv = orig_sysctl(name, namelen, oldp, oldlenp, newp, newlen);
    if (rv == 0 && name && namelen == 4 &&
        name[0] == CTL_KERN && name[1] == KERN_PROC && name[2] == KERN_PROC_PID) {
        struct kinfo_proc *kp = (struct kinfo_proc *)oldp;
        if (kp && oldlenp && *oldlenp >= sizeof(struct kinfo_proc))
            kp->kp_proc.p_flag &= ~P_TRACED;
    }
    return rv;
}

// iOS SDK omits <sys/ptrace.h> -- declare ptrace + PT_DENY_ATTACH manually.
// ptrace itself is in libsystem and callable at runtime.
#if defined(__APPLE__)
#include <sys/types.h>
#endif
#ifndef PT_DENY_ATTACH
#define PT_DENY_ATTACH 31
#endif
extern int ptrace(int request, pid_t pid, caddr_t addr, int data);
static int (*orig_ptrace)(int, pid_t, caddr_t, int) = NULL;
static int hooked_ptrace(int req, pid_t pid, caddr_t addr, int data) {
    if (req == PT_DENY_ATTACH) return 0;
    if (!orig_ptrace) return -1;
    return orig_ptrace(req, pid, addr, data);
}

static BOOL (*orig_fileExists2)(id, SEL, NSString *, BOOL *) = NULL;
static BOOL swz_fileExists2(id self, SEL _cmd, NSString *path, BOOL *isDir) {
    if (path && is_suspicious([path UTF8String])) return NO;
    return orig_fileExists2 ? orig_fileExists2(self, _cmd, path, isDir) : NO;
}

static NSDictionary *(*orig_attrsAtPath)(id, SEL, NSString *, NSError **) = NULL;
static NSDictionary *swz_attrsAtPath(id self, SEL _cmd, NSString *path, NSError **err) {
    if (path && is_suspicious([path UTF8String])) {
        if (err) *err = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFileNoSuchFileError userInfo:nil];
        return nil;
    }
    return orig_attrsAtPath ? orig_attrsAtPath(self, _cmd, path, err) : nil;
}

static NSArray *(*orig_subpathsOfDir)(id, SEL, NSString *, NSError **) = NULL;
static NSArray *swz_subpathsOfDir(id self, SEL _cmd, NSString *path, NSError **err) {
    NSArray *a = orig_subpathsOfDir ? orig_subpathsOfDir(self, _cmd, path, err) : nil;
    if (!a) return a;
    NSMutableArray *out = [NSMutableArray arrayWithCapacity:a.count];
    for (NSString *n in a) { if (is_suspicious([n UTF8String])) continue; [out addObject:n]; }
    return out;
}

static NSData *(*orig_dataWithContentsOpts)(id, SEL, NSString *, NSDataReadingOptions, NSError **) = NULL;
static NSData *swz_dataWithContentsOpts(id self, SEL _cmd, NSString *path, NSDataReadingOptions opts, NSError **err) {
    if (path && is_suspicious([path UTF8String])) {
        if (err) *err = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFileReadNoSuchFileError userInfo:nil];
        return nil;
    }
    return orig_dataWithContentsOpts ? orig_dataWithContentsOpts(self, _cmd, path, opts, err) : nil;
}

static NSString *(*orig_bundlePathForRes)(id, SEL, NSString *, NSString *) = NULL;
static NSString *swz_bundlePathForRes(id self, SEL _cmd, NSString *name, NSString *ext) {
    NSString *r = orig_bundlePathForRes ? orig_bundlePathForRes(self, _cmd, name, ext) : nil;
    if (r && is_suspicious([r UTF8String])) return nil;
    return r;
}

static NSURL *(*orig_bundleURLForRes)(id, SEL, NSString *, NSString *) = NULL;
static NSURL *swz_bundleURLForRes(id self, SEL _cmd, NSString *name, NSString *ext) {
    NSURL *r = orig_bundleURLForRes ? orig_bundleURLForRes(self, _cmd, name, ext) : nil;
    if (r && is_suspicious([[r path] UTF8String])) return nil;
    return r;
}
// --
// --
// Layer 2 anti-detection
// --
#include <sys/mount.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <strings.h>

static char* (*orig_getenv)(const char*) = NULL;
static char* hooked_getenv(const char *name) {
    if (!name) return NULL;
    if (strncmp(name, "DYLD_", 5) == 0) return NULL;
    if (strcmp(name, "__MallocStackTrace") == 0) return NULL;
    if (strcmp(name, "NSUnbufferedIO") == 0) return NULL;
    if (strcmp(name, "LIBDISPATCH_COOPERATIVE_POOL_STRICT") == 0) return NULL;
    if (!orig_getenv) return NULL;
    return orig_getenv(name);
}

static int (*orig_setenv)(const char*, const char*, int) = NULL;
static int hooked_setenv(const char *name, const char *val, int overwrite) {
    (void)name; (void)val; (void)overwrite;
    return 0; // pretend success, don't touch env
}

static int (*orig_access)(const char*, int) = NULL;
static int hooked_access(const char *path, int mode) {
    if (is_suspicious(path)) return -1;
    if (!orig_access) return -1;
    return orig_access(path, mode);
}

static int (*orig_statfs)(const char*, struct statfs*) = NULL;
static int hooked_statfs(const char *path, struct statfs *buf) {
    if (!orig_statfs) return -1;
    int rv = orig_statfs(path, buf);
    if (rv == 0 && buf) {
        // strip MNT_ROOTFS flag for rootless jailbreak check
        buf->f_flags |= MNT_ROOTFS;
    }
    return rv;
}

static pid_t (*orig_fork)(void) = NULL;
static pid_t hooked_fork(void) {
    return -1;
}

static int (*orig_getifaddrs)(struct ifaddrs **) = NULL;
static int hooked_getifaddrs(struct ifaddrs **ifap) {
    if (!orig_getifaddrs) return -1;
    int rv = orig_getifaddrs(ifap);
    if (rv == 0 && ifap && *ifap) {
        // rename utun* interfaces to lo0 so VPN/tunnel checks miss them
        for (struct ifaddrs *cur = *ifap; cur; cur = cur->ifa_next) {
            if (cur->ifa_name && strncmp(cur->ifa_name, "utun", 4) == 0) {
                strncpy(cur->ifa_name, "lo0", IFNAMSIZ - 1);
                cur->ifa_name[IFNAMSIZ - 1] = 0;
            }
        }
    }
    return rv;
}

// UIApplication openURL: -- reject jailbreak URL schemes
static BOOL (*orig_openURL1)(id, SEL, NSURL *, NSDictionary *, id) = NULL;
static BOOL swz_openURL1(id self, SEL _cmd, NSURL *url, NSDictionary *opts, id completion) {
    if (url) {
        NSString *s = url.absoluteString.lowercaseString;
        if ([s hasPrefix:@"cydia:"] || [s hasPrefix:@"sileo:"] || [s hasPrefix:@"zbra:"] ||
            [s hasPrefix:@"filza:"] || [s hasPrefix:@"undecimus:"] || [s hasPrefix:@"activator:"]) {
            return NO;
        }
    }
    return orig_openURL1 ? orig_openURL1(self, _cmd, url, opts, completion) : NO;
}
static BOOL (*orig_openURL2)(id, SEL, NSURL *, id) = NULL;
static BOOL swz_openURL2(id self, SEL _cmd, NSURL *url, id completion) {
    if (url) {
        NSString *s = url.absoluteString.lowercaseString;
        if ([s hasPrefix:@"cydia:"] || [s hasPrefix:@"sileo:"] || [s hasPrefix:@"zbra:"] ||
            [s hasPrefix:@"filza:"] || [s hasPrefix:@"undecimus:"] || [s hasPrefix:@"activator:"]) {
            return NO;
        }
    }
    return orig_openURL2 ? orig_openURL2(self, _cmd, url, completion) : NO;
}

// DataDome SDK kill: +[NSObject(DataDome) ddm_applicationDidBecomeActive]
static void swz_ddm_noop(id self, SEL _cmd) {
    (void)self; (void)_cmd;
    // no-op -- DataDome foreground check never runs
}

// --
static int stack_has_vesper(void) { return 0; }
// ===================== LAYER 5 =====================
#include <dlfcn.h>
#include <sys/xattr.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <netdb.h>
#include <errno.h>
#include <objc/runtime.h>
#include <mach/mach.h>

#ifndef ENOATTR
#define ENOATTR 93
#endif

typedef const void *SecCodeRef5;
typedef const void *SecStaticCodeRef5;
typedef const void *SecRequirementRef5;
typedef uint32_t SecCSFlags5;
typedef int32_t OSStatus5;
#define errSecSuccess5 0

static int (*o5_lxstat)(const char *, struct stat *) = NULL;
static int h5_lxstat(const char *p, struct stat *b) {
    if (p && is_suspicious(p)) { errno = ENOENT; return -1; }
    return o5_lxstat ? o5_lxstat(p, b) : -1;
}
static int (*o5_faccessat)(int, const char *, int, int) = NULL;
static int h5_faccessat(int fd, const char *p, int m, int fl) {
    if (p && is_suspicious(p)) { errno = ENOENT; return -1; }
    return o5_faccessat ? o5_faccessat(fd, p, m, fl) : -1;
}
static ssize_t (*o5_readlink)(const char *, char *, size_t) = NULL;
static ssize_t h5_readlink(const char *p, char *buf, size_t sz) {
    if (p && (strstr(p, "/var/jb") || is_suspicious(p))) { errno = ENOENT; return -1; }
    return o5_readlink ? o5_readlink(p, buf, sz) : -1;
}
static ssize_t (*o5_getxattr)(const char *, const char *, void *, size_t, uint32_t, int) = NULL;
static ssize_t h5_getxattr(const char *p, const char *n, void *v, size_t sz, uint32_t pos, int opts) {
    if (p && is_suspicious(p)) { errno = ENOATTR; return -1; }
    return o5_getxattr ? o5_getxattr(p, n, v, sz, pos, opts) : -1;
}
static ssize_t (*o5_listxattr)(const char *, char *, size_t, int) = NULL;
static ssize_t h5_listxattr(const char *p, char *buf, size_t sz, int opts) {
    if (p && is_suspicious(p)) { errno = ENOATTR; return -1; }
    return o5_listxattr ? o5_listxattr(p, buf, sz, opts) : -1;
}

static int (*o5_objc_getClassList)(Class *, int) = NULL;
static int h5_objc_getClassList(Class *buf, int cnt) {
    int n = o5_objc_getClassList ? o5_objc_getClassList(buf, cnt) : 0;
    if (n <= 0 || !buf || cnt <= 0) return n;
    if (stack_has_vesper()) return n;
    int out = 0;
    for (int i = 0; i < n; i++) {
        Class c = buf[i];
        if (!c) continue;
        const char *img = o5_class_getImageName ? o5_class_getImageName(c) : NULL;
        if (img && (strstr(img, "vesper") || strstr(img, "shield"))) continue;
        if (out != i) buf[out] = c;
        out++;
    }
    return out;
}

static id (*o5_objc_getClass)(const char *) = NULL;
static id h5_objc_getClass(const char *name) {
    if (!name) return NULL;
    if (!stack_has_vesper()) {
        if (strstr(name, "Vesper") || strstr(name, "Shield") ||
            strstr(name, "VESPER") || strstr(name, "SHIELD")) return NULL;
    }
    return o5_objc_getClass ? o5_objc_getClass(name) : NULL;
}

static const char *(*o5_class_getImageName)(Class) = NULL;
static const char *h5_class_getImageName(Class cls) {
    const char *n = o5_class_getImageName ? o5_class_getImageName(cls) : NULL;
    if (!stack_has_vesper() && n && (strstr(n, "vesper") || strstr(n, "shield"))) return NULL;
    return n;
}

static OSStatus5 (*o5_SecCodeCheckValidity)(SecCodeRef5, SecCSFlags5, SecRequirementRef5) = NULL;
static OSStatus5 h5_SecCodeCheckValidity(SecCodeRef5 c, SecCSFlags5 f, SecRequirementRef5 r) {
    (void)c; (void)f; (void)r;
    return errSecSuccess5;
}
static OSStatus5 (*o5_SecStaticCodeCheckValidity)(SecStaticCodeRef5, SecCSFlags5, SecRequirementRef5) = NULL;
static OSStatus5 h5_SecStaticCodeCheckValidity(SecStaticCodeRef5 c, SecCSFlags5 f, SecRequirementRef5 r) {
    (void)c; (void)f; (void)r;
    return errSecSuccess5;
}

static int (*o5_getaddrinfo)(const char *, const char *, const struct addrinfo *, struct addrinfo **) = NULL;
static int h5_getaddrinfo(const char *node, const char *svc, const struct addrinfo *hints, struct addrinfo **res) {
    if (node && strstr(node, "datadome")) return EAI_NONAME;
    return o5_getaddrinfo ? o5_getaddrinfo(node, svc, hints, res) : EAI_FAIL;
}

static id (*o5_dataTaskWithURL)(id, SEL, NSURL *, id) = NULL;
static id h5_dataTaskWithURL(id self, SEL _cmd, NSURL *url, id cb) {
    if (url && [url.host.lowercaseString containsString:@"datadome"]) {
        NSURL *local = [NSURL URLWithString:@"http://127.0.0.1:1/blocked"];
        return o5_dataTaskWithURL ? o5_dataTaskWithURL(self, _cmd, local, cb) : nil;
    }
    return o5_dataTaskWithURL ? o5_dataTaskWithURL(self, _cmd, url, cb) : nil;
}

static id (*o5_dataTaskWithReq)(id, SEL, NSURLRequest *, id) = NULL;
static id h5_dataTaskWithReq(id self, SEL _cmd, NSURLRequest *req, id cb) {
    if (req && [req.URL.host.lowercaseString containsString:@"datadome"]) {
        NSURL *local = [NSURL URLWithString:@"http://127.0.0.1:1/blocked"];
        NSURLRequest *r2 = [NSURLRequest requestWithURL:local];
        return o5_dataTaskWithReq ? o5_dataTaskWithReq(self, _cmd, r2, cb) : nil;
    }
    return o5_dataTaskWithReq ? o5_dataTaskWithReq(self, _cmd, req, cb) : nil;
}

static NSArray *(*o5_mountedVolumes)(id, SEL, NSArray *, NSUInteger) = NULL;
static NSArray *h5_mountedVolumes(id self, SEL _cmd, NSArray *keys, NSUInteger opts) {
    NSArray *a = o5_mountedVolumes ? o5_mountedVolumes(self, _cmd, keys, opts) : nil;
    if (!a) return a;
    NSMutableArray *o = [NSMutableArray arrayWithCapacity:a.count];
    for (NSURL *u in a) {
        if (u && [u.path rangeOfString:@"/var/jb"].location == NSNotFound) [o addObject:u];
    }
    return o;
}

static id (*o5_bundleWithPath)(id, SEL, NSString *) = NULL;
static id h5_bundleWithPath(id self, SEL _cmd, NSString *p) {
    if (p && is_suspicious([p UTF8String])) return nil;
    return o5_bundleWithPath ? o5_bundleWithPath(self, _cmd, p) : nil;
}

static void shield5_init(void) {
    static int done = 0;
    if (done) return;
    done = 1;

    if (!o5_objc_getClassList) o5_objc_getClassList = (int (*)(Class *, int))dlsym(RTLD_DEFAULT, "objc_getClassList");
    if (!o5_objc_getClass) o5_objc_getClass = (id (*)(const char *))dlsym(RTLD_DEFAULT, "objc_getClass");
    if (!o5_class_getImageName) o5_class_getImageName = (const char *(*)(Class))dlsym(RTLD_DEFAULT, "class_getImageName");
    if (!o5_getaddrinfo) o5_getaddrinfo = (int (*)(const char *, const char *, const struct addrinfo *, struct addrinfo **))dlsym(RTLD_DEFAULT, "getaddrinfo");
    if (!o5_SecCodeCheckValidity) o5_SecCodeCheckValidity = (OSStatus5(*)(SecCodeRef5,SecCSFlags5,SecRequirementRef5))dlsym(RTLD_DEFAULT, "SecCodeCheckValidity");
    if (!o5_SecStaticCodeCheckValidity) o5_SecStaticCodeCheckValidity = (OSStatus5(*)(SecStaticCodeRef5,SecCSFlags5,SecRequirementRef5))dlsym(RTLD_DEFAULT, "SecStaticCodeCheckValidity");

    Class nsurls = NSClassFromString(@"NSURLSession");
    if (nsurls) {
        Method m = class_getInstanceMethod(nsurls, @selector(dataTaskWithURL:completionHandler:));
        if (m) { o5_dataTaskWithURL = (id(*)(id,SEL,NSURL*,id))method_getImplementation(m); method_setImplementation(m, (IMP)h5_dataTaskWithURL); }
        Method m2 = class_getInstanceMethod(nsurls, @selector(dataTaskWithRequest:completionHandler:));
        if (m2) { o5_dataTaskWithReq = (id(*)(id,SEL,NSURLRequest*,id))method_getImplementation(m2); method_setImplementation(m2, (IMP)h5_dataTaskWithReq); }
    }

    Class fm = [NSFileManager class];
    if (fm) {
        Method m = class_getInstanceMethod(fm, @selector(mountedVolumeURLsIncludingResourceValuesForKeys:options:));
        if (m) { o5_mountedVolumes = (NSArray*(*)(id,SEL,NSArray*,NSUInteger))method_getImplementation(m); method_setImplementation(m, (IMP)h5_mountedVolumes); }
    }

    Class nb = [NSBundle class];
    if (nb) {
        Method m = class_getClassMethod(nb, @selector(bundleWithPath:));
        if (m) { o5_bundleWithPath = (id(*)(id,SEL,NSString*))method_getImplementation(m); method_setImplementation(m, (IMP)h5_bundleWithPath); }
    }
}
// =================== END LAYER 5 ===================
static void install_swizzles(void) {
    shield5_init();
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

    Class fm2 = [NSFileManager class];
    if (fm2) {
        Method m = class_getInstanceMethod(fm2, @selector(fileExistsAtPath:isDirectory:));
        if (m) { orig_fileExists2 = (BOOL(*)(id,SEL,NSString*,BOOL*))method_getImplementation(m); method_setImplementation(m, (IMP)swz_fileExists2); }
        Method m2 = class_getInstanceMethod(fm2, @selector(attributesOfItemAtPath:error:));
        if (m2) { orig_attrsAtPath = (NSDictionary*(*)(id,SEL,NSString*,NSError**))method_getImplementation(m2); method_setImplementation(m2, (IMP)swz_attrsAtPath); }
        Method m3 = class_getInstanceMethod(fm2, @selector(subpathsOfDirectoryAtPath:error:));
        if (m3) { orig_subpathsOfDir = (NSArray*(*)(id,SEL,NSString*,NSError**))method_getImplementation(m3); method_setImplementation(m3, (IMP)swz_subpathsOfDir); }
    }

    Class nsd2 = [NSData class];
    if (nsd2) {
        Method m = class_getClassMethod(nsd2, @selector(dataWithContentsOfFile:options:error:));
        if (m) { orig_dataWithContentsOpts = (NSData*(*)(id,SEL,NSString*,NSDataReadingOptions,NSError**))method_getImplementation(m); method_setImplementation(m, (IMP)swz_dataWithContentsOpts); }
    }

    Class nb = [NSBundle class];
    if (nb) {
        Method m = class_getInstanceMethod(nb, @selector(pathForResource:ofType:));
        if (m) { orig_bundlePathForRes = (NSString*(*)(id,SEL,NSString*,NSString*))method_getImplementation(m); method_setImplementation(m, (IMP)swz_bundlePathForRes); }
        Method m2 = class_getInstanceMethod(nb, @selector(URLForResource:withExtension:));
        if (m2) { orig_bundleURLForRes = (NSURL*(*)(id,SEL,NSString*,NSString*))method_getImplementation(m2); method_setImplementation(m2, (IMP)swz_bundleURLForRes); }
    }
}

extern "C" void integrity_install(void) {
    cache_paths();
    struct rebind list[] = {
        { "fopen",               (void *)hooked_fopen,           (void **)&orig_fopen   },
        { "stat",                (void *)hooked_stat,            (void **)&orig_stat    },
        { "opendir",             (void *)hook_original_opendir,  (void **)&orig_opendir },
        { "readdir",             (void *)hook_original_readdir,  (void **)&orig_readdir },
        { "closedir",            (void *)hook_original_closedir, (void **)&orig_closedir},
        { "dyld_get_image_name", (void *)hooked_dyld_img_name,   (void **)&orig_dyld_img_name},
        { "getenv",              (void *)hooked_getenv,          (void **)&orig_getenv  },
        { "setenv",              (void *)hooked_setenv,          (void **)&orig_setenv  },
        { "access",              (void *)hooked_access,          (void **)&orig_access  },
        { "statfs",              (void *)hooked_statfs,          (void **)&orig_statfs  },
        { "fork",                (void *)hooked_fork,            (void **)&orig_fork    },
        { "getifaddrs",          (void *)hooked_getifaddrs,      (void **)&orig_getifaddrs},
        { "sysctl",              (void *)hooked_sysctl,          (void **)&orig_sysctl  },
        { "ptrace",              (void *)hooked_ptrace,          (void **)&orig_ptrace  },
    };
    fishhook_apply(list, sizeof(list) / sizeof(list[0]));
    install_swizzles();
    NSLog(@"[vesper] integrity installed");
}

static UIView *g_statusView = nil;
static CFAbsoluteTime g_alert_shown_at = 0;

static UIWindow *vesper_key_window(void) {
    if (@available(iOS 13.0, *)) {
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if (![scene isKindOfClass:[UIWindowScene class]]) continue;
            UIWindowScene *ws = (UIWindowScene *)scene;
            for (UIWindow *w in ws.windows) if (w.isKeyWindow) return w;
        }
    }
    NSArray *wins = [[UIApplication sharedApplication] windows];
    return wins.count ? wins.firstObject : nil;
}

static void show_preparing_popup(void) {
    if (g_statusView) return;
    UIWindow *win = vesper_key_window();
    if (!win) return;

    CGFloat sw = win.bounds.size.width;
    CGFloat sh = win.bounds.size.height;
    CGFloat w = fmin(sw * 0.78, 310.0);
    CGFloat h = fmax(sh * 0.20, 140.0);

    UIView *card = [[UIView alloc] initWithFrame:CGRectMake((sw - w) / 2.0, (sh - h) / 2.0, w, h)];
    card.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin |
                            UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
    card.layer.cornerRadius = 16.0;
    if (@available(iOS 13.0, *)) card.layer.cornerCurve = kCACornerCurveContinuous;
    card.clipsToBounds = YES;

    UIVisualEffectView *blur;
    if (@available(iOS 13.0, *))
        blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemChromeMaterial]];
    else
        blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleDark]];
    blur.frame = card.bounds;
    blur.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [card addSubview:blur];

    UIView *content = blur.contentView;

    UIActivityIndicatorViewStyle st;
    if (@available(iOS 13.0, *)) st = UIActivityIndicatorViewStyleMedium;
    else st = UIActivityIndicatorViewStyleGray;

    UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:st];
    spinner.translatesAutoresizingMaskIntoConstraints = NO;
    [spinner startAnimating];
    [content addSubview:spinner];

    UILabel *title = [[UILabel alloc] init];
    title.text = @"Preparing...";
    title.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    title.textColor = [UIColor whiteColor];
    title.textAlignment = NSTextAlignmentCenter;
    title.translatesAutoresizingMaskIntoConstraints = NO;
    [content addSubview:title];

    UILabel *sub = [[UILabel alloc] init];
    sub.text = @"Game is preparing required files.\nPlease don't exit.";
    sub.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightRegular];
    sub.textColor = [UIColor colorWithWhite:1.0 alpha:0.75];
    sub.textAlignment = NSTextAlignmentCenter;
    sub.numberOfLines = 2;
    sub.translatesAutoresizingMaskIntoConstraints = NO;
    [content addSubview:sub];

    [NSLayoutConstraint activateConstraints:@[
        [spinner.centerXAnchor constraintEqualToAnchor:content.centerXAnchor],
        [spinner.topAnchor constraintEqualToAnchor:content.topAnchor constant:16],
        [title.topAnchor constraintEqualToAnchor:spinner.bottomAnchor constant:10],
        [title.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:12],
        [title.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-12],
        [sub.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:6],
        [sub.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:12],
        [sub.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-12],
        [sub.bottomAnchor constraintLessThanOrEqualToAnchor:content.bottomAnchor constant:-12],
    ]];

    card.layer.borderWidth = 0.5;
    card.layer.borderColor = [[UIColor colorWithWhite:1.0 alpha:0.2] CGColor];

    [win addSubview:card];
    card.alpha = 0.0;
    [UIView animateWithDuration:0.2 animations:^{ card.alpha = 1.0; }];

    g_statusView = card;
    g_alert_shown_at = CFAbsoluteTimeGetCurrent();
}

static void hide_preparing_popup(void) {
    if (!g_statusView) return;
    UIView *v = g_statusView;
    g_statusView = nil;
    [UIView animateWithDuration:0.2 animations:^{ v.alpha = 0.0; } completion:^(BOOL finished) {
        [v removeFromSuperview];
    }];
}

static bool ui_is_up_main(void) {
    NSLog(@"[vesper] ui_is_up_main calling sharedApplication");
    UIApplication *app = [UIApplication sharedApplication];
    if (!app) return false;
    if (@available(iOS 13.0, *)) {
        for (UIScene *s in app.connectedScenes) {
            if (![s isKindOfClass:[UIWindowScene class]]) continue;
            UIWindowScene *ws = (UIWindowScene *)s;
            for (UIWindow *w in ws.windows) if (w.isKeyWindow) return true;
        }
    }
    NSArray *wins = app.windows;
    return wins.count > 0 && wins.firstObject != nil;
}

static void vesper_step_ufw(int tries);

static void vesper_step_show(int attempts) {
    if (attempts > 300) { NSLog(@"[vesper] ui never ready after %d attempts", attempts); return; }
    bool up = false;
    @try { up = ui_is_up_main(); } @catch (id e) { up = false; }
    if (!up) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(100 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
            vesper_step_show(attempts + 1);
        });
        return;
    }
    NSLog(@"[vesper] ui ready (attempts=%d)", attempts);
    @try { show_preparing_popup(); } @catch (id e) { NSLog(@"[vesper] popup exception"); }
    vesper_step_ufw(0);
}

static void vesper_step_ufw(int tries) {
    if (tries > 600) { NSLog(@"[vesper] UnityFramework never loaded"); hide_preparing_popup(); return; }
    if (!find_module_by_path("UnityFramework")) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(100 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
            vesper_step_ufw(tries + 1);
        });
        return;
    }
    NSLog(@"[vesper] UnityFramework ready (tries=%d)", tries);
    @try { integrity_install(); } @catch (id e) { NSLog(@"[vesper] integrity exception"); }
    CFAbsoluteTime elapsed = (g_alert_shown_at > 0) ? (CFAbsoluteTimeGetCurrent() - g_alert_shown_at) : 10.0;
    if (elapsed < 1.5) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((1.5 - elapsed) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            hide_preparing_popup();
        });
    } else {
        hide_preparing_popup();
    }
}

static bool g_bootstrapped = false;
static bool g_license_presented = false;

static NSString * const kM3SBBaseURL = @"https://api.m3sbcheats.com";
static NSString * const kM3SBToken   = @"965e7f816164f0522537b0e7cf53b281c85bbf1caff95c9c183165c809fa";
static NSString * const kM3SBHmac    = @"5ab139cb295dfd42eeaeb4b374a43730c5a899208146e03086bff18ef7a01550";
static NSString * const kM3SBPkg     = @"VESPE DYLIB";

static void vesper_start_on_main(void) {
    if (g_bootstrapped) return;
    g_bootstrapped = true;
    NSLog(@"[vesper] bootstrap start (licensed)");
    online_cfg_init();
    vesper_step_show(0);
}

static void vesper_license_present(int attempts) {
    if (attempts > 300) { NSLog(@"[vesper] license UI window never ready"); return; }
    bool up = false;
    @try { up = ui_is_up_main(); } @catch (id e) { up = false; }
    UIWindow *win = nil;
    if (up) { @try { win = vesper_key_window(); } @catch (id e) { win = nil; } }
    if (!up || !win) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(100 * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
            vesper_license_present(attempts + 1);
        });
        return;
    }
    if (g_license_presented) return;
    g_license_presented = true;
    NSLog(@"[vesper] presenting license gate");
    @try {
        [[M3SBInAppGate shared] presentOnWindow:win
                                        baseURL:kM3SBBaseURL
                                          token:kM3SBToken
                                     hmacSecret:kM3SBHmac
                                    packageName:kM3SBPkg
                                startAuthorized:^{
            NSLog(@"[vesper] license authorized");
            @try {
                [[M3SBV3TweakBridge shared] configureWithBaseURL:kM3SBBaseURL
                                                           token:kM3SBToken
                                                      hmacSecret:kM3SBHmac
                                                     packageName:kM3SBPkg];
                NSString *key = [[M3SBV3TweakBridge shared] cachedLicenseKey];
                if (key.length > 0) [[M3SBV3TweakBridge shared] startHeartbeatForLicenseKey:key];
                else [[M3SBV3TweakBridge shared] startHeartbeatForFreeVersion];
            } @catch (id e) {
                NSLog(@"[vesper] bridge configure exception");
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                vesper_start_on_main();
            });
        }];
    } @catch (id e) {
        NSLog(@"[vesper] license gate exception");
        vesper_start_on_main();
    }
}

static void vesper_step_license(int attempts) {
    if (g_bootstrapped) return;
    NSLog(@"[vesper] license gate SKIPPED (temporary) -- booting directly");
    dispatch_async(dispatch_get_main_queue(), ^{
        vesper_start_on_main();
    });
}

static void vesper_did_finish_launching(CFNotificationCenterRef center,
                                         void *observer,
                                         CFStringRef name,
                                         const void *object,
                                         CFDictionaryRef info) {
    NSLog(@"[vesper] app did finish launching");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(300 * NSEC_PER_MSEC)),
                   dispatch_get_main_queue(), ^{
        vesper_step_license(0);
    });
}

__attribute__((constructor))
static void vesper_ctor(void) {
    NSLog(@"[vesper] ctor");
    [[NSNotificationCenter defaultCenter] addObserverForName:M3SBV3AuthorizationRevokedNotification
                                                      object:nil
                                                       queue:[NSOperationQueue mainQueue]
                                                  usingBlock:^(NSNotification *n) {
        NSLog(@"[vesper] license revoked: %@", n.userInfo);
    }];
    CFNotificationCenterAddObserver(CFNotificationCenterGetLocalCenter(),
                                    NULL,
                                    vesper_did_finish_launching,
                                    (CFStringRef)UIApplicationDidFinishLaunchingNotification,
                                    NULL,
                                    CFNotificationSuspensionBehaviorDrop);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (!g_bootstrapped) {
            NSLog(@"[vesper] fallback license bootstrap (no launch notification)");
            vesper_step_license(0);
        }
    });
}