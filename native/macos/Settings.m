#import "Launcher.h"

typedef NS_ENUM(NSInteger, SettingsPage) { General, Appearance, Clipboard, Extensions, AskAI };
typedef NS_ENUM(NSInteger, LauncherDestination) {
    Hotkeys = 1, ClipboardHistory, EncryptedHistory, Store, ManageExtensions, Welcome, AskQuestion
};

@interface SettingsWindow : Preferences <NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate, NSToolbarDelegate>
@property NSSearchField *search;
@property NSTableView *list;
@property NSView *detail;
@property NSArray<NSNumber *> *matches;
@property SettingsPage page;
@property BOOL light, glass, history, encrypted, extensions;
@property uint32_t flags;
@property NSMutableArray<NSString *> *codexModels, *claudeModels;
@end

// The document grows downwards from the toolbar, including at the minimum window size.
@interface SettingsDocument : NSView
@end
@implementation SettingsDocument
- (BOOL)isFlipped { return YES; }
@end

@interface SettingsGroup : NSStackView
@end
@implementation SettingsGroup
- (void)drawRect:(NSRect)dirty {
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, 0.5, 0.5) xRadius:12 yRadius:12];
    [[NSColor.labelColor colorWithAlphaComponent:0.035] setFill];
    [path fill];
    [[NSColor.separatorColor colorWithAlphaComponent:NSWorkspace.sharedWorkspace.accessibilityDisplayShouldIncreaseContrast ? 0.5 : 0.085] setStroke];
    [path stroke];
}
@end

static NSTextField *settingText(NSString *text, CGFloat size, NSFontWeight weight, NSColor *color) {
    NSTextField *field = [NSTextField wrappingLabelWithString:text];
    field.font = [NSFont systemFontOfSize:size weight:weight];
    field.textColor = color;
    [field setContentCompressionResistancePriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationVertical];
    return field;
}

static NSStackView *vertical(NSArray<NSView *> *items, CGFloat gap) {
    NSStackView *stack = [NSStackView stackViewWithViews:items];
    stack.orientation = NSUserInterfaceLayoutOrientationVertical;
    stack.alignment = NSLayoutAttributeLeading;
    stack.spacing = gap;
    return stack;
}

static NSView *row(NSString *name, NSString *hint, NSView *control) {
    NSView *line = [NSView new];
    NSStackView *text = vertical(@[settingText(name, 13, NSFontWeightRegular, NSColor.labelColor)], 3);
    if (hint) [text addArrangedSubview:settingText(hint, 12, NSFontWeightRegular, NSColor.secondaryLabelColor)];
    text.translatesAutoresizingMaskIntoConstraints = control.translatesAutoresizingMaskIntoConstraints = NO;
    [line addSubview:text];
    [line addSubview:control];
    NSLayoutPriority sizing = [control isKindOfClass:NSPopUpButton.class] ? NSLayoutPriorityDefaultHigh : NSLayoutPriorityRequired;
    [control setContentHuggingPriority:sizing forOrientation:NSLayoutConstraintOrientationHorizontal];
    [control setContentCompressionResistancePriority:sizing forOrientation:NSLayoutConstraintOrientationHorizontal];
    [NSLayoutConstraint activateConstraints:@[
        [line.heightAnchor constraintGreaterThanOrEqualToConstant:44],
        [control.trailingAnchor constraintEqualToAnchor:line.trailingAnchor constant:-14],
        [control.centerYAnchor constraintEqualToAnchor:line.centerYAnchor],
        [text.leadingAnchor constraintEqualToAnchor:line.leadingAnchor constant:14],
        [text.trailingAnchor constraintEqualToAnchor:control.leadingAnchor constant:-16],
        [text.centerYAnchor constraintEqualToAnchor:line.centerYAnchor],
        [text.topAnchor constraintGreaterThanOrEqualToAnchor:line.topAnchor constant:10]
    ]];
    return line;
}

static NSView *group(NSArray<NSView *> *rows) {
    SettingsGroup *box = [SettingsGroup new];
    box.orientation = NSUserInterfaceLayoutOrientationVertical;
    box.alignment = NSLayoutAttributeCenterX;
    box.spacing = 0;
    for (NSView *line in rows) {
        if (box.arrangedSubviews.count) {
            NSBox *separator = [NSBox new];
            separator.boxType = NSBoxSeparator;
            [box addArrangedSubview:separator];
            [separator.widthAnchor constraintEqualToAnchor:box.widthAnchor constant:-28].active = YES;
        }
        [box addArrangedSubview:line];
        [line.widthAnchor constraintEqualToAnchor:box.widthAnchor].active = YES;
    }
    return box;
}

static NSView *section(NSString *name, NSArray<NSView *> *rows) {
    NSTextField *title = settingText(name, 13, NSFontWeightSemibold, NSColor.labelColor);
    title.accessibilityRole = NSAccessibilityHeadingRole;
    NSView *box = group(rows);
    NSStackView *stack = vertical(@[title, box], 8);
    [box.widthAnchor constraintEqualToAnchor:stack.widthAnchor].active = YES;
    return stack;
}

@implementation SettingsWindow

- (NSArray<NSString *> *)titles {
    return @[@"General", @"Appearance", @"Clipboard", @"Extensions", @"Ask AI"];
}

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView { return _matches.count; }

- (NSView *)tableView:(NSTableView *)table viewForTableColumn:(NSTableColumn *)column row:(NSInteger)index {
    NSInteger page = _matches[index].integerValue;
    NSString *title = self.titles[page];
    NSArray *symbols = @[@"gearshape.fill", @"circle.lefthalf.filled", @"doc.on.clipboard.fill", @"puzzlepiece.extension.fill", @"sparkles"];
    NSArray *colors = @[NSColor.systemGrayColor, NSColor.systemBlueColor, NSColor.systemOrangeColor, NSColor.systemPurpleColor, NSColor.systemIndigoColor];
    NSTableCellView *cell = [[NSTableCellView alloc] initWithFrame:NSMakeRect(0, 0, column.width, 32)];
    NSView *tile = [[NSView alloc] initWithFrame:NSMakeRect(3, 5, 22, 22)];
    tile.wantsLayer = YES;
    tile.layer.cornerRadius = 5;
    tile.layer.cornerCurve = kCACornerCurveContinuous;
    tile.layer.backgroundColor = [colors[page] CGColor];
    NSImage *symbol = [NSImage imageWithSystemSymbolName:symbols[page] accessibilityDescription:nil];
    cell.imageView = [NSImageView imageViewWithImage:[symbol imageWithSymbolConfiguration:
        [NSImageSymbolConfiguration configurationWithPointSize:13 weight:NSFontWeightMedium]]];
    cell.imageView.frame = NSMakeRect(1, 1, 20, 20);
    cell.imageView.contentTintColor = NSColor.whiteColor;
    [tile addSubview:cell.imageView];
    [cell addSubview:tile];
    NSTextField *name = label(title, NSMakeRect(33, 7, 120, 18), 13, NSFontWeightRegular, NSColor.labelColor);
    [cell addSubview:name];
    cell.textField = name;
    cell.accessibilityLabel = title;
    return cell;
}

- (void)tableViewSelectionDidChange:(NSNotification *)note {
    if (_list.selectedRow < 0 || _list.selectedRow >= (NSInteger)_matches.count) return;
    _page = _matches[_list.selectedRow].integerValue;
    [self showPage];
}

- (void)controlTextDidChange:(NSNotification *)note { [self filterPages]; }

- (void)filterPages {
    NSArray *terms = @[@"general keyboard open launcher shortcut hotkeys aliases apps applications index refresh updates version welcome",
                       @"appearance theme light dark translucent background glass transparency compact mode size window",
                       @"clipboard history privacy encrypted storage copy paste",
                       @"extensions raycast store manage install folder plugins",
                       @"ask ai default provider apple intelligence ollama codex cli claude code openai anthropic model terminal gpt opus sonnet haiku fable reasoning effort thinking"];
    NSMutableArray *results = [NSMutableArray new];
    NSString *query = [_search.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSArray *words = [query componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    for (NSInteger i = 0; i < terms.count; i++) {
        BOOL match = YES;
        for (NSString *word in words) {
            if (word.length && ![terms[i] localizedCaseInsensitiveContainsString:word]) { match = NO; break; }
        }
        if (match) [results addObject:@(i)];
    }
    _matches = results;
    [_list reloadData];
    if (!_matches.count) { [self showPage]; return; }
    NSUInteger selected = [_matches indexOfObject:@(_page)];
    NSInteger index = selected == NSNotFound ? 0 : (NSInteger)selected;
    if (_list.selectedRow == index) {
        _page = _matches[index].integerValue;
        [self showPage];
    } else [_list selectRowIndexes:[NSIndexSet indexSetWithIndex:index] byExtendingSelection:NO];
}

- (void)sendEvent:(NSEvent *)event {
    if (event.type == NSEventTypeKeyDown) {
        if ((event.modifierFlags & NSEventModifierFlagCommand) && event.keyCode == kVK_ANSI_F) {
            ((NSSplitViewController *)self.contentViewController).splitViewItems.firstObject.collapsed = NO;
            [self makeFirstResponder:_search];
            [_search selectText:nil];
            return;
        }
        if (event.keyCode == kVK_Escape && _search.stringValue.length) {
            _search.stringValue = @"";
            [self filterPages];
            return;
        }
        if (self.firstResponder == _search.currentEditor && _matches.count &&
            (event.keyCode == kVK_DownArrow || event.keyCode == kVK_Return)) {
            [self makeFirstResponder:_list];
            return;
        }
    }
    [super sendEvent:event];
}

- (NSButton *)button:(NSString *)title destination:(LauncherDestination)destination {
    NSButton *button = [NSButton buttonWithTitle:title target:self action:@selector(openPage:)];
    button.tag = destination;
    return button;
}

- (void)openPage:(NSButton *)sender {
    self.destination = (uint32_t)sender.tag;
    [self performClose:nil];
}

- (NSSwitch *)toggle:(NSString *)title code:(NSInteger)code value:(BOOL)value {
    NSSwitch *toggle = [NSSwitch new];
    toggle.tag = code;
    toggle.state = value ? NSControlStateValueOn : NSControlStateValueOff;
    toggle.target = self;
    toggle.action = @selector(changeSetting:);
    toggle.accessibilityLabel = title;
    return toggle;
}

- (void)changeSetting:(NSSwitch *)sender {
    BOOL on = sender.state == NSControlStateValueOn;
    if (sender.tag == 17) {
        if (!on && _encrypted) {
            NSAlert *alert = [NSAlert new];
            alert.messageText = @"Turn off clipboard history?";
            alert.informativeText = @"This clears recent and pinned items and removes the encrypted archive from this Mac.";
            [alert addButtonWithTitle:@"Cancel"];
            [alert addButtonWithTitle:@"Turn Off"].hasDestructiveAction = YES;
            if ([alert runModal] != NSAlertSecondButtonReturn) {
                sender.state = NSControlStateValueOn;
                return;
            }
        }
        _history = on;
        if (!on) _encrypted = NO;
    }
    if (sender.tag == 18) _glass = on;
    if (sender.tag == 39) _extensions = on;
    if (sender.tag == 46) _flags = (_flags & ~(1u << 20)) | (on ? 1u << 20 : 0);
    emit((uint32_t)sender.tag | (on ? 256 : 0));
    if (sender.tag != 18 && sender.tag != 46) [self showPage];
}

- (void)chooseLook:(LookChoice *)sender {
    _light = sender.light;
    for (LookChoice *choice in sender.superview.subviews) {
        if ([choice isKindOfClass:LookChoice.class]) choice.chosen = choice.light == _light;
    }
    emit(16 | (_light ? 256 : 0));
}

- (void)checkUpdates:(id)sender { bc_update(); }

- (NSArray<NSView *> *)generalPage {
    NSImageView *iconView = [NSImageView imageViewWithImage:NSApp.applicationIconImage];
    iconView.imageScaling = NSImageScaleProportionallyUpOrDown;
    [iconView.widthAnchor constraintEqualToConstant:60].active = YES;
    [iconView.heightAnchor constraintEqualToConstant:60].active = YES;
    NSString *version = NSBundle.mainBundle.infoDictionary[@"CFBundleShortVersionString"];
    NSString *build = (_flags & 128) && version ? [@"Version " stringByAppendingString:version] : @"Local build";
    NSStackView *identity = vertical(@[settingText(@"Bloodcast", 17, NSFontWeightSemibold, NSColor.labelColor),
                                      settingText(build, 12, NSFontWeightRegular, NSColor.secondaryLabelColor)], 3);
    NSButton *info = _flags & 128 ? [NSButton buttonWithTitle:@"Check for Updates…" target:self action:@selector(checkUpdates:)] :
                                   [self button:@"Welcome Tour…" destination:Welcome];
    NSStackView *header = [NSStackView stackViewWithViews:@[iconView, identity, [NSView new], info]];
    header.alignment = NSLayoutAttributeCenterY;
    header.spacing = 10;
    header.edgeInsets = NSEdgeInsetsMake(10, 10, 10, 14);
    [header.heightAnchor constraintEqualToConstant:80].active = YES;
    NSString *key = _flags & 8 ? @"⌃ ⌥ Space" : _flags & 2 ? @"⌥ Space" : @"Not registered";
    NSTextField *shortcut = settingText(key, 13, NSFontWeightMedium, NSColor.secondaryLabelColor);
    shortcut.accessibilityLabel = @"Open Bloodcast";
    NSButton *refresh = [NSButton buttonWithTitle:@"Refresh Now" target:app action:@selector(button:)];
    refresh.tag = 20;
    return @[
        group(@[header]),
        section(@"Keyboard", @[
            row(@"Open Bloodcast", nil, shortcut),
            row(@"Hotkeys and aliases", @"Assign shortcuts to apps and commands.", [self button:@"Manage…" destination:Hotkeys])
        ]),
        section(@"Applications and extensions", @[
            row(@"Refresh index", @"Bloodcast checks for application changes in the background every minute.", refresh)
        ])
    ];
}

- (NSArray<NSView *> *)appearancePage {
    NSStackView *looks = [NSStackView new];
    looks.distribution = NSStackViewDistributionFillEqually;
    looks.spacing = 10;
    for (NSInteger i = 0; i < 2; i++) {
        LookChoice *choice = [LookChoice new];
        choice.light = i == 0;
        choice.chosen = choice.light == _light;
        choice.bordered = NO;
        choice.accessibilityLabel = choice.light ? @"Light" : @"Dark";
        choice.accessibilityRole = NSAccessibilityRadioButtonRole;
        choice.target = self;
        choice.action = @selector(chooseLook:);
        [choice.heightAnchor constraintEqualToConstant:186].active = YES;
        [looks addArrangedSubview:choice];
    }
    BOOL reduced = NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceTransparency;
    NSSwitch *glass = [self toggle:@"Translucent background" code:18 value:_glass];
    glass.enabled = !reduced;
    NSStackView *picker = vertical(@[settingText(@"Launcher appearance", 13, NSFontWeightSemibold, NSColor.labelColor), looks], 10);
    [looks.widthAnchor constraintEqualToAnchor:picker.widthAnchor].active = YES;
    return @[
        picker,
        group(@[row(@"Translucent background", reduced ? @"Reduce Transparency is on in System Settings." :
                   @"Show the desktop through the launcher.", glass),
                row(@"Compact mode", @"Show only the search bar until you type or press ↓.",
                    [self toggle:@"Compact mode" code:46 value:(_flags & (1u << 20)) != 0])])
    ];
}

- (NSArray<NSView *> *)clipboardPage {
    NSString *history = _encrypted ? @"Turning this off deletes the saved archive and clears all entries." :
        @"Remember up to 50 recent texts, images and file references on this Mac.";
    NSButton *browse = [self button:@"Open History…" destination:ClipboardHistory];
    browse.enabled = _history;
    return @[
        section(@"History", @[
            row(@"Clipboard history", history, [self toggle:@"Clipboard history" code:17 value:_history]),
            row(@"Recent and pinned items", nil, browse)
        ]),
        section(@"Storage", @[
            row(@"Encrypted history", _encrypted ? @"Saved on this Mac with the key in Keychain." :
                @"Save entries between sessions. Enabling this also turns on clipboard history.",
                [self button:_encrypted ? @"Remove Archive…" : @"Enable…" destination:EncryptedHistory])
        ])
    ];
}

- (NSArray<NSView *> *)extensionsPage {
    NSButton *folder = [NSButton buttonWithTitle:@"Open in Finder…" target:app action:@selector(button:)];
    folder.tag = 19;
    NSButton *store = [self button:@"Browse…" destination:Store];
    NSButton *manage = [self button:@"Manage…" destination:ManageExtensions];
    store.enabled = manage.enabled = _extensions;
    return @[
        section(@"Raycast extensions", @[
            row(@"Enable extensions", _extensions ? @"Turning this off hides the Store and keeps installed extensions on disk." :
                @"The extension runtime downloads on first use.", [self toggle:@"Enable extensions" code:39 value:_extensions]),
            row(@"Extension Store", @"Only install extensions from authors you trust.", store),
            row(@"Installed extensions", nil, manage)
        ]),
        section(@"Storage", @[row(@"Extensions folder", nil, folder)])
    ];
}

- (void)providerChanged:(NSPopUpButton *)sender {
    uint32_t provider = (uint32_t)sender.indexOfSelectedItem;
    _flags = (_flags & ~(7u << 9)) | (provider << 9);
    emit(41 | (provider << 8));
}

- (NSPopUpButton *)modelPicker:(NSArray<NSString *> *)models name:(NSString *)name code:(NSInteger)code {
    NSPopUpButton *picker = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    picker.tag = code;
    picker.target = self;
    picker.action = @selector(modelChanged:);
    picker.accessibilityLabel = name;
    picker.cell.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [picker.widthAnchor constraintEqualToConstant:192].active = YES;
    [picker addItemWithTitle:@"Automatic"];
    [picker.menu addItem:NSMenuItem.separatorItem];
    for (NSUInteger i = 1; i < models.count; i++) [picker addItemWithTitle:models[i]];
    [picker.menu addItem:NSMenuItem.separatorItem];
    [picker addItemWithTitle:@"Custom…"];
    [picker selectItemWithTitle:models.firstObject.length ? models.firstObject : @"Automatic"];
    picker.toolTip = picker.titleOfSelectedItem;
    return picker;
}

- (void)modelChanged:(NSPopUpButton *)sender {
    NSMutableArray *models = sender.tag == 42 ? _codexModels : _claudeModels;
    NSString *model = sender.indexOfSelectedItem == 0 ? @"" : sender.titleOfSelectedItem;
    if (sender.selectedItem == sender.lastItem) {
        NSString *old = models.firstObject;
        [sender selectItemWithTitle:old.length ? old : @"Automatic"];
        NSAlert *alert = [NSAlert new];
        alert.messageText = [@"Custom " stringByAppendingString:sender.accessibilityLabel];
        alert.informativeText = @"Enter the model ID accepted by the command line tool.";
        NSTextField *field = [[NSTextField alloc] initWithFrame:NSMakeRect(0, 0, 300, 24)];
        field.stringValue = old;
        field.placeholderString = @"Model ID";
        field.accessibilityLabel = @"Model ID";
        alert.accessoryView = field;
        alert.window.initialFirstResponder = field;
        [alert addButtonWithTitle:@"Use Model"];
        [alert addButtonWithTitle:@"Cancel"];
        NSCharacterSet *invalid = [NSCharacterSet characterSetWithRange:NSMakeRange(33, 94)].invertedSet;
        do {
            if ([alert runModal] != NSAlertFirstButtonReturn) return;
            model = [field.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
            if (model.length && model.length <= 256 && ![model hasPrefix:@"-"] && ![model isEqual:@"Automatic"] &&
                [model rangeOfCharacterFromSet:invalid].location == NSNotFound) break;
            alert.informativeText = @"Use 1–256 printable ASCII characters without spaces or a leading dash.";
            NSBeep();
        } while (YES);
        if (![models containsObject:model]) {
            [models addObject:model];
            [sender insertItemWithTitle:model atIndex:sender.numberOfItems - 2];
        }
        [sender selectItemWithTitle:model];
    }
    sender.toolTip = sender.titleOfSelectedItem;
    if ([model isEqual:models.firstObject]) return;
    models[0] = model;
    [app.events addObject:@[@(sender.tag), model]];
}

- (NSPopUpButton *)effortPicker:(NSString *)name code:(NSInteger)code shift:(NSInteger)shift {
    NSPopUpButton *picker = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    picker.tag = code;
    picker.target = self;
    picker.action = @selector(effortChanged:);
    picker.accessibilityLabel = name;
    [picker.widthAnchor constraintEqualToConstant:192].active = YES;
    [picker addItemsWithTitles:@[@"Automatic", @"Low", @"Medium", @"High", @"Extra High", @"Max"]];
    [picker selectItemAtIndex:(_flags >> shift) & 7];
    return picker;
}

- (void)effortChanged:(NSPopUpButton *)sender {
    uint32_t effort = (uint32_t)sender.indexOfSelectedItem;
    NSInteger shift = sender.tag == 44 ? 14 : 17;
    _flags = (_flags & ~(7u << shift)) | (effort << shift);
    emit((uint32_t)sender.tag | (effort << 8));
}

- (NSArray<NSView *> *)aiPage {
    NSPopUpButton *provider = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    [provider addItemsWithTitles:@[@"Apple Intelligence", @"Ollama", @"Codex CLI", @"Claude Code", @"OpenAI", @"Anthropic"]];
    [provider selectItemAtIndex:(_flags >> 9) & 7];
    provider.accessibilityLabel = @"Default Ask AI provider";
    provider.target = self;
    provider.action = @selector(providerChanged:);
    NSPopUpButton *codex = [self modelPicker:_codexModels name:@"Codex CLI model" code:42];
    NSPopUpButton *claude = [self modelPicker:_claudeModels name:@"Claude Code model" code:43];
    return @[
        group(@[
            row(@"Default provider", @"Press Tab in the launcher to ask this provider.", provider),
            row(@"Ask a question", nil, [self button:@"Open Ask AI…" destination:AskQuestion])
        ]),
        section(@"Codex CLI", @[
            row(@"Model", _flags & 4096 ? @"Installed · Sign in with codex login." : @"Install Codex CLI, then reopen Settings.", codex),
            row(@"Reasoning effort", nil, [self effortPicker:@"Codex CLI reasoning effort" code:44 shift:14])
        ]),
        section(@"Claude Code", @[
            row(@"Model", _flags & 8192 ? @"Installed · Sign in with claude auth login." : @"Install Claude Code, then reopen Settings.", claude),
            row(@"Reasoning effort", nil, [self effortPicker:@"Claude Code reasoning effort" code:45 shift:17])
        ]),
        settingText(@"Automatic uses your environment override or the tool’s default. Higher effort takes longer and uses more of your plan. These tools may send questions to a remote model. Bloodcast asks for confirmation first. Usage charges may apply.", 12, NSFontWeightRegular, NSColor.secondaryLabelColor)
    ];
}

- (void)showPage {
    self.title = _matches.count ? self.titles[_page] : @"Search";
    NSArray *sections;
    if (!_matches.count) sections = @[settingText(@"No matching settings", 15, NSFontWeightMedium, NSColor.secondaryLabelColor)];
    else switch (_page) {
        case General: sections = [self generalPage]; break;
        case Appearance: sections = [self appearancePage]; break;
        case Clipboard: sections = [self clipboardPage]; break;
        case Extensions: sections = [self extensionsPage]; break;
        case AskAI: sections = [self aiPage]; break;
    }
    NSStackView *stack = vertical(sections, 22);
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    _detail.subviews = @[stack];
    NSLayoutConstraint *width = [stack.widthAnchor constraintEqualToAnchor:_detail.widthAnchor constant:-44];
    width.priority = NSLayoutPriorityDefaultHigh;
    width.active = YES;
    for (NSView *item in sections) [item.widthAnchor constraintEqualToAnchor:stack.widthAnchor].active = YES;
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:_detail.topAnchor constant:12],
        [stack.centerXAnchor constraintEqualToAnchor:_detail.centerXAnchor],
        [stack.widthAnchor constraintLessThanOrEqualToConstant:660],
        [stack.widthAnchor constraintLessThanOrEqualToAnchor:_detail.widthAnchor constant:-44],
        [stack.bottomAnchor constraintEqualToAnchor:_detail.bottomAnchor constant:-24]
    ]];
    [self recalculateKeyViewLoop];
}

- (void)buildSidebar:(NSView *)sidebar {
    _search = [[NSSearchField alloc] initWithFrame:NSZeroRect];
    _search.translatesAutoresizingMaskIntoConstraints = NO;
    _search.placeholderString = @"Search";
    _search.accessibilityLabel = @"Search settings";
    _search.delegate = self;
    _search.sendsSearchStringImmediately = YES;
    [sidebar addSubview:_search];
    NSScrollView *scroll = [NSScrollView new];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.drawsBackground = NO;
    scroll.automaticallyAdjustsContentInsets = NO;
    [sidebar addSubview:scroll];
    _list = [NSTableView new];
    _list.headerView = nil;
    _list.style = NSTableViewStyleSourceList;
    _list.backgroundColor = NSColor.clearColor;
    _list.rowHeight = 32;
    _list.allowsEmptySelection = NO;
    _list.columnAutoresizingStyle = NSTableViewUniformColumnAutoresizingStyle;
    _list.dataSource = self;
    _list.delegate = self;
    _list.accessibilityLabel = @"Settings categories";
    NSTableColumn *column = [[NSTableColumn alloc] initWithIdentifier:@"Page"];
    column.width = 140;
    _list.autoresizingMask = NSViewWidthSizable;
    [_list addTableColumn:column];
    scroll.documentView = _list;
    [NSLayoutConstraint activateConstraints:@[
        [_search.topAnchor constraintEqualToAnchor:sidebar.safeAreaLayoutGuide.topAnchor constant:8],
        [_search.leadingAnchor constraintEqualToAnchor:sidebar.leadingAnchor constant:14],
        [_search.trailingAnchor constraintEqualToAnchor:sidebar.trailingAnchor constant:-14],
        [scroll.topAnchor constraintEqualToAnchor:_search.bottomAnchor constant:10],
        [scroll.leadingAnchor constraintEqualToAnchor:sidebar.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:sidebar.trailingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:sidebar.bottomAnchor]
    ]];
}

- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers:(NSToolbar *)toolbar {
    return @[NSToolbarToggleSidebarItemIdentifier, NSToolbarSidebarTrackingSeparatorItemIdentifier];
}
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers:(NSToolbar *)toolbar {
    return [self toolbarDefaultItemIdentifiers:toolbar];
}

- (void)build {
    NSSplitViewController *split = [NSSplitViewController new];
    NSViewController *side = [NSViewController new], *main = [NSViewController new];
    side.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 210, 500)];
    main.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 550, 500)];
    NSSplitViewItem *sidebar = [NSSplitViewItem sidebarWithViewController:side];
    sidebar.minimumThickness = 188;
    sidebar.maximumThickness = 242;
    sidebar.preferredThicknessFraction = 0.28;
    NSSplitViewItem *content = [NSSplitViewItem splitViewItemWithViewController:main];
    content.minimumThickness = 510;
    [split addSplitViewItem:sidebar];
    [split addSplitViewItem:content];
    self.contentViewController = split;
    self.titlebarAppearsTransparent = YES;
    self.toolbarStyle = NSWindowToolbarStyleUnified;
    NSToolbar *toolbar = [[NSToolbar alloc] initWithIdentifier:@"BloodcastSettings"];
    toolbar.delegate = self;
    toolbar.displayMode = NSToolbarDisplayModeIconOnly;
    self.toolbar = toolbar;
    toolbar.visible = YES;
    [self buildSidebar:side.view];
    NSScrollView *scroll = [NSScrollView new];
    scroll.drawsBackground = NO;
    scroll.hasVerticalScroller = YES;
    scroll.automaticallyAdjustsContentInsets = NO;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [main.view addSubview:scroll];
    _detail = [SettingsDocument new];
    _detail.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.documentView = _detail;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:main.view.safeAreaLayoutGuide.topAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:main.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:main.view.trailingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:main.view.bottomAnchor],
        [_detail.widthAnchor constraintEqualToAnchor:scroll.contentView.widthAnchor]
    ]];
    [self filterPages];
    self.initialFirstResponder = _list;
}

@end

void bc_settings(uint32_t light, uint32_t glass, uint32_t history, uint32_t flags,
                 const uint8_t *codex, size_t clen, const uint8_t *claude, size_t alen) {
    @autoreleasepool {
        SettingsWindow *prefs = [[SettingsWindow alloc] initWithContentRect:NSMakeRect(0, 0, 780, 500)
            styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable |
                      NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView
            backing:NSBackingStoreBuffered defer:NO];
        prefs.releasedWhenClosed = NO;
        prefs.delegate = app;
        app.preferences = prefs;
        prefs.light = light;
        prefs.glass = glass;
        prefs.history = history;
        prefs.encrypted = (flags & 32) != 0;
        prefs.extensions = (flags & 256) != 0;
        prefs.flags = flags;
        prefs.codexModels = [[str(codex, clen) componentsSeparatedByString:@"\n"] mutableCopy];
        prefs.claudeModels = [[str(claude, alen) componentsSeparatedByString:@"\n"] mutableCopy];
        [prefs build];
        prefs.contentMinSize = NSMakeSize(710, 420);
        [prefs setContentSize:NSMakeSize(780, 500)];
        [prefs center];
        [NSApp activate];
        [prefs makeKeyAndOrderFront:nil];
    }
}
