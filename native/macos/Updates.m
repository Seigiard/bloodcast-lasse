#import "Launcher.h"

// Release builds bundle Sparkle. It is loaded at runtime so source builds don't need it.
@protocol Updater
- (instancetype)initWithStartingUpdater:(BOOL)start updaterDelegate:(id)updaterDelegate userDriverDelegate:(id)userDriverDelegate;
- (void)checkForUpdates:(id)sender;
@end

@interface UpdateReminder : NSObject
@property(readonly) BOOL supportsGentleScheduledUpdateReminders;
@end

static id<Updater> updater;
static UpdateReminder *reminder;

@implementation UpdateReminder
- (BOOL)supportsGentleScheduledUpdateReminders { return YES; }
- (BOOL)standardUserDriverShouldHandleShowingScheduledUpdate:(id)update andInImmediateFocus:(BOOL)focused { return focused; }
- (void)standardUserDriverWillHandleShowingUpdate:(BOOL)shown forUpdate:(id)update state:(id)state {
    if (!shown) app.availableVersion = [update valueForKey:@"displayVersionString"];
    showUpdateBadge();
}
- (void)standardUserDriverWillFinishUpdateSession {
    app.availableVersion = nil;
    showUpdateBadge();
}
@end

BOOL startUpdater(void) {
    NSString *path = [NSBundle.mainBundle.privateFrameworksPath stringByAppendingPathComponent:@"Sparkle.framework"];
    if (![[NSBundle bundleWithPath:path] load]) return NO;
    reminder = [UpdateReminder new];
    updater = [(id<Updater>)[NSClassFromString(@"SPUStandardUpdaterController") alloc] initWithStartingUpdater:YES updaterDelegate:nil userDriverDelegate:reminder];
    return updater != nil;
}

uint32_t bc_update(void) {
    @autoreleasepool {
        if (!updater) return 0;
        [NSApp activate];
        [updater checkForUpdates:nil];
        return 1;
    }
}
