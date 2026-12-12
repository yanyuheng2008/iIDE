//
//  IDEHost.m
//  AOK-Workstation IDE
//

#import "IDEHost.h"

#import "../AppGroup.h"
#import "../GuestCommandRunner.h"
#import "../Roots.h"
#import "../RootsTableViewController.h"
#import "../SceneDelegate.h"
#import "../TerminalViewController.h"

static NSString *const kIDEEnabledDefaultsKey = @"ISHIDEEnabled";
static NSString *const kIDEArchChoiceIdentifier = @"archlinuxarm64";
static NSString *const kIDEArchImportName = @"ArchLinuxARM";

#pragma mark - Presenters

// A navigation controller whose close button dismisses the whole modal.  Used
// for the two screens borrowed from Workspace mode (Terminal and Filesystems),
// so both feel like a drawer destination rather than a second app.
@interface IDECloseNavigationController : UINavigationController
@property (nonatomic, copy, nullable) void (^onDismiss)(void);
@end

@implementation IDECloseNavigationController

- (void)viewDidLoad {
    [super viewDidLoad];
    UIBarButtonItem *close = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose
                                                                           target:self
                                                                           action:@selector(ideClose:)];
    self.topViewController.navigationItem.leftBarButtonItem = close;
}

- (void)ideClose:(__unused id)sender {
    [self dismissViewControllerAnimated:YES completion:nil];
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
    return [@"/AOK/persist/ide" stringByAppendingPathComponent:projectName ?: @"AOKIDE"];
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

#pragma mark - Arch installer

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

void IDEInstallArchLinux(void (^progressHandler)(double fraction, NSString *message),
                         void (^completion)(BOOL success, NSString *message)) {
    IDEInstallProgressReporter *reporter = [IDEInstallProgressReporter new];
    reporter.progressHandler = progressHandler;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSArray<NSString *> *before = Roots.instance.roots.array ?: @[];
        NSError *error = nil;
        BOOL success = [Roots.instance importBundledRootChoice:kIDEArchChoiceIdentifier
                                                         error:&error
                                              progressReporter:reporter];
        NSString *installedName = nil;
        if (success) {
            NSMutableArray<NSString *> *added = [Roots.instance.roots.array mutableCopy] ?: [NSMutableArray array];
            [added removeObjectsInArray:before];
            installedName = added.lastObject;
            if (installedName.length == 0) {
                // Reinstalling Arch when one is already present adds a "_2"
                // root; otherwise pick the canonical name so the default does
                // not remain some unrelated distribution.
                for (NSString *name in Roots.instance.roots) {
                    if ([name isEqualToString:kIDEArchImportName] ||
                        [name hasPrefix:[kIDEArchImportName stringByAppendingString:@"_"]]) {
                        installedName = name;
                        break;
                    }
                }
            }
        }
        NSString *message;
        if (success) {
            if (installedName.length != 0) {
                message = [NSString stringWithFormat:
                    NSLocalizedString(@"%@ is installed and set to boot next. Quit and reopen the app to use it as the backend.", @"IDE Arch install success; %@ is a filesystem name"),
                    installedName];
            } else {
                message = NSLocalizedString(@"Arch Linux ARM is installed and set to boot next.", @"IDE Arch install success without a name");
            }
        } else {
            message = error.localizedDescription.length != 0
                ? error.localizedDescription
                : NSLocalizedString(@"The Arch Linux ARM image could not be installed.", @"IDE Arch install failure");
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (success && installedName.length != 0)
                Roots.instance.defaultRoot = installedName;
            if (completion != nil)
                completion(success, message);
        });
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

void IDEOpenTerminal(void) {
    UIViewController *presenter = IDEPresenter();
    if (presenter == nil)
        return;
    UIViewController *terminal = [[UIStoryboard storyboardWithName:@"Terminal" bundle:nil] instantiateInitialViewController];
    if (terminal == nil)
        return;
    IDECloseNavigationController *navigationController =
        [[IDECloseNavigationController alloc] initWithRootViewController:terminal];
    navigationController.modalPresentationStyle = UIModalPresentationFullScreen;
    [presenter presentViewController:navigationController animated:YES completion:nil];
}
