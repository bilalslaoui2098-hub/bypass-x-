#import <Foundation/Foundation.h>
#include <CommonCrypto/CommonHMAC.h>
#include <CommonCrypto/CommonDigest.h>
#include <stdlib.h>
#include <string.h>
#include "online_cfg.h"

#define CFG_URL      @"https://raw.githubusercontent.com/bilalslaoui2098-hub/bypass-x-/main/config.json"
#define CFG_HMAC_KEY "v3sp3r_hm4c_key_a8f3c9d2e7b4f6a1c5d8e2f7b4a9c3d6e8f2a7b4c9d3e6f8a2c5d7e9f4b6a8c1"

typedef struct { char *name; uint64_t rva; } OffsetEntry;
static OffsetEntry g_offsets[64];
static int g_offsets_count = 0;

extern "C" {
extern bool _aimsilent;
extern bool _aimsilent2;
extern bool _aimsilentnew;
extern bool _hitaimsilent;
extern bool _fastReload;
extern bool _fastRunSpeed;
extern bool _fastRunWithWeapon;
extern bool _fastparachute;
extern bool _enableBlood;
extern bool _IgnoreBots;
extern bool _IgnoreKnocked;
extern bool _OnlyVisibleEnemies;
}

static NSString *cfg_cache_path(void) {
    NSString *docs = NSSearchPathForDirectoriesInDomains(
        NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    return [docs stringByAppendingPathComponent:@"vesper_cfg.json"];
}

static bool verify_hmac(NSData *payload, NSString *sigHex) {
    NSData *key = [[NSString stringWithUTF8String:CFG_HMAC_KEY] dataUsingEncoding:NSUTF8StringEncoding];
    uint8_t mac[CC_SHA256_DIGEST_LENGTH];
    CCHmac(kCCHmacAlgSHA256, key.bytes, key.length, payload.bytes, payload.length, mac);
    NSMutableString *hex = [NSMutableString string];
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) [hex appendFormat:@"%02x", mac[i]];
    return [hex isEqualToString:sigHex.lowercaseString];
}

static void apply_features(NSDictionary *feat) {
    if (![feat isKindOfClass:[NSDictionary class]]) return;
    #define FEAT(k, v) do { id _x = feat[@#k]; if (_x) v = [_x boolValue]; } while(0)
    FEAT(aimsilent,         _aimsilent);
    FEAT(aimsilent2,        _aimsilent2);
    FEAT(aimsilentnew,      _aimsilentnew);
    FEAT(hitaimsilent,      _hitaimsilent);
    FEAT(fastReload,        _fastReload);
    FEAT(fastRunSpeed,      _fastRunSpeed);
    FEAT(fastRunWithWeapon, _fastRunWithWeapon);
    FEAT(fastparachute,     _fastparachute);
    FEAT(enableBlood,       _enableBlood);
    FEAT(IgnoreBots,        _IgnoreBots);
    FEAT(IgnoreKnocked,     _IgnoreKnocked);
    FEAT(OnlyVisibleEnemies,_OnlyVisibleEnemies);
    #undef FEAT
}

static bool apply_cfg_data(NSData *data) {
    if (!data) return false;
    NSError *err = nil;
    NSDictionary *root = [NSJSONSerialization JSONObjectWithData:data options:0 error:&err];
    if (![root isKindOfClass:[NSDictionary class]]) { NSLog(@"[vesper] cfg json err: %@", err); return false; }
    NSString *b64 = root[@"payload_b64"];
    NSString *sig = root[@"sig"];
    if (![b64 isKindOfClass:[NSString class]] || ![sig isKindOfClass:[NSString class]]) {
        NSLog(@"[vesper] cfg missing payload_b64/sig"); return false;
    }
    NSData *payload = [[NSData alloc] initWithBase64EncodedString:b64 options:0];
    if (!payload) { NSLog(@"[vesper] cfg bad b64"); return false; }
    if (!verify_hmac(payload, sig)) { NSLog(@"[vesper] cfg HMAC FAIL"); return false; }

    NSDictionary *cfg = [NSJSONSerialization JSONObjectWithData:payload options:0 error:&err];
    if (![cfg isKindOfClass:[NSDictionary class]]) { NSLog(@"[vesper] cfg payload err: %@", err); return false; }
    NSDictionary *offs = cfg[@"offsets"];
    if (![offs isKindOfClass:[NSDictionary class]]) { NSLog(@"[vesper] cfg no offsets"); return false; }

    for (int i = 0; i < g_offsets_count; i++) free(g_offsets[i].name);
    g_offsets_count = 0;
    for (NSString *k in offs) {
        NSString *v = offs[k];
        if (![v isKindOfClass:[NSString class]]) continue;
        if (g_offsets_count >= 64) break;
        g_offsets[g_offsets_count].name = strdup(k.UTF8String);
        g_offsets[g_offsets_count].rva  = strtoull(v.UTF8String, NULL, 16);
        g_offsets_count++;
    }
    apply_features(cfg[@"features"]);
    NSString *gv = cfg[@"game_version"];
    NSLog(@"[vesper] cfg applied: %d offsets, game=%s", g_offsets_count, gv ? gv.UTF8String : "?");
    return g_offsets_count > 0;
}

uint64_t online_cfg_get(const char *name) {
    if (!name) return 0;
    for (int i = 0; i < g_offsets_count; i++)
        if (strcmp(g_offsets[i].name, name) == 0) return g_offsets[i].rva;
    return 0;
}

static void cfg_fetch_async(void) {
    NSURL *url = [NSURL URLWithString:CFG_URL];
    if (!url) return;
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    req.timeoutInterval = 5.0;
    [[[NSURLSession sharedSession] dataTaskWithRequest:req
        completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
            if (err || !data) { NSLog(@"[vesper] cfg fetch err: %@", err); return; }
            dispatch_async(dispatch_get_main_queue(), ^{
                if (apply_cfg_data(data)) {
                    [data writeToFile:cfg_cache_path() atomically:YES];
                    NSLog(@"[vesper] cfg cached");
                }
            });
        }] resume];
}

bool online_cfg_init(void) {
    NSData *cached = [NSData dataWithContentsOfFile:cfg_cache_path()];
    if (cached) { apply_cfg_data(cached); }
    else NSLog(@"[vesper] no cached cfg Ã¢â‚¬â€ using hardcoded offsets");
    cfg_fetch_async();
    return g_offsets_count > 0;
}