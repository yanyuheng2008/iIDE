//
//  IDEHost.h
//  AOK-Workstation IDE
//
//  The small Objective-C surface the SwiftUI IDE uses to talk to the existing
//  AOK-Workstation backend: the booted/default root, the headless guest command
//  runner, and the existing terminal and filesystem-manager screens.
//
//  Keep this file deliberately small.  The UI lives in Swift; everything that
//  needs the guest, a rootfs or a UIKit presenter stays on this side.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// YES unless the user wrote ISHIDEEnabled=NO in NSUserDefaults.  This is the
// single switch that decides whether a cold launch lands in the IDE instead of
// the classic session shell.  It is a preference rather than a compile-time
// option so a build can be switched back for debugging without rebuilding.
FOUNDATION_EXPORT BOOL ISHIDEShouldLaunchAsDefault(void);

// Creates the SwiftUI IDE root controller.  Implemented by the Swift class
// ISHIDERootViewController; this C entry point keeps SceneDelegate free of the
// generated Swift header.
FOUNDATION_EXPORT UIViewController *ISHIDEMakeRootViewController(void);

// Host directory holding IDE projects, and the same directory as the guest
// sees it.  IDE projects live under <app group>/AOK/persist/ide, which AOK
// mounts at /AOK/persist in every guest, so the editor and the shell see one
// set of files.  Both functions create the directory when needed.
FOUNDATION_EXPORT NSString *IDEProjectsDirectoryPath(void);
FOUNDATION_EXPORT NSString *IDEProjectGuestPath(NSString *projectName);

// Human-readable backend information for the IDE status bar.
FOUNDATION_EXPORT BOOL IDEHasBackend(void);
FOUNDATION_EXPORT NSString *IDECurrentBackendName(void);
FOUNDATION_EXPORT NSString *IDECurrentBackendABIName(void);

// YES when the booted/default root is an Arch Linux ARM root (the bundled
// iIDE-Arch image).  The environment manager only offers pacman operations in
// that case.
FOUNDATION_EXPORT BOOL IDECurrentBackendIsArch(void);

// Runs /AOK/fixes/arch/fix-pacman.sh in the guest.  force == NO runs at most
// once per process; force == YES runs again (the environment manager uses it
// before pacman operations).  Completion is on the main queue.
FOUNDATION_EXPORT void IDEEnsureArchPacmanFixed(BOOL force,
                                                void (^ _Nullable completion)(BOOL success, NSString *message));

// Runs one command through ISHGuestCommandRunner (headless, boots on demand,
// suspends safely).  The completion is always delivered on the main queue.
// status is a short human-readable result, suitable for the output panel.
FOUNDATION_EXPORT void IDERunGuestCommand(NSString *command,
                                          NSInteger timeoutSeconds,
                                          void (^completion)(NSString *output, BOOL ok, NSString *status));

// Ensures at least one backend exists.  On a fresh install this imports the
// bundled Arch Linux ARM (aarch64) image and sets it as the default root, so a
// first launch can go straight to a working terminal.  Safe to call from the
// UI and from the Terminal path; calls are serialized, and after the first
// successful import later calls return immediately.
FOUNDATION_EXPORT void IDEEnsureDefaultBackendInstalled(void (^ _Nullable progressHandler)(double fraction, NSString *message),
                                                       void (^ _Nullable completion)(BOOL success, NSString *message));

// Imports the bundled Arch Linux ARM (aarch64) backend.
// progressHandler is called on the main queue with a fraction in 0...1 and a
// message; completion is called on the main queue exactly once.  Installing a
// root while the app is already booted changes what the NEXT launch boots.
FOUNDATION_EXPORT void IDEInstallArchLinux(void (^progressHandler)(double fraction, NSString *message),
                                           void (^completion)(BOOL success, NSString *message));

// Opens the existing Filesystems screen (install any catalog root, rename,
// delete, switch what boots next) as a modal with a Close button.  completion
// runs after it is dismissed.
FOUNDATION_EXPORT void IDEOpenBackendManager(void (^ _Nullable completion)(void));

// Opens the existing terminal as a full-screen modal with Close, Stop and
// Hide Keyboard buttons.
FOUNDATION_EXPORT void IDEOpenTerminal(void);

// Opens a half-height interactive terminal, starts a shell, and types `command`
// into it.  The person can keep using the shell after the command finishes, and
// Stop sends Ctrl-C.  completion runs after the sheet is dismissed.
FOUNDATION_EXPORT void IDEOpenTerminalCommand(NSString *command,
                                              void (^ _Nullable completion)(void));

// Opens the existing AOK Settings screen in a half-height sheet.
FOUNDATION_EXPORT void IDEOpenAOKSettings(void);

NS_ASSUME_NONNULL_END
