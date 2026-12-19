#import "Esp/ImGuiDrawView.h"
#include <Metal/Metal.h>
#include "hook/hook.h"
#include <MetalKit/MetalKit.h>
#include <Foundation/Foundation.h>
#define ICON_FA_COG u8""
#define ICON_FA_EXTRA u8""
#include <iostream>
#include <UIKit/UIKit.h>
#include <vector>
#include "iconcpp.h"
#import "pthread.h"
#include <array>
#include <cmath>
#include <deque>
#include <fstream>
#include <algorithm>
#include <string>
#include <sstream>
#include <cstring>
#include <cstdlib>
#include <cstdio>
#include <cstdint>
#include <cerrno>
#include <cctype>
static int style_idx = 0; // 0=Dark, 1=Red, 2=Classic
// Imgui library
#import "JRMemory.framework/Headers/MemScan.h"
#import "Esp/CaptainHook.h"
#import "Esp/ImGuiDrawView.h"
#import "IMGUI/imgui.h"
#import "IMGUI/imgui_internal.h"
#import "IMGUI/imgui_impl_metal.h"
#import "IMGUI/zzz.h"
#include "oxorany/oxorany_include.h"
#import "Helper/Mem.h"
#include "font.h"
#import "Esp/Includes.h"
#import "Helper/Vector3.h"
#import "Helper/Vector2.h"
#import "Helper/Quaternion.h"
#import "Helper/Monostring.h"
#include "Helper/font.h"
#include "Helper/data.h"
ImFont* verdana_smol;
ImFont* pixel_big = {};
ImFont* pixel_smol = {};
#include "Helper/Obfuscate.h"
#import "Helper/Hooks.h"
#import "IMGUI/zzz.h"
#include <OpenGLES/ES2/gl.h>
#include <OpenGLES/ES2/glext.h>
#include <unistd.h>
#include <string.h>
#define timer(sec) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, sec * NSEC_PER_SEC), dispatch_get_main_queue(), ^
#define kWidth  [UIScreen mainScreen].bounds.size.width
#define kHeight [UIScreen mainScreen].bounds.size.height
#define kScale [UIScreen mainScreen].scale
#define UIColorFromHex(hexColor) [UIColor colorWithRed:((float)((hexColor & 0xFF0000) >> 16))/255.0 green:((float)((hexColor & 0xFF00) >> 8))/255.0 blue:((float)(hexColor & 0xFF))/255.0 alpha:1.0]

// Ghost Mode Variables
int FUNC_GHOST(void *instance) {
    return 31278;
}

int FUNC_TELEKILL(void *instance) {
    return 31279;
}
bool func_telekill = false;
bool telekillState = false;
UIWindow *mainWindow;
UIButton *menuView;
@interface ImGuiDrawView () <MTKViewDelegate>
@property (nonatomic, strong) id <MTLDevice> device;
@property (nonatomic, strong) id <MTLCommandQueue> commandQueue;
@property (nonatomic, assign) int ghostSeconds;
@property (nonatomic, strong) UILabel *ghostTimerLabel;
@property (nonatomic, strong) NSTimer *ghostTimer;
@property (nonatomic, strong) UIButton *ghostButtonView;
@property (nonatomic, strong) UISwitch *ghostSwitch;
@property (nonatomic, strong) UIButton *telekillButtonView;
@property (nonatomic, strong) UISwitch *telekillSwitch;
@property (nonatomic, strong) UIButton *faketelekillButtonView;
@property (nonatomic, strong) UISwitch *faketelekillSwitch;
@property (nonatomic, strong) UISwitch *ninjaSwitch;
@property (nonatomic, strong) UIButton *ninjarunButtonView;
@property (nonatomic, strong) UIButton *undergroundButtonView;
@property (nonatomic, strong) UISwitch *undergroundSwitch;
@property (nonatomic, strong) UIButton *blamybanButtonView;
@property (nonatomic, strong) UISwitch *blamybanSwitch;
@end
@implementation ImGuiDrawView
ImFont *_espFont;
ImFont* verdanab;
ImFont* icons;
ImFont* interb;
ImFont* Urbanist;
static bool MenDeal = true;
static bool ShowGhostUI = false;
void* ghostTarget = nullptr;
bool ghostState = false;
bool func_ghost = false;
bool cc;
BOOL hasGhostBeenDrawn = NO;
static bool StreamerMode = true;
static bool saveSettingg = false;
bool fakeLagEnabled = false;
bool FastReloadEnabled = true;
bool undergroundState = false;
bool ninjaState = false;

bool SpeeeX2Enabled = false;
bool NoRecoilEnabled = false;
bool WallGlowEnabled = false;
BOOL hasTelekillBeenDrawn = NO;
BOOL hasfakeTelekillBeenDrawn = NO;
BOOL hasninjaBeenDrawn = NO;
bool WallFlyEnabled = false;
bool WallHackEnabled = false;
bool ScopeEnabled = false;
bool BypassEnabled = true;
bool Underground = false; // Underground
bool ShowUndergroundButton = false; // NÃºt Underground
bool Ninjarun = false; // Underground
bool ShowNinjarunButton = false; // NÃºt Underground

bool Blamyban = false;             // UI-only toggle state
bool ShowBlamybanButton = false;   // show/hide the floating button

bool Fastzbb = false;
bool FlyHack = false;




bool fastreload(void* _this){
    if (Fastzbb){
     return true;
    } else { return true;
}
}


bool rsttk = false;
bool Guest(void* _this){
    if (rsttk){
     return true;
    } else { return true;
}
}


bool antiban(void* instance) {
    return false;
}



- (void)saveSettings {
    NSUserDefaults *saveSetting = [NSUserDefaults standardUserDefaults];

    [saveSetting setBool:Vars.Box forKey:@"box"];
    [saveSetting setBool:Vars.Health forKey:@"health"];
    [saveSetting setBool:Vars.Name forKey:@"name"];
    [saveSetting setBool:Vars.skeleton forKey:@"skeleton"];

    [saveSetting setFloat:Vars.Aimbot forKey:@"Aimbot"];
    [saveSetting setBool:Vars.IgnoreKnocked forKey:@"IgnoreKnocked"];

    [saveSetting setBool:Vars.fovaimglow forKey:@"fovaimglow"];
    [saveSetting setBool:Vars.VisibleCheck forKey:@"VisibleCheck"];
    [saveSetting setBool:Vars.skipwall forKey:@"skipwall"];

    [saveSetting setInteger:Vars.AimWhen forKey:@"AimWhen"];
    [saveSetting setFloat:Vars.isAimFov forKey:@"isAimFov"];
    [saveSetting setInteger:Vars.AimHitbox forKey:@"AimHitbox"];
    [saveSetting setInteger:Vars.aimMode forKey:@"aimMode"];
    [saveSetting setBool:Vars.AimFov forKey:@"AimFov"];

    [saveSetting setBool:Vars.isGuestReset forKey:@"isGuestReset"];

    [saveSetting synchronize];
}



- (void)applicationWillTerminate:(UIApplication *)application {
    [self saveSettings];
}



- (void)loadSettings {
    NSUserDefaults *saveSetting = [NSUserDefaults standardUserDefaults];

    Vars.Box = [saveSetting boolForKey:@"box"];
    Vars.Health = [saveSetting boolForKey:@"health"];
    Vars.Name = [saveSetting boolForKey:@"name"];
    Vars.skeleton = [saveSetting boolForKey:@"skeleton"];

    Vars.Aimbot = [saveSetting floatForKey:@"Aimbot"];
    Vars.IgnoreKnocked = [saveSetting boolForKey:@"IgnoreKnocked"];

    Vars.fovaimglow = [saveSetting boolForKey:@"fovaimglow"];
    Vars.VisibleCheck = [saveSetting boolForKey:@"VisibleCheck"];
    Vars.skipwall = [saveSetting boolForKey:@"skipwall"];

    Vars.AimWhen = [saveSetting integerForKey:@"AimWhen"];
    Vars.isAimFov = [saveSetting floatForKey:@"isAimFov"];
    Vars.AimHitbox = [saveSetting integerForKey:@"AimHitbox"];
    Vars.aimMode = [saveSetting integerForKey:@"aimMode"];
    Vars.AimFov = [saveSetting boolForKey:@"AimFov"];

    Vars.isGuestReset = [saveSetting boolForKey:@"isGuestReset"];
}