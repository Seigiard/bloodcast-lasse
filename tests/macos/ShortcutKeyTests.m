#import <Cocoa/Cocoa.h>
#import <Carbon/Carbon.h>
#import "../../native/macos/ShortcutKey.h"

// NSEvent uses the active input source. Translate against a named layout without switching it.
@interface LayoutEvent : NSObject
@property NSData *layout;
@property unsigned short keyCode;
@property NSEventModifierFlags modifierFlags;
@end

@implementation LayoutEvent
- (NSString *)charactersByApplyingModifiers:(NSEventModifierFlags)flags {
    UInt32 dead = 0;
    UniChar chars[8];
    UniCharCount length = 0;
    UInt32 modifiers = (flags & NSEventModifierFlagCommand ? cmdKey : 0) | (flags & NSEventModifierFlagShift ? shiftKey : 0) |
                       (flags & NSEventModifierFlagControl ? controlKey : 0) | (flags & NSEventModifierFlagOption ? optionKey : 0);
    OSStatus result = UCKeyTranslate(_layout.bytes, _keyCode, kUCKeyActionDown, modifiers >> 8,
                                     LMGetKbdType(), kUCKeyTranslateNoDeadKeysMask,
                                     &dead, 8, &length, chars);
    if (result != noErr) return nil;
    return [NSString stringWithCharacters:chars length:length];
}
- (NSString *)charactersIgnoringModifiers { return [self charactersByApplyingModifiers:0]; }
@end

static void expectShortcut(NSString *layout, unsigned short code, NSEventModifierFlags flags, NSString *expected) {
    // #given
    NSString *sourceID = [@"com.apple.keylayout." stringByAppendingString:layout];
    NSDictionary *filter = @{(__bridge NSString *)kTISPropertyInputSourceID: sourceID};
    NSArray *sources = CFBridgingRelease(TISCreateInputSourceList((__bridge CFDictionaryRef)filter, true));
    LayoutEvent *event = [LayoutEvent new];
    if (sources.count) {
        event.layout = (__bridge NSData *)TISGetInputSourceProperty((__bridge TISInputSourceRef)sources.firstObject,
                                                                     kTISPropertyUnicodeKeyLayoutData);
    }
    if (!event.layout.length) { NSLog(@"Missing layout %@", sourceID); exit(1); }
    event.keyCode = code;
    event.modifierFlags = flags;

    // #when
    NSString *key = shortcutKey((NSEvent *)event);

    // #then
    if (![key isEqual:expected]) {
        NSLog(@"%@ key %hu flags %lu produced %@, expected %@", layout, code, (unsigned long)flags, key, expected);
        exit(1);
    }
}

int main(void) {
    @autoreleasepool {
        NSEventModifierFlags cmd = NSEventModifierFlagCommand;
        expectShortcut(@"Russian", kVK_ANSI_K, cmd, @"k");
        expectShortcut(@"Russian", kVK_ANSI_K, NSEventModifierFlagControl, @"л");
        expectShortcut(@"Russian", kVK_ANSI_Comma, cmd, @",");
        expectShortcut(@"Ukrainian", kVK_ANSI_K, cmd, @"k");
        expectShortcut(@"French", kVK_ANSI_Q, cmd, @"a");
        expectShortcut(@"German", kVK_ANSI_Z, cmd, @"y");
        expectShortcut(@"Dvorak", kVK_ANSI_K, cmd, @"t");
        expectShortcut(@"Dvorak", kVK_ANSI_V, cmd, @"k");
        expectShortcut(@"DVORAK-QWERTYCMD", kVK_ANSI_K, cmd, @"k");
    }
}
