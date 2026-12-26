#import "Launcher.h"

static NSSwitch *preferenceSwitch(NSString *name, NSInteger tag, BOOL value) {
    NSSwitch *toggle = [NSSwitch new];
    toggle.tag = tag;
    toggle.state = value ? NSControlStateValueOn : NSControlStateValueOff;
    toggle.target = app;
    toggle.action = @selector(toggle:);
    [toggle setAccessibilityLabel:name];
    return toggle;
}

static Preferences *auxiliary(NSString *title, CGFloat w, CGFloat h) {
    Preferences *window = [[Preferences alloc] initWithContentRect:NSMakeRect(0, 0, w, h)
        styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable
        backing:NSBackingStoreBuffered defer:NO];
    window.title = title;
    window.releasedWhenClosed = NO;
    window.delegate = app;
    app.accepted = NO;
    return window;
}

static void present(Preferences *window) {
    [window center];
    [NSApp activate];
    [window makeKeyAndOrderFront:nil];
}

uint32_t bc_confirm(const uint8_t *title, size_t tl, const uint8_t *message, size_t ml, const uint8_t *verb, size_t vl, uint32_t destructive) {
    @autoreleasepool {
        app.confirming = YES;
        NSAlert *alert = [NSAlert new];
        alert.messageText = str(title, tl);
        alert.informativeText = str(message, ml);
        NSButton *accept = [alert addButtonWithTitle:str(verb, vl)];
        NSButton *cancel = [alert addButtonWithTitle:@"Cancel"];
        cancel.keyEquivalent = @"\e";
        if (destructive) {
            accept.hasDestructiveAction = YES;
            accept.keyEquivalent = @"";
        }
        [NSApp activate];
        alert.window.level = NSModalPanelWindowLevel;
        BOOL accepted = [alert runModal] == NSAlertFirstButtonReturn;
        if (app.shown) [app.window makeKeyAndOrderFront:nil];
        app.confirming = NO;
        return accepted;
    }
}

void bc_editor(const uint8_t *content, size_t len, uint32_t fresh) {
    @autoreleasepool {
        NSArray *names = @[@"Edit Note", @"New Note", @"Edit Snippet", @"New Snippet", @"Edit Quicklink", @"New Quicklink"];
        Preferences *window = auxiliary(names[MIN(fresh,5)], 604, 394);
        app.editor = window;
        window.styleMask |= NSWindowStyleMaskResizable;
        window.contentMinSize = NSMakeSize(476, 256);
        NSView *body = window.contentView;
        NSScrollView *area = [NSTextView scrollableTextView];
        area.frame = NSMakeRect(0, 54, 604, 340);
        area.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
        area.borderType = NSNoBorder;
        NSTextView *text = (NSTextView *)area.documentView;
        app.note = text;
        text.richText = NO;
        text.allowsUndo = YES;
        text.automaticQuoteSubstitutionEnabled = NO;
        text.automaticDashSubstitutionEnabled = NO;
        text.textContainerInset = NSMakeSize(18, 18);
        text.font = [NSFont systemFontOfSize:15];
        text.string = str(content, len);
        [text setAccessibilityLabel:fresh < 2 ? @"Note text" : @"Name, keyword and template"];
        [body addSubview:area];
        NSString *guide = fresh < 2 ? @"The first line is the title." : @"Name and keyword first, then your template.";
        NSTextField *hint = label(guide, NSMakeRect(18, 17, 350, 18), 12, NSFontWeightRegular, NSColor.secondaryLabelColor);
        [body addSubview:hint];
        NSButton *cancel = [NSButton buttonWithTitle:@"Cancel" target:window action:@selector(performClose:)];
        NSButton *save = [NSButton buttonWithTitle:fresh < 2 ? @"Save Note" : @"Save" target:app action:@selector(saveNote:)];
        cancel.frame = NSMakeRect(397, 10, 90, 32);
        save.frame = NSMakeRect(490, 10, 102, 32);
        cancel.autoresizingMask = save.autoresizingMask = NSViewMinXMargin;
        save.keyEquivalent = @"s";
        save.keyEquivalentModifierMask = NSEventModifierFlagCommand;
        window.save = save;
        [body addSubview:save];
        [body addSubview:cancel];
        [window makeFirstResponder:text];
        [text setSelectedRange:NSMakeRange(text.string.length, 0)];
        present(window);
    }
}

static void preferenceRow(NSView *body, CGFloat y, NSString *name, NSString *description, NSView *control) {
    CGFloat center = 418 - y;
    [body addSubview:label(name, NSMakeRect(24, center - (description ? 0 : 9), 260, 18), 13, NSFontWeightMedium, NSColor.labelColor)];
    if (description) {
        [body addSubview:label(description, NSMakeRect(24, center - 18, 350, 16), 12, NSFontWeightRegular, NSColor.secondaryLabelColor)];
    }
    NSSize size = control.intrinsicContentSize;
    if ([control isKindOfClass:NSTextField.class]) {
        size.width = 170;
        [(NSTextField *)control setAlignment:NSTextAlignmentRight];
    }
    control.frame = NSMakeRect(456 - size.width, round(center - size.height / 2), size.width, size.height);
    [body addSubview:control];
}

void bc_settings(uint32_t light, uint32_t glass, uint32_t history, uint32_t flags) {
    @autoreleasepool {
        Preferences *prefs = [[Preferences alloc] initWithContentRect:NSMakeRect(0, 0, 480, 418)
            styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable
            backing:NSBackingStoreBuffered defer:NO];
        prefs.releasedWhenClosed = NO;
        prefs.title = @"Bloodcast Settings";
        prefs.delegate = app;
        app.preferences = prefs;
        NSView *body = prefs.contentView;
        NSString *shortcut = flags & 8 ? @"⌃ ⌥ Space" : flags & 2 ? @"⌥ Space" : @"Not registered";
        NSTextField *key = label(shortcut, NSZeroRect, 13, NSFontWeightRegular, NSColor.secondaryLabelColor);
        preferenceRow(body, 30, @"Open Bloodcast", nil, key);
        NSPopUpButton *appearance = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
        [appearance addItemsWithTitles:@[@"Dark", @"Light"]];
        [appearance selectItemAtIndex:light ? 1 : 0];
        appearance.target = app;
        appearance.action = @selector(appearanceChanged:);
        [appearance setAccessibilityLabel:@"Launcher appearance"];
        preferenceRow(body, 74, @"Launcher appearance", nil, appearance);
        NSSwitch *transparency = preferenceSwitch(@"Translucent background", 18, glass);
        BOOL reduced = NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceTransparency;
        transparency.enabled = !reduced;
        preferenceRow(body, 128, @"Translucent background", reduced ? @"Reduce Transparency is on in System Settings." : @"Show the desktop through the launcher.", transparency);
        preferenceRow(body, 188, @"Clipboard history", (flags & 32) ? @"Encrypted on disk. Turning off clears saved entries." : @"Text, images and file references in memory.", preferenceSwitch(@"Clipboard history", 17, history));
        for (NSNumber *y in @[@190, @318]) {
            NSBox *rule = [[NSBox alloc] initWithFrame:NSMakeRect(24, y.doubleValue, 432, 1)];
            rule.boxType = NSBoxSeparator;
            [body addSubview:rule];
        }
        NSButton *open = [NSButton buttonWithTitle:@"Open Folder…" target:app action:@selector(button:)];
        open.tag = 19;
        preferenceRow(body, 262, @"Raycast extensions", (flags & 256) ? @"Turning off hides them and removes about 160 MB." : @"Adds the Store. Downloads about 35 MB.", preferenceSwitch(@"Raycast extensions", 39, flags & 256));
        preferenceRow(body, 322, @"Extensions folder", nil, open);
        NSButton *refresh = [NSButton buttonWithTitle:@"Refresh" target:app action:@selector(button:)];
        refresh.tag = 20;
        preferenceRow(body, 372, @"Applications and extensions", nil, refresh);
        [prefs center];
        [NSApp activate];
        [prefs makeKeyAndOrderFront:nil];
    }
}
