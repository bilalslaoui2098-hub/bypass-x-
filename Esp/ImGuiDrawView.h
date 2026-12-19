#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// Struct to hold all cheat variables
typedef struct {
    // Visual settings
    bool Box;
    bool Health;
    bool Name;
    bool skeleton;
    bool lines;
    bool fovaimglow;
    bool isAimFov;
    bool isfly;
    bool visible;
    bool Telekill1;
    bool fakeTelekill1;
    bool ShowUndergroundButton;
    bool ShowNinjaButton;
    bool ShowBlamybanButton;
    bool ShowGhostButton;
    bool isAimFov;
    bool isGuestReset;  // NEW: Guest reset flag

    // Game mechanics
    float Aimbot;
    float isAimFov;
    int AimWhen;
    int AimHitbox;
    int aimMode;
    bool AimFov;
    bool skipwall;
    bool IgnoreKnocked;

    // Anti-cheat bypass
    bool Enable;
    bool Visitor;

    // Game states
    bool isSpeed;
    bool isFastReload;
    bool isTelekill;
    bool isNinja;
    bool isUnderground;
    bool isGhost;
    bool isBlamyban;
    bool isFakeTelekill;
    bool isGuestReset;  // Duplicate definition for consistency

} VarsStruct;

// Global instance
static VarsStruct Vars;

@interface ImGuiDrawView : UIViewController

// Core functionality
+ (void)showChange:(BOOL)open;
+ (BOOL)isMenuShowing;
- (void)updateIOWithTouchEvent:(UIEvent *)event;

// Feature toggles
+ (void)toggleSpeedX2:(BOOL)enable;
+ (void)toggleNoRecoil:(BOOL)enable;
+ (void)toggleWallGlow:(BOOL)enable;
+ (void)toggleWallFly:(BOOL)enable;
+ (void)toggleWallHack:(BOOL)enable;
+ (void)toggleScope:(BOOL)enable;

// Mode UIs
- (void)ghostModeUI;
- (void)telekillModeUI;
- (void)faketelekillModeUI;
- (void)ninjaRunModeUI;
- (void)undergroundModeUI;
- (void)blamybanModeUI;

// Action handlers
- (void)ghostSwitchChanged:(UISwitch *)sender;
- (void)telekillSwitchChanged:(UISwitch *)sender;
- (void)faketelekillSwitchChanged:(UISwitch *)sender;
- (void)ninjaSwitchChanged:(UISwitch *)sender;
- (void)undergroundSwitchChanged:(UISwitch *)sender;
- (void)blamybanSwitchChanged:(UISwitch *)sender;
- (void)wasDragged:(UIButton *)button withEvent:(UIEvent *)event;

// Drag handling
- (void)handlePan:(UIPanGestureRecognizer *)pan;
- (void)handleGhostDrag:(UIPanGestureRecognizer *)gesture;
- (void)handleTelekillDrag:(UIPanGestureRecognizer *)gesture;
- (void)handlefakeTelekillDrag:(UIPanGestureRecognizer *)gesture;
- (void)handleNinjaDrag:(UIPanGestureRecognizer *)gesture;
- (void)handleUndergroundDrag:(UIPanGestureRecognizer *)gesture;
- (void)handleBlamybanDrag:(UIPanGestureRecognizer *)gesture;

// Settings
- (void)loadSettings;
- (void)saveSettings;
- (void)applicationWillTerminate:(UIApplication *)application;

// Guest reset functionality
- (void)resetGuest:(BOOL)enable;

@end

NS_ASSUME_NONNULL_END