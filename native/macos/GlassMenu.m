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
static BOOL selectable(NSMenuItem *item) { return item.action != NULL; }
static NSString *keysText(NSMenuItem *item) {
    NSString *key = item.keyEquivalent;
    if (!key.length) return nil;
    NSEventModifierFlags flags = item.keyEquivalentModifierMask;
    NSDictionary *names = @{@"\r":@"↵", @"\b":@"⌫", @"\x7f":@"⌦", @"\t":@"⇥", @" ":@"Space", @"\x1b":@"⎋", @"\uF700":@"↑", @"\uF701":@"↓", @"\uF702":@"←", @"\uF703":@"→"};
    return [@[flags & NSEventModifierFlagControl ? @"⌃" : @"", flags & NSEventModifierFlagOption ? @"⌥" : @"", flags & NSEventModifierFlagShift ? @"⇧" : @"",
              flags & NSEventModifierFlagCommand ? @"⌘" : @"", names[key] ?: key.uppercaseString] componentsJoinedByString:@""];
}
- (void)step:(NSInteger)by {
    NSInteger count = _items.count, next = _current;
    do next = (next + by + count) % count; while (!selectable(_items[next]));
    [self focusItem:next scroll:YES];
}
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
        case kVK_UpArrow: [self step:-1]; break;
        case kVK_Tab: case kVK_DownArrow: [self step:1]; break;
        case kVK_Home: _current = count - 1; [self step:1]; break;
        case kVK_End: _current = 0; [self step:-1]; break;
        default: {
            NSString *key = event.charactersIgnoringModifiers.lowercaseString;
            if (!key.length) break;
            _prefix = event.timestamp - _lastKey < 0.65 && _prefix ? [_prefix stringByAppendingString:key] : key;
            _lastKey = event.timestamp;
            for (NSInteger i = 0; i < count; i++) {
                if (selectable(_items[i]) && [_items[i].title.lowercaseString hasPrefix:_prefix]) {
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
    BOOL pictures = NO;
    for (NSMenuItem *item in _items) pictures |= item.representedObject[@"image"] != nil || (!above && item.image);
    CGFloat contentHeight = 0;
    for (NSMenuItem *item in _items) {
        CGFloat keys = ceil([keysText(item) ?: @"" sizeWithAttributes:@{NSFontAttributeName:font}].width);
        width = MAX(width, MIN(380, ceil([item.title sizeWithAttributes:@{NSFontAttributeName:font}].width) + MAX(60, keys + 40) + (pictures ? 24 : 0)));
        contentHeight += item.separatorItem ? 11 : selectable(item) ? rowHeight : 24;
    }
    CGFloat top = contentHeight;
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
        CGFloat tall = item.separatorItem ? 11 : selectable(item) ? rowHeight : 24;
        top -= tall;
        NSButton *button = [NSButton buttonWithTitle:@"" target:app action:@selector(button:)];
        button.frame = NSMakeRect(0, top, list.frame.size.width, tall);
        if (!selectable(item)) {
            button.bordered = NO;
            button.enabled = NO;
            NSBox *rule = [[NSBox alloc] initWithFrame:NSMakeRect(10, 5, NSWidth(button.frame) - 20, 1)];
            rule.boxType = NSBoxSeparator;
            [button addSubview:item.separatorItem ? rule : label(item.title, NSMakeRect(10, 3, NSWidth(button.frame) - 20, 15), 11, NSFontWeightMedium, subdued())];
            [_buttons addObject:button];
            [list addSubview:button];
            continue;
        }
        button.tag = item.tag;
        button.bordered = NO;
        button.wantsLayer = YES;
        button.layer.cornerRadius = 11;
        [button setAccessibilityLabel:item.title];
        CGFloat inset = (above ? 10 : 27) + (pictures ? 24 : 0);
        NSString *keys = item.state == NSControlStateValueOn ? nil : keysText(item);
        CGFloat room = above ? MAX(42, ceil([keys ?: @"" sizeWithAttributes:@{NSFontAttributeName:font}].width) + 18) : 10;
        BOOL destructive = [item.representedObject[@"destructive"] boolValue];
        [button addSubview:label(item.title, NSMakeRect(inset, 6, button.frame.size.width - inset - room, 18), 13, NSFontWeightRegular, destructive ? NSColor.systemRedColor : NSColor.labelColor)];
        if (pictures) {
            NSImageView *mark = [[NSImageView alloc] initWithFrame:NSMakeRect(inset - 24, 7, 16, 16)];
            mark.imageScaling = NSImageScaleProportionallyDown;
            mark.contentTintColor = NSColor.labelColor;
            [mark bind:NSValueBinding toObject:item withKeyPath:@"image" options:nil];
            [button addSubview:mark];
        }
        if (item.state == NSControlStateValueOn) {
            checked = i;
            [button setAccessibilitySelected:YES];
            [button addSubview:label(@"✓", NSMakeRect(8, 6, 17, 18), 13, NSFontWeightMedium, NSColor.labelColor)];
        } else if (keys.length) {
            NSTextField *hint = label(keys, NSMakeRect(button.frame.size.width - room, 6, room - 8, 18), 13, NSFontWeightMedium, subdued());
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
    if (selectable(_items[checked])) [self focusItem:checked scroll:YES];
    else [self step:1];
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
                for (NSInteger i = 0; i < (NSInteger)_items.count; i++)
                    if (NSPointInRect(point, _buttons[i].frame) && selectable(_items[i]) && i != _current) [self focusItem:i scroll:NO];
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
        NSArray *actions = filter ? nil : extensionActions();
        NSDictionary *action = index < actions.count ? actions[index] : nil;
        NSString *section = action[@"section"] ?: @"", *before = index && index <= actions.count ? actions[index - 1][@"section"] ?: @"" : @"";
        if (action && ![section isEqual:before] && section.length) [app.menu addItem:[NSMenuItem sectionHeaderWithTitle:section]];
        else if (action && ![section isEqual:before]) [app.menu addItem:NSMenuItem.separatorItem];
        NSMenuItem *item = [app.menu addItemWithTitle:str(label, len) action:@selector(button:) keyEquivalent:index || filter ? @"" : @"\r"];
        if (!index && !filter) item.keyEquivalentModifierMask = formVisible() ? NSEventModifierFlagCommand : 0;
        if (action) describeAction(item, action);
        if (filter && extensionChoice(index)) describeImage(item, extensionChoice(index), nil);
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
