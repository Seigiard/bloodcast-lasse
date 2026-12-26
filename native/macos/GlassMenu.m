#import "Launcher.h"

@interface GlassMenu ()
@property NSArray<NSMenuItem *> *items;
@property NSMutableArray<NSButton *> *buttons;
@property NSInteger current;
@property NSString *prefix;
@property NSTimeInterval lastKey;
@end

@implementation GlassMenu
- (BOOL)canBecomeKeyWindow { return NO; }
- (void)focusItem:(NSInteger)index scroll:(BOOL)scroll {
    if (_current >= 0 && _current != index) shade(_buttons[_current], _buttons[_current].layer, 0);
    _current = index;
    NSButton *row = _buttons[index];
    shade(row, row.layer, 0.13);
    if (scroll) [row scrollRectToVisible:row.bounds];
}
- (BOOL)handleKey:(NSEvent *)event {
    NSInteger count = _items.count;
    if (event.modifierFlags & NSEventModifierFlagCommand) {
        if (event.keyCode != kVK_ANSI_P && event.keyCode != kVK_ANSI_K) [NSApp sendEvent:event];
        return NO;
    }
    switch (event.keyCode) {
        case kVK_Escape: return NO;
        case kVK_Return: case kVK_ANSI_KeypadEnter: case kVK_Space:
            emit((uint32_t)_items[_current].tag);
            return NO;
        case kVK_UpArrow: [self focusItem:(_current + count - 1) % count scroll:YES]; break;
        case kVK_Tab: case kVK_DownArrow: [self focusItem:(_current + 1) % count scroll:YES]; break;
        case kVK_Home: [self focusItem:0 scroll:YES]; break;
        case kVK_End: [self focusItem:count - 1 scroll:YES]; break;
        default: {
            NSString *key = event.charactersIgnoringModifiers.lowercaseString;
            if (!key.length) break;
            _prefix = event.timestamp - _lastKey < 0.65 && _prefix ? [_prefix stringByAppendingString:key] : key;
            _lastKey = event.timestamp;
            for (NSInteger i = 0; i < count; i++) {
                if ([_items[i].title.lowercaseString hasPrefix:_prefix]) {
                    [self focusItem:i scroll:YES];
                    break;
                }
            }
        }
    }
    return YES;
}
- (void)present:(NSMenu *)menu from:(NSButton *)anchor {
    BOOL leading = anchor == app.launcherMenu, above = leading || anchor == app.actions;
    _items = menu.itemArray;
    _buttons = [NSMutableArray new];
    _current = -1;
    NSInteger checked = 0;
    CGFloat width = above ? 232 : 188, rowHeight = 30;
    NSFont *font = [NSFont systemFontOfSize:13];
    for (NSMenuItem *item in _items)
        width = MAX(width, MIN(380, ceil([item.title sizeWithAttributes:@{NSFontAttributeName:font}].width) + 60));
    CGFloat contentHeight = _items.count * rowHeight;
    CGFloat height = MIN(contentHeight, 12 * rowHeight) + 12;
    NSRect buttonFrame = [anchor convertRect:anchor.bounds toView:nil];
    NSRect frame = NSMakeRect(NSMaxX(buttonFrame) - width, NSMinY(buttonFrame) - 6, width, height);
    if (above) frame.origin = NSMakePoint(leading ? pillMargin : panelWidth - pillMargin - width, pillHeight + 2 * pillMargin);
    if (!above) frame.origin.y -= height;
    [self setFrame:[app.window convertRectToScreen:frame] display:NO];
    self.appearance = app.window.appearance;
    self.backgroundColor = NSColor.clearColor;
    self.opaque = NO;
    self.hasShadow = YES;
    self.hidesOnDeactivate = NO;
    self.acceptsMouseMovedEvents = YES;
    self.animationBehavior = NSWindowAnimationBehaviorNone;
    self.releasedWhenClosed = NO;
    NSGlassEffectView *surface = [[NSGlassEffectView alloc] initWithFrame:NSMakeRect(0, 0, width, height)];
    surface.style = NSGlassEffectViewStyleRegular;
    surface.cornerRadius = 18;
    NSView *content = [[NSView alloc] initWithFrame:surface.bounds];
    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSInsetRect(content.bounds, 6, 6)];
    scroll.drawsBackground = NO;
    scroll.scrollerStyle = NSScrollerStyleOverlay;
    scroll.hasVerticalScroller = contentHeight > scroll.frame.size.height;
    scroll.verticalScroller.controlSize = NSControlSizeSmall;
    scroll.autohidesScrollers = YES;
    NSView *list = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, scroll.contentSize.width, contentHeight)];
    for (NSMenuItem *item in _items) {
        NSInteger i = _buttons.count;
        NSButton *button = [NSButton buttonWithTitle:@"" target:app action:@selector(button:)];
        button.frame = NSMakeRect(0, contentHeight - (i + 1) * rowHeight, list.frame.size.width, rowHeight);
        button.tag = item.tag;
        button.bordered = NO;
        button.wantsLayer = YES;
        button.layer.cornerRadius = 11;
        [button setAccessibilityLabel:item.title];
        CGFloat inset = above ? 10 : 27;
        [button addSubview:label(item.title, NSMakeRect(inset, 6, button.frame.size.width - inset - (above ? 42 : 10), 18), 13, NSFontWeightRegular, NSColor.labelColor)];
        if (item.state == NSControlStateValueOn) {
            checked = i;
            [button setAccessibilitySelected:YES];
            [button addSubview:label(@"✓", NSMakeRect(8, 6, 17, 18), 13, NSFontWeightMedium, NSColor.labelColor)];
        } else if (item.keyEquivalent.length) {
            NSString *keys = [item.keyEquivalent isEqual:@"\r"] ? @"↵" : [@"⌘" stringByAppendingString:item.keyEquivalent.uppercaseString];
            NSTextField *hint = label(keys, NSMakeRect(button.frame.size.width - 42, 6, 34, 18), 13, NSFontWeightMedium, subdued());
            hint.alignment = NSTextAlignmentRight;
            [button addSubview:hint];
        }
        [_buttons addObject:button];
        [list addSubview:button];
    }
    scroll.documentView = list;
    [content addSubview:scroll];
    surface.contentView = content;
    self.contentView = surface;
    [list scrollPoint:NSMakePoint(0, contentHeight)];
    [self focusItem:checked scroll:YES];
    [app.window addChildWindow:self ordered:NSWindowAbove];
    arrive(surface, 0, above ? -6 : 6, 0.16);
    while (app.window.keyWindow && !app.events.count) {
        @autoreleasepool {
            NSEvent *e = [NSApp nextEventMatchingMask:NSEventMaskAny untilDate:[NSDate dateWithTimeIntervalSinceNow:0.25] inMode:NSDefaultRunLoopMode dequeue:YES];
            if (!e) continue;
            if (e.type == NSEventTypeKeyDown) {
                if (![self handleKey:e]) break;
                continue;
            }
            if ((e.type == NSEventTypeLeftMouseDown || e.type == NSEventTypeRightMouseDown) && e.window != self) {
                if (e.window == app.window) {
                    NSView *hit = [app.body hitTest:e.locationInWindow];
                    if (hit != anchor && (hit == app.platform || hit == app.filter || hit == app.actions || hit == app.launcherMenu))
                        [NSApp postEvent:e atStart:YES];
                }
                break;
            }
            if (e.type == NSEventTypeMouseMoved && e.window == self) {
                NSPoint point = [list convertPoint:e.locationInWindow fromView:nil];
                NSInteger i = floor((contentHeight - point.y) / rowHeight);
                if (i >= 0 && i < (NSInteger)_items.count && i != _current) [self focusItem:i scroll:NO];
            }
            if (e.window == self || e.type != NSEventTypeScrollWheel) [NSApp sendEvent:e];
            [NSApp updateWindows];
        }
    }
    [app.window removeChildWindow:self];
    self.ignoresMouseEvents = YES;
    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
        context.duration = reduceMotion() ? 0 : 0.08;
        self.animator.alphaValue = 0;
    } completionHandler:^{ [self orderOut:nil]; }];
}
@end

void bc_action(uint32_t index, const uint8_t *label, size_t len, uint32_t filter) {
    @autoreleasepool {
        if (!app.menu) app.menu = [NSMenu new];
        NSMenuItem *item = [app.menu addItemWithTitle:str(label, len) action:@selector(button:) keyEquivalent:index || filter ? @"" : @"\r"];
        if (!index && !filter) item.keyEquivalentModifierMask = 0;
        item.target = app;
        item.tag = (filter ? 32 : 13) | (index << 8);
        if (filter && [item.title isEqual:app.filter.identifier]) item.state = NSControlStateValueOn;
    }
}

void bc_menu(uint32_t filter) {
    @autoreleasepool {
        [app showMenuFrom:filter ? app.filter : app.actions];
    }
}
