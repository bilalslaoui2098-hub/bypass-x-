#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#include <objc/message.h>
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

// ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ feature flags (exported for cheat dylib) ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬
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

// ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ cached pure-C paths (no ObjC inside libc hooks) ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬
static char g_bundle_path[1024] = {0};
static char g_clean_prefix[1024] = {0};

static void cache_paths(void) {
    NSString *b = [[NSBundle mainBundle] bundlePath];
    if (!b) return;
    strncpy(g_bundle_path, [b UTF8String], sizeof(g_bundle_path) - 1);
    NSString *c = [b stringByAppendingPathComponent:@"vesper/FreeFire.app"];
    strncpy(g_clean_prefix, [c UTF8String], sizeof(g_clean_prefix) - 1);
    NSLog(@"[vesper] bundle=%s", g_bundle_path);
    NSLog(@"[vesper] clean=%s", g_clean_prefix);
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

// pure C redirect: out must be >= 2048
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
        if (redirect_to_clean_c(path, clean, sizeof(clean))) {
            return orig_stat(clean, st);
        }
    }
    if (is_suspicious(path)) { errno = ENOENT; return -1; }
    return orig_stat(path, st);
}

void *hooked_dlsym(void *handle, const char *symbol) {
    return dlsym(handle, symbol);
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

// ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ ObjC swizzles (pure C checks inside) ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬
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

// ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ exported stubs matching report shape ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬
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
    cache_paths();
    struct rebind list[] = {
        { "fopen",    (void *)hooked_fopen,           (void **)&orig_fopen   },
        { "stat",     (void *)hooked_stat,            (void **)&orig_stat    },
        { "opendir",  (void *)hook_original_opendir,  (void **)&orig_opendir },
        { "readdir",  (void *)hook_original_readdir,  (void **)&orig_readdir },
        { "closedir", (void *)hook_original_closedir, (void **)&orig_closedir},
    };
    fishhook_apply(list, sizeof(list) / sizeof(list[0]));
    install_swizzles();
    NSLog(@"[vesper] integrity installed");
}

// ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ native iOS floating popup (~20% screen) ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬
static UIView *g_statusView = nil;
static CFAbsoluteTime g_alert_shown_at = 0;

static UIWindow *vesper_key_window(void) {
    if (@available(iOS 13.0, *)) {
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if (![scene isKindOfClass:[UIWindowScene class]]) continue;
            UIWindowScene *ws = (UIWindowScene *)scene;
            for (UIWindow *w in ws.windows) {
                if (w.isKeyWindow) return w;
            }
        }
    }
    return [[[UIApplication sharedApplication] windows] firstObject];
}

static void show_preparing_popup(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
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
        if (@available(iOS 13.0, *)) {
            card.layer.cornerCurve = kCACornerCurveContinuous;
        }
        card.clipsToBounds = YES;

        UIVisualEffectView *blur;
        if (@available(iOS 13.0, *)) {
            blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemChromeMaterial]];
        } else {
            blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleDark]];
        }
        blur.frame = card.bounds;
        blur.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [card addSubview:blur];

        UIView *content = blur.contentView;

        UIActivityIndicatorViewStyle st;
        if (@available(iOS 13.0, *)) st = UIActivityIndicatorViewStyleMedium;
        else st = UIActivityIndicatorViewStyleWhite;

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
    });
}

static void hide_preparing_popup(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!g_statusView) return;
        UIView *v = g_statusView;
        g_statusView = nil;
        [UIView animateWithDuration:0.2 animations:^{ v.alpha = 0.0; } completion:^(BOOL finished) {
            [v removeFromSuperview];
        }];
    });
}

// ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ ctor ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬ÃƒÂ¢Ã¢â‚¬ÂÃ¢â€šÂ¬
static bool ui_ready(void) {
    __block bool ready = false;
    @try {
        if ([NSThread isMainThread]) {
            Class appCls = NSClassFromString(@"UIApplication");
            if (appCls) {
                id app = ((id(*)(id, SEL))objc_msgSend)((id)appCls, sel_registerName("sharedApplication"));
                if (app) ready = (vesper_key_window() != nil);
            }
        } else {
            dispatch_sync(dispatch_get_main_queue(), ^{
                Class appCls = NSClassFromString(@"UIApplication");
                if (!appCls) return;
                id app = ((id(*)(id, SEL))objc_msgSend)((id)appCls, sel_registerName("sharedApplication"));
                if (!app) return;
                ready = (vesper_key_window() != nil);
            });
        }
    } @catch (id e) {
        return false;
    }
    return ready;
}

__attribute__((constructor))
static void vesper_ctor(void) {
    NSLog(@"[vesper] ctor");

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{

        // 1. wait for UIApplication + at least one window (very late if MS injects early)
        int w = 0;
        while (!ui_ready() && w < 600) { usleep(100 * 1000); w++; }
        NSLog(@"[vesper] ui ready (waited %d00ms)", w);
        if (!ui_ready()) {
            NSLog(@"[vesper] ui never ready Ã¢â‚¬â€ skipping popup, continuing");
        } else {
            show_preparing_popup();
        }

        // 2. wait for UnityFramework to load
        int tries = 0;
        while (!find_module_by_path("UnityFramework") && tries < 600) {
            usleep(100 * 1000);
            tries++;
        }
        if (!find_module_by_path("UnityFramework")) {
            NSLog(@"[vesper] UnityFramework never loaded");
            hide_preparing_popup();
            return;
        }
        NSLog(@"[vesper] UnityFramework ready (tries=%d)", tries);

        // 3. install integrity hooks
        integrity_install();

        // 4. enforce min display time (only if shown)
        if (g_alert_shown_at > 0) {
            CFAbsoluteTime elapsed = CFAbsoluteTimeGetCurrent() - g_alert_shown_at;
            if (elapsed < 1.5) usleep((useconds_t)((1.5 - elapsed) * 1000000));
            hide_preparing_popup();
        }
    });
}