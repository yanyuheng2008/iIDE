//
//  IDEHost.m
//  AOK-Workstation IDE
//

#import "IDEHost.h"

#import "../AboutViewController.h"
#import "../AppGroup.h"
#import "../GuestCommandRunner.h"
#import "../Roots.h"
#import "../RootsTableViewController.h"
#import "../SceneDelegate.h"
#import "../TerminalViewController.h"

static NSString *const kIDEEnabledDefaultsKey = @"ISHIDEEnabled";
static NSString *const kIDEArchChoiceIdentifier = @"archlinuxarm64";
static NSString *const kIDEArchImportName = @"iIDE-Arch";

#pragma mark - Presenters

// A navigation controller whose close button dismisses the whole modal.  Used
// for the two screens borrowed from Workspace mode (Terminal and Filesystems),
// so both feel like a drawer destination rather than a second app.
@interface IDECloseNavigationController : UINavigationController
@property (nonatomic, copy, nullable) void (^onDismiss)(void);
@end

@implementation IDECloseNavigationController

- (void)ideClose:(__unused id)sender {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    UIBarButtonItem *close = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose
                                                                           target:self
                                                                           action:@selector(ideClose:)];
    self.topViewController.navigationItem.leftBarButtonItem = close;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if (self.topViewController.navigationItem.leftBarButtonItem == nil) {
        self.topViewController.navigationItem.leftBarButtonItem =
            [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose
                                                          target:self
                                                          action:@selector(ideClose:)];
    }
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if (!self.isBeingDismissed && self.presentingViewController != nil)
        return;
    void (^completion)(void) = self.onDismiss;
    self.onDismiss = nil;
    if (completion != nil)
        completion();
}

@end

// Terminal modal with two extra controls: Stop sends Ctrl-C to the live shell
// (the environment manager and Run both use this), and Hide Keyboard
// resigns the terminal's first responder without closing the session.
@interface IDETerminalNavigationController : IDECloseNavigationController
@property (nonatomic, weak) TerminalViewController *terminalViewController;
@end

@implementation IDETerminalNavigationController

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if (self.topViewController.navigationItem.rightBarButtonItems.count != 0)
        return;
    UIBarButtonItem *stop = [[UIBarButtonItem alloc] initWithTitle:NSLocalizedString(@"Stop", @"Terminal button: send Ctrl-C")
                                                            style:UIBarButtonItemStylePlain
                                                           target:self
                                                           action:@selector(stopCommand:)];
    UIBarButtonItem *keyboard = [[UIBarButtonItem alloc] initWithTitle:NSLocalizedString(@"Hide Keyboard", @"Terminal button: dismiss the keyboard")
                                                                 style:UIBarButtonItemStylePlain
                                                                target:self
                                                                action:@selector(hideKeyboard:)];
    self.topViewController.navigationItem.rightBarButtonItems = @[stop, keyboard];
}

- (void)stopCommand:(__unused id)sender {
    Terminal *terminal = self.terminalViewController.sessionTerminal;
    if (terminal == nil)
        return;
    const char interrupt = 0x03; // Ctrl-C
    [terminal sendInput:[NSData dataWithBytes:&interrupt length:1]];
}

- (void)hideKeyboard:(__unused id)sender {
    [self.terminalViewController.view endEditing:YES];
}

@end

// A category method gives the existing Settings navigation controller a close
// button without changing the controller class it is built by AboutViewController.
@interface UINavigationController (IDECloseSettings)
- (void)ideDismissSettings:(__unused id)sender;
@end

@implementation UINavigationController (IDECloseSettings)
- (void)ideDismissSettings:(__unused id)sender {
    [self dismissViewControllerAnimated:YES completion:nil];
}
@end

static UIViewController * _Nullable IDEPresenter(void) {
    UIViewController *presenter = ISHActivePresentationViewController();
    if (presenter == nil)
        NSLog(@"IDE: no active view controller to present from");
    return presenter;
}

#pragma mark - Startup switch

BOOL ISHIDEShouldLaunchAsDefault(void) {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if ([defaults objectForKey:kIDEEnabledDefaultsKey] == nil)
        return YES;
    return [defaults boolForKey:kIDEEnabledDefaultsKey];
}

UIViewController *ISHIDEMakeRootViewController(void) {
    Class controllerClass = NSClassFromString(@"ISHIDERootViewController");
    if (controllerClass == Nil) {
        // The Swift class should always be linked into this target.  Failing
        // into the existing terminal is much better than a blank window if a
        // future build accidentally drops the file from the Sources phase.
        NSLog(@"IDE: ISHIDERootViewController is not linked; falling back to the terminal");
        UIViewController *viewController = [[UIStoryboard storyboardWithName:@"Terminal" bundle:nil] instantiateInitialViewController];
        return viewController ?: [UIViewController new];
    }
    return [[controllerClass alloc] init];
}

#pragma mark - Projects

static NSURL *IDEProjectsDirectoryURL(void) {
    NSURL *container = ContainerURL();
    if (container == nil) {
        container = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory
                                                        inDomains:NSUserDomainMask].firstObject;
    }
    if (container == nil)
        return nil;
    NSURL *directory = [[container URLByAppendingPathComponent:@"AOK" isDirectory:YES]
                        URLByAppendingPathComponent:@"persist" isDirectory:YES];
    directory = [directory URLByAppendingPathComponent:@"ide" isDirectory:YES];
    NSError *error = nil;
    if (![NSFileManager.defaultManager createDirectoryAtURL:directory
                               withIntermediateDirectories:YES
                                                attributes:nil
                                                     error:&error]) {
        NSLog(@"IDE: could not create projects directory %@: %@", directory.path, error);
        return nil;
    }
    return directory;
}

NSString *IDEProjectsDirectoryPath(void) {
    NSURL *directory = IDEProjectsDirectoryURL();
    return directory.path ?: NSTemporaryDirectory();
}

NSString *IDEProjectGuestPath(NSString *projectName) {
    return [@"/AOK/persist/ide" stringByAppendingPathComponent:projectName ?: @"iIDE"];
}

#pragma mark - Backend

static NSString *IDECurrentBackendRootName(void) {
    Roots *roots = Roots.instance;
    return roots.bootedRoot ?: roots.defaultRoot;
}

BOOL IDEHasBackend(void) {
    return Roots.instance.roots.count > 0;
}

NSString *IDECurrentBackendName(void) {
    NSString *name = IDECurrentBackendRootName();
    if (name.length == 0)
        return NSLocalizedString(@"No backend installed", @"IDE status: no filesystem installed");
    return name;
}

NSString *IDECurrentBackendABIName(void) {
    NSString *name = IDECurrentBackendRootName();
    if (name.length == 0)
        return @"";
    NSString *abi = [Roots.instance guestABIForRootNamed:name];
    return abi.length != 0 ? abi : @"unknown";
}

BOOL IDECurrentBackendIsArch(void) {
    NSString *name = IDECurrentBackendRootName();
    return [name hasPrefix:@"iIDE-Arch"] || [name hasPrefix:@"ArchLinuxARM"];
}

static dispatch_queue_t IDEArchFixQueue(void) {
    static dispatch_queue_t queue;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        queue = dispatch_queue_create("com.lyann.iide.arch-fix", DISPATCH_QUEUE_SERIAL);
    });
    return queue;
}

static BOOL IDEArchFixHasRun = NO;

void IDEEnsureArchPacmanFixed(BOOL force,
                              void (^completion)(BOOL success, NSString *message)) {
    dispatch_async(IDEArchFixQueue(), ^{
        if (!force && IDEArchFixHasRun) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion != nil)
                    completion(YES, NSLocalizedString(@"pacman was already prepared this launch.", @"Arch fix already run"));
            });
            return;
        }
        if (!IDECurrentBackendIsArch()) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion != nil)
                    completion(YES, NSLocalizedString(@"The current backend is not Arch Linux ARM; no pacman fix is needed.", @"Arch fix skipped because backend is not Arch"));
            });
            return;
        }

        IDEArchFixHasRun = YES;
        __block BOOL success = NO;
        __block NSString *output = @"";
        __block NSString *failureReason = nil;
        dispatch_semaphore_t semaphore = dispatch_semaphore_create(0);
        [ISHGuestCommandRunner runCommand:@"sh /AOK/fixes/arch/fix-pacman.sh"
                          timeoutSeconds:900
                              completion:^(ISHGuestCommandOutcome *outcome) {
            success = outcome.launched && outcome.exited && outcome.exitCode == 0;
            output = outcome.output ?: @"";
            failureReason = outcome.failureReason;
            dispatch_semaphore_signal(semaphore);
        }];
        dispatch_semaphore_wait(semaphore, DISPATCH_TIME_FOREVER);

        NSString *message;
        if (success) {
            message = NSLocalizedString(@"pacman was prepared successfully.", @"Arch fix success");
        } else if (failureReason.length != 0) {
            message = failureReason;
        } else if (output.length != 0) {
            message = output;
        } else {
            message = NSLocalizedString(@"The pacman fix did not finish successfully.", @"Arch fix failure");
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion != nil)
                completion(success, message);
        });
    });
}

#pragma mark - Commands

void IDERunGuestCommand(NSString *command,
                        NSInteger timeoutSeconds,
                        void (^completion)(NSString *output, BOOL ok, NSString *status)) {
    if (completion == nil)
        return;
    [ISHGuestCommandRunner runCommand:command timeoutSeconds:timeoutSeconds completion:^(ISHGuestCommandOutcome *outcome) {
        NSString *status;
        BOOL ok = NO;
        if (outcome.failureReason.length != 0) {
            status = outcome.failureReason;
        } else if (outcome.timedOut) {
            status = NSLocalizedString(@"Timed out", @"IDE run status: command timed out");
        } else if (!outcome.exited && outcome.termSignal != 0) {
            status = [NSString stringWithFormat:NSLocalizedString(@"Killed by signal %d", @"IDE run status: signal; %d is a signal number"), outcome.termSignal];
        } else if (outcome.exited) {
            ok = outcome.exitCode == 0;
            status = [NSString stringWithFormat:NSLocalizedString(@"Exited with status %d", @"IDE run status: exit status; %d is an exit code"), outcome.exitCode];
        } else {
            status = NSLocalizedString(@"Exit status unknown", @"IDE run status: unknown exit status");
        }
        if (outcome.truncated)
            status = [status stringByAppendingFormat:@" — %@", NSLocalizedString(@"output truncated", @"IDE run status: output was cut at the size cap")];
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(outcome.output ?: @"", ok, status);
        });
    }];
}

#pragma mark - Default backend installer

@interface IDEInstallProgressReporter : NSObject <ProgressReporter>
@property (atomic) BOOL cancelled;
@property (nonatomic, copy) void (^progressHandler)(double fraction, NSString *message);
@end

@implementation IDEInstallProgressReporter

- (void)updateProgress:(double)progressFraction message:(NSString *)progressMessage {
    void (^handler)(double, NSString *) = self.progressHandler;
    if (handler == nil)
        return;
    dispatch_async(dispatch_get_main_queue(), ^{
        handler(progressFraction, progressMessage ?: @"");
    });
}

- (BOOL)shouldCancel {
    return self.cancelled;
}

@end

// One serial queue for every import: the auto-start import, the Backend sheet's
// button and a Terminal tap that arrives while the first import is still
// running all wait for one another instead of unpacking the same image twice.
static dispatch_queue_t IDEBackendInstallQueue(void) {
    static dispatch_queue_t queue;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        queue = dispatch_queue_create("com.lyann.iide.backend-install", DISPATCH_QUEUE_SERIAL);
    });
    return queue;
}

static BOOL IDEInstallArchOnQueue(IDEInstallProgressReporter *reporter,
                                  NSString **outInstalledName,
                                  NSError **outError) {
    NSArray<NSString *> *before = Roots.instance.roots.array ?: @[];
    NSError *error = nil;
    BOOL success = [Roots.instance importBundledRootChoice:kIDEArchChoiceIdentifier
                                                     error:&error
                                          progressReporter:reporter];
    if (!success) {
        if (outError != NULL)
            *outError = error;
        return NO;
    }
    NSString *installedName = nil;
    NSMutableArray<NSString *> *added = [Roots.instance.roots.array mutableCopy] ?: [NSMutableArray array];
    [added removeObjectsInArray:before];
    installedName = added.lastObject;
    if (installedName.length == 0) {
        for (NSString *name in Roots.instance.roots) {
            if ([name isEqualToString:kIDEArchImportName] ||
                [name hasPrefix:[kIDEArchImportName stringByAppendingString:@"_"]]) {
                installedName = name;
                break;
            }
        }
    }
    if (outInstalledName != NULL)
        *outInstalledName = installedName;
    return YES;
}

static NSString *IDEArchInstallMessage(BOOL success, NSString *installedName, NSError *error) {
    if (success) {
        if (installedName.length != 0) {
            return [NSString stringWithFormat:
                NSLocalizedString(@"%@ is installed and set to boot next. Quit and reopen the app to use it as the backend.", @"IDE Arch install success; %@ is a filesystem name"),
                installedName];
        }
        return NSLocalizedString(@"Arch Linux ARM is installed and set to boot next.", @"IDE Arch install success without a name");
    }
    return error.localizedDescription.length != 0
        ? error.localizedDescription
        : NSLocalizedString(@"The Arch Linux ARM image could not be installed.", @"IDE Arch install failure");
}

static void IDEInstallArchLinuxOnQueue(void (^progressHandler)(double fraction, NSString *message),
                                       void (^completion)(BOOL success, NSString *message)) {
    IDEInstallProgressReporter *reporter = [IDEInstallProgressReporter new];
    reporter.progressHandler = progressHandler;
    NSString *installedName = nil;
    NSError *error = nil;
    BOOL success = IDEInstallArchOnQueue(reporter, &installedName, &error);
    NSString *message = IDEArchInstallMessage(success, installedName, error);
    dispatch_async(dispatch_get_main_queue(), ^{
        if (success && installedName.length != 0)
            Roots.instance.defaultRoot = installedName;
        if (completion != nil)
            completion(success, message);
    });
}

void IDEInstallArchLinux(void (^progressHandler)(double fraction, NSString *message),
                         void (^completion)(BOOL success, NSString *message)) {
    dispatch_async(IDEBackendInstallQueue(), ^{
        IDEInstallArchLinuxOnQueue(progressHandler, completion);
    });
}

void IDEEnsureDefaultBackendInstalled(void (^progressHandler)(double fraction, NSString *message),
                                      void (^completion)(BOOL success, NSString *message)) {
    dispatch_async(IDEBackendInstallQueue(), ^{
        if (Roots.instance.roots.count > 0) {
            NSString *name = IDECurrentBackendName();
            NSString *message = [NSString stringWithFormat:
                NSLocalizedString(@"Using existing backend %@.", @"IDE backend already present; %@ is a filesystem name"),
                name];
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion != nil)
                    completion(YES, message);
            });
            return;
        }
        IDEInstallArchLinuxOnQueue(progressHandler, completion);
    });
}

#pragma mark - Borrowed screens

void IDEOpenBackendManager(void (^completion)(void)) {
    UIViewController *presenter = IDEPresenter();
    if (presenter == nil) {
        if (completion != nil)
            completion();
        return;
    }
    UIViewController *rootsViewController = [[UIStoryboard storyboardWithName:@"Roots" bundle:nil] instantiateInitialViewController];
    if (rootsViewController == nil) {
        if (completion != nil)
            completion();
        return;
    }
    IDECloseNavigationController *navigationController =
        [[IDECloseNavigationController alloc] initWithRootViewController:rootsViewController];
    navigationController.onDismiss = completion;
    navigationController.modalPresentationStyle = UIModalPresentationFullScreen;
    [presenter presentViewController:navigationController animated:YES completion:nil];
}

static void IDESendCommandWhenReady(TerminalViewController *terminal, NSString *command, NSInteger attempts) {
    if (terminal.sessionPid > 0 && terminal.sessionTerminal != nil) {
        // The shell is alive; give it a moment to print its prompt, then type
        // the command exactly as if the person had typed it.  tty input is
        // buffered, so even an early write is not lost.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            NSString *line = [command stringByAppendingString:@"\n"];
            [terminal.sessionTerminal sendInput:[line dataUsingEncoding:NSUTF8StringEncoding]];
        });
        return;
    }
    if (attempts <= 0)
        return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        IDESendCommandWhenReady(terminal, command, attempts - 1);
    });
}

static void IDEPresentTerminalWithCommand(UIViewController *presenter,
                                          NSString *command,
                                          BOOL halfSheet,
                                          void (^completion)(void)) {
    UIViewController *controller = [[UIStoryboard storyboardWithName:@"Terminal" bundle:nil] instantiateInitialViewController];
    if (![controller isKindOfClass:TerminalViewController.class])
        return;
    TerminalViewController *terminal = (TerminalViewController *) controller;

    IDETerminalNavigationController *navigationController =
        [[IDETerminalNavigationController alloc] initWithRootViewController:terminal];
    navigationController.terminalViewController = terminal;
    navigationController.onDismiss = completion;
    navigationController.modalPresentationStyle = halfSheet ? UIModalPresentationPageSheet : UIModalPresentationFullScreen;
    if (@available(iOS 15.0, *)) {
        if (halfSheet) {
            navigationController.sheetPresentationController.detents = @[
                [UISheetPresentationControllerDetent mediumDetent],
                [UISheetPresentationControllerDetent largeDetent],
            ];
            navigationController.sheetPresentationController.prefersGrabberVisible = YES;
        }
    }

    [presenter presentViewController:navigationController animated:YES completion:^{
        // TerminalViewController does NOT start a session in viewDidLoad when
        // it is presented directly (the full-screen path in SceneDelegate does
        // this itself).  Without this call the startup overlay sat on screen
        // for ever: boot had happened, but no shell had been asked for.
        [terminal startNewSession];
        if (command.length != 0)
            IDESendCommandWhenReady(terminal, command, 240);
    }];
}

static void IDEPresentTerminal(UIViewController *presenter) {
    IDEPresentTerminalWithCommand(presenter, nil, NO, nil);
}

void IDEOpenTerminalCommand(NSString *command, void (^completion)(void)) {
    UIViewController *presenter = IDEPresenter();
    if (presenter == nil) {
        if (completion != nil)
            completion();
        return;
    }
    if (!IDEHasBackend()) {
        // Very early first-run tap: prepare the bundled root first, then open
        // the command terminal.  The normal path imports automatically before
        // the person can reach here.
        UIAlertController *wait = [UIAlertController alertControllerWithTitle:NSLocalizedString(@"Preparing iIDE", @"Terminal first-run preparation title")
                                                                      message:NSLocalizedString(@"Installing the bundled Arch Linux ARM filesystem…", @"Terminal first-run preparation message")
                                                               preferredStyle:UIAlertControllerStyleAlert];
        [presenter presentViewController:wait animated:YES completion:^{
            IDEEnsureDefaultBackendInstalled(nil, ^(BOOL success, NSString *message) {
                [wait dismissViewControllerAnimated:YES completion:^{
                    if (success && IDEHasBackend()) {
                        IDEOpenTerminalCommand(command, completion);
                    } else if (completion != nil) {
                        completion();
                    }
                }];
            });
        }];
        return;
    }
    IDEPresentTerminalWithCommand(presenter, command, YES, completion);
}

void IDEOpenAOKSettings(void) {
    UIViewController *presenter = IDEPresenter();
    if (presenter == nil)
        return;
    UINavigationController *settings = ISHCreateAboutNavigationController(NO, NO);
    settings.topViewController.navigationItem.leftBarButtonItem =
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose
                                                      target:settings
                                                      action:@selector(ideDismissSettings:)];
    settings.modalPresentationStyle = UIModalPresentationPageSheet;
    if (@available(iOS 15.0, *)) {
        settings.sheetPresentationController.detents = @[
            [UISheetPresentationControllerDetent mediumDetent],
            [UISheetPresentationControllerDetent largeDetent],
        ];
        settings.sheetPresentationController.prefersGrabberVisible = YES;
    }
    [presenter presentViewController:settings animated:YES completion:nil];
}
