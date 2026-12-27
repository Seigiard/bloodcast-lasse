#import "Launcher.h"
#import <AuthenticationServices/AuthenticationServices.h>

@interface SignIn : NSObject <ASWebAuthenticationPresentationContextProviding>
@property ASWebAuthenticationSession *session;
@end
@implementation SignIn
- (ASPresentationAnchor)presentationAnchorForWebAuthenticationSession:(ASWebAuthenticationSession *)session { return app.window; }
@end

static SignIn *signIn;

static void answer(NSString *address) { [app.events addObject:@[@49, address]]; }

// Catches the redirect for this sign-in only, so Raycast keeps its own links when both are installed.
void bc_sign_in(const uint8_t *url, size_t len, const uint8_t *scheme, size_t scheme_len) {
    @autoreleasepool {
        ASWebAuthenticationSession *old = signIn.session;
        signIn.session = nil;
        [old cancel];
        if (!len) return;
        NSURL *page = [NSURL URLWithString:str(url, len)];
        if (![page.scheme isEqual:@"https"]) { answer(@""); return; }
        if (!signIn) signIn = [SignIn new];
        __block __weak ASWebAuthenticationSession *current;
        ASWebAuthenticationSession *session = [[ASWebAuthenticationSession alloc] initWithURL:page callbackURLScheme:str(scheme, scheme_len)
            completionHandler:^(NSURL *reply, __unused NSError *error) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (!current || signIn.session != current) return;
                    signIn.session = nil;
                    answer(reply.absoluteString ?: @"");
                });
            }];
        current = session;
        session.presentationContextProvider = signIn;
        signIn.session = session;
        [NSApp activate];
        if (![session start]) {
            signIn.session = nil;
            answer(@"");
        }
    }
}
