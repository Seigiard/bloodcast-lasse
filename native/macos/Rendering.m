#import "Launcher.h"

NSImage *glyph(NSString *name, CGFloat size) {
    NSString *cacheKey = [NSString stringWithFormat:@"glyph:%@:%g",name,size];
    NSImage *cached = [app.icons objectForKey:cacheKey];
    if (cached) return cached;
    NSString *path = [NSBundle.mainBundle.resourcePath stringByAppendingPathComponent:[NSString stringWithFormat:@"icons/%@.png", name]];
    NSImage *image = [[NSImage alloc] initWithContentsOfFile:path];
    image.template = YES;
    image.size = NSMakeSize(size, size);
    if (image) [app.icons setObject:image forKey:cacheKey];
    return image;
}

NSAttributedString *attachment(NSImage *image, CGFloat offset) {
    NSTextAttachment *item = [NSTextAttachment new];
    item.image = image;
    item.bounds = NSMakeRect(0, offset, image.size.width, image.size.height);
    return [NSAttributedString attributedStringWithAttachment:item];
}

NSMutableAttributedString *caption(NSString *name, BOOL muted) {
    return [[NSMutableAttributedString alloc] initWithString:name attributes:@{
        NSFontAttributeName:[NSFont systemFontOfSize:12 weight:NSFontWeightRegular],
        NSForegroundColorAttributeName:muted ? subdued() : NSColor.labelColor
    }];
}

NSAttributedString *footerTitle(NSString *title, NSArray<NSString *> *keys) {
    NSMutableAttributedString *text = caption([title stringByAppendingString:@"  "], NO);
    for (NSString *key in keys) {
        NSImage *cap = [NSImage imageWithSize:NSMakeSize(18, 18) flipped:NO drawingHandler:^BOOL(NSRect rect) {
            NSBezierPath *shape = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(rect, 0.5, 0.5) xRadius:5 yRadius:5];
            [[NSColor.labelColor colorWithAlphaComponent:0.035] setFill];
            [shape fill];
            [[NSColor.labelColor colorWithAlphaComponent:0.18] setStroke];
            shape.lineWidth = 0.75;
            [shape stroke];
            NSDictionary *style = @{NSFontAttributeName:[NSFont systemFontOfSize:11 weight:NSFontWeightMedium],
                                    NSForegroundColorAttributeName:[NSColor.labelColor colorWithAlphaComponent:0.78]};
            NSSize size = [key sizeWithAttributes:style];
            [key drawAtPoint:NSMakePoint(round((18-size.width)/2),round((18-size.height)/2)) withAttributes:style];
            return YES;
        }];
        [text appendAttributedString:attachment(cap,-5)];
        [text appendAttributedString:caption(@" ", YES)];
    }
    return text;
}

NSImage *icon(NSString *path, uint32_t rgb) {
    NSString *key = [NSString stringWithFormat:@"%u:%@", rgb, path];
    NSImage *cached = [app.icons objectForKey:key];
    if (cached) return cached;
    NSImage *image;
    if (rgb) {
        NSImage *glyph = [[NSImage alloc] initWithContentsOfFile:path];
        NSColor *color = [NSColor colorWithSRGBRed:((rgb >> 16) & 255) / 255.0 green:((rgb >> 8) & 255) / 255.0 blue:(rgb & 255) / 255.0 alpha:1];
        image = [NSImage imageWithSize:NSMakeSize(24, 24) flipped:NO drawingHandler:^BOOL(NSRect rect) {
            [color setFill];
            [[NSBezierPath bezierPathWithRoundedRect:rect xRadius:6 yRadius:6] fill];
            [glyph drawInRect:NSInsetRect(rect, 3.5, 3.5)];
            return YES;
        }];
    } else {
        if ([@[@"png",@"jpg",@"jpeg",@"icns",@"webp"] containsObject:path.pathExtension.lowercaseString]) {
            CGImageSourceRef source = CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:path], NULL);
            if (source) {
                NSDictionary *options = @{
                    (id)kCGImageSourceCreateThumbnailFromImageAlways:@YES,
                    (id)kCGImageSourceThumbnailMaxPixelSize:@(app.layout == 3 ? 192 : 64),
                    (id)kCGImageSourceCreateThumbnailWithTransform:@YES
                };
                CGImageRef thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)options);
                if (thumbnail) {
                    image = [[NSImage alloc] initWithCGImage:thumbnail size:NSZeroSize];
                    CGImageRelease(thumbnail);
                }
                CFRelease(source);
            }
        }
        if (!image) image = [NSWorkspace.sharedWorkspace iconForFile:path];
    }
    if (image) [app.icons setObject:image forKey:key];
    return image;
}

NSImage *avatar(NSString *path) {
    NSImage *source = icon(path, 0);
    CGFloat side = MIN(source.size.width, source.size.height);
    if (side <= 0) return nil;
    NSRect crop = NSMakeRect((source.size.width - side) * 0.5, (source.size.height - side) * 0.5, side, side);
    return [NSImage imageWithSize:NSMakeSize(17, 17) flipped:NO drawingHandler:^BOOL(NSRect bounds) {
        [[NSBezierPath bezierPathWithOvalInRect:bounds] addClip];
        [source drawInRect:bounds fromRect:crop operation:NSCompositingOperationSourceOver fraction:1];
        return YES;
    }];
}

void bc_begin(uint32_t light, uint32_t glass, uint32_t depth, const uint8_t *q, size_t qlen, const uint8_t *p, size_t plen, const uint8_t *f, size_t flen) {
    @autoreleasepool {
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        app.updating = YES;
        app.window.appearance = [NSAppearance appearanceNamed:light ? NSAppearanceNameAqua : NSAppearanceNameDarkAqua];
        [app material:glass];
        app.body.layer.backgroundColor = app.glass ? [NSColor colorWithWhite:light ? 1.0 : 0.065 alpha:0.30].CGColor : NSColor.clearColor.CGColor;
        NSString *query = str(q, qlen);
        if (![app.events.lastObject isKindOfClass:NSString.class] && ![app.field.stringValue isEqual:query]) app.field.stringValue = query;
        app.field.placeholderAttributedString = [[NSAttributedString alloc] initWithString:str(p, plen) attributes:@{
            NSForegroundColorAttributeName:[NSColor.labelColor colorWithAlphaComponent:0.54],
            NSFontAttributeName:app.field.font
        }];
        app.direction = app.shown ? (depth > app.depth) - (depth < app.depth) : 0;
        app.depth = depth;
        app.back.hidden = !depth;
        app.filter.hidden = !flen;
        app.filter.identifier = str(f, flen);
        [app.filter setAccessibilityLabel:app.filter.identifier];
        [app.avatars removeAllObjects];
        app.nextRows = [NSMutableArray new];
        [app.positions removeAllObjects];
    }
}

void bc_layout(uint32_t mode, const uint8_t *t, size_t tl, const uint8_t *p, size_t pl, const uint8_t *m, size_t ml) {
    @autoreleasepool {
        NSUInteger columns = mode == 3 ? MAX(2, MIN(8, str(m,ml).integerValue)) : 0;
        if (app.layout != mode || app.columns != columns) showSkeleton(NO);
        app.columns = columns;
        app.thumbnail.hidden = YES;
        app.thumbnail.image = nil;
        app.reading.enclosingScrollView.hidden = NO;
        app.layout = mode;
        app.platform.hidden = mode != 1;
        NSMutableAttributedString *category = caption(@"", NO);
        if (mode == 1) {
            [category appendAttributedString:attachment(glyph(@"list", 15), -3)];
            [category appendAttributedString:caption(@"  ", NO)];
            NSInteger selected = str(m, ml).integerValue;
            app.platform.tag = selected;
            NSString *value = selected == 1 ? @"macOS" : selected == 2 ? @"Windows" : @"All Platforms";
            [app.platform setAccessibilityLabel:value];
            app.platform.toolTip = value;
            NSMutableAttributedString *platform = caption(@"", NO);
            [platform appendAttributedString:attachment(glyph(@"globe", 15), -3)];
            [platform appendAttributedString:caption(@"  ", YES)];
            [platform appendAttributedString:attachment(glyph(@"chevron-down", 12), -2)];
            app.platform.attributedTitle = platform;
        }
        [category appendAttributedString:caption([app.filter.identifier stringByAppendingString:@"  "], NO)];
        [category appendAttributedString:attachment(glyph(@"chevron-down", 13), -2)];
        app.filter.attributedTitle = category;
        CGFloat right = mode == 1 ? panelWidth - 76 : panelWidth - 14;
        CGFloat filterWidth = ceil(category.size.width) + 24;
        app.filter.frame = NSMakeRect(right - filterWidth, 436, filterWidth, 28);
        CGFloat left = app.back.hidden ? 17 : 48;
        app.field.frame = NSMakeRect(left, 437, right - left - (app.filter.hidden ? 0 : filterWidth + 6), 24);
        app.preview.hidden = mode != 2;
        CGFloat width = mode == 2 ? 317 : panelWidth;
        app.scroll.frame = NSMakeRect(0, 35, width, panelHeight - 86);
        app.table.tableColumns.firstObject.width = width;
        app.table.doubleAction = mode == 2 ? @selector(choose:) : NULL;
        app.heading.stringValue = str(t,tl);
        app.info.stringValue = str(m,ml);
        NSString *text = str(p,pl);
        if (![app.reading.string isEqual:text]) {
            app.reading.string = text;
            [app.reading scrollRangeToVisible:NSMakeRange(0, 0)];
        }
    }
}

void bc_thumbnail(const uint8_t *data, size_t len) {
    @autoreleasepool {
        app.thumbnail.image = [[NSImage alloc] initWithData:[NSData dataWithBytes:data length:len]];
        app.thumbnail.hidden = !app.thumbnail.image;
        app.reading.enclosingScrollView.hidden = !!app.thumbnail.image;
    }
}

static void layoutTiles(uint32_t selected) {
    NSUInteger cols = app.columns;
    NSView *doc = app.tiles.documentView;
    doc.subviews = @[];
    CGFloat width = floor((panelWidth - 22) / (CGFloat)cols);
    CGFloat height = MAX(panelHeight - 86, ceil(app.positions.count / (CGFloat)cols) * 103 + 14);
    doc.frame = NSMakeRect(0, 0, panelWidth - 4, height);
    for (NSUInteger i = 0; i < app.positions.count; i++) {
        NSArray *item = app.rows[app.positions[i].unsignedIntegerValue];
        HoverButton *tile = [HoverButton buttonWithTitle:item[1] target:app action:@selector(tile:)];
        tile.frame = NSMakeRect(9 + (i % cols) * width, height - (i / cols + 1) * 103, width - 4, 98);
        tile.font = [NSFont systemFontOfSize:12];
        tile.bordered = NO;
        tile.tag = i;
        tile.imagePosition = NSImageAbove;
        tile.imageScaling = NSImageScaleProportionallyUpOrDown;
        tile.image = icon(item[4], [item[5] unsignedIntValue]);
        tile.toolTip = item[2];
        tile.wantsLayer = YES;
        tile.layer.cornerRadius = 9;
        if (i == selected) {
            tile.restingShade = 0.14;
            tile.layer.backgroundColor = [(app.window.appearance.name == NSAppearanceNameDarkAqua ? NSColor.whiteColor : NSColor.blackColor) colorWithAlphaComponent:0.14].CGColor;
        }
        [doc addSubview:tile];
        if (i == selected) [doc scrollRectToVisible:tile.frame];
    }
}

void bc_row(uint32_t i, const uint8_t *g, size_t gl, const uint8_t *t, size_t tl, const uint8_t *s, size_t sl, const uint8_t *m, size_t ml, const uint8_t *p, size_t pl, uint32_t rgb) {
    @autoreleasepool {
        if (gl) [app.nextRows addObject:str(g, gl)];
        [app.positions addObject:@(app.nextRows.count)];
        [app.nextRows addObject:@[@(i), str(t, tl), str(s, sl), str(m, ml), str(p, pl), @(rgb)]];
    }
}

void bc_accessory(uint32_t index, const uint8_t *avatar, size_t len) {
    @autoreleasepool {
        if (len) app.avatars[@(index)] = str(avatar, len);
    }
}

void showSkeleton(BOOL loading) {
    if (!loading) {
        [app.skeleton removeFromSuperview];
        app.skeleton = nil;
        return;
    }
    if (app.skeleton) return;
    NSView *view = [[NSView alloc] initWithFrame:app.scroll.frame];
    view.wantsLayer = YES;
    view.layer.masksToBounds = YES;
    [view setAccessibilityElement:NO];
    [app.body addSubview:view];
    app.skeleton = view;
    CGFloat top = NSHeight(view.bounds);
    BOOL store = app.layout == 1;
    NSBezierPath *shapes = [NSBezierPath bezierPath];
    void (^bar)(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat) = ^(CGFloat x, CGFloat y, CGFloat w, CGFloat h, CGFloat radius) {
        [shapes appendBezierPathWithRoundedRect:NSMakeRect(x, top - y - h, w, h) xRadius:radius yRadius:radius];
    };
    if (app.layout == 3) {
        CGFloat width = floor((panelWidth - 22) / app.columns);
        for (NSUInteger i = 0; i < app.columns * 3; i++) {
            CGFloat x = 7 + (i % app.columns + 0.5) * width, y = (i / app.columns) * 103;
            bar(x - 24, y + 19, 48, 48, 11);
            bar(x - 34, y + 78, 68, 9, 4.5);
        }
    } else {
        bar(19, 10, 84, 9, 4.5);
        CGFloat pitch = store ? 54 : 40;
        for (NSInteger i = 0; 27 + i * pitch < top; i++) {
            CGFloat y = 27 + (i + 0.5) * pitch;
            bar(17, y - 12, 24, 24, 6);
            bar(53, y - (store ? 14 : 5), 88 + (i * 47) % 105, 10, 5);
            if (store) {
                bar(53, y + 6, 315 + (i * 113) % 218, 8, 4);
                bar(panelWidth - 112, y - 4, 55, 8, 4);
                bar(panelWidth - 36, y - 8.5, 17, 17, 8.5);
            } else bar(panelWidth - 95, y - 4, 76, 8, 4);
        }
    }
    CAShapeLayer *mask = [CAShapeLayer layer];
    mask.frame = view.bounds;
    mask.path = shapes.CGPath;
    [app.window.appearance performAsCurrentDrawingAppearance:^{
        mask.fillColor = [NSColor.labelColor colorWithAlphaComponent:0.14].CGColor;
    }];
    [view.layer addSublayer:mask];
    if (!reduceMotion()) {
        CABasicAnimation *pulse = [CABasicAnimation animationWithKeyPath:@"opacity"];
        pulse.fromValue = @0.48;
        pulse.toValue = @1;
        pulse.duration = 0.75;
        pulse.autoreverses = YES;
        pulse.repeatCount = HUGE_VALF;
        pulse.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
        [mask addAnimation:pulse forKey:@"loading"];
    }
}

void bc_end(uint32_t selected, const uint8_t *s, size_t sl, const uint8_t *a, size_t al, const uint8_t *d, size_t dl, uint32_t loading) {
    @autoreleasepool {
        app.status.stringValue = str(s, sl);
        app.status.toolTip = app.status.stringValue;
        app.mark.image = app.layout == 1 ? icon([NSBundle.mainBundle.resourcePath stringByAppendingPathComponent:@"icons/store.png"], 0xed4556) : NSApp.applicationIconImage;
        app.primary.attributedTitle = footerTitle(str(a, al), @[@"↵"]);
        CGFloat w = MIN(246, ceil(app.primary.attributedTitle.size.width) + 12);
        app.primary.frame = NSMakeRect(626 - w, 5, w, 24);
        app.actionChip.frame = NSMakeRect(618 - w, 3, 124 + w, 28);
        app.actionChip.hidden = !al;
        CGFloat statusWidth = ceil([app.status.stringValue sizeWithAttributes:@{NSFontAttributeName:app.status.font}].width);
        app.contextChip.frame = NSMakeRect(8, 3, MIN(statusWidth, 326) + 41, 28);
        [(NSTextView *)app.field.currentEditor setInsertionPointColor:NSColor.labelColor];
        [app.primary setAccessibilityLabel:str(a, al)];
        app.actions.attributedTitle = footerTitle(@"Actions", @[@"⌘", @"K"]);
        app.primary.hidden = app.actions.hidden = app.footerDivider.hidden = !al;
        app.detail.hidden = !dl;
        app.scroll.hidden = loading || dl > 0 || app.layout == 3;
        app.tiles.hidden = loading || app.layout != 3 || dl > 0;
        BOOL resolved = app.skeleton && !loading;
        showSkeleton(loading);
        app.text.string = str(d, dl);
        NSInteger before = app.table.selectedRow;
        NSPoint origin = app.scroll.contentView.bounds.origin;
        app.rows = app.nextRows;
        app.nextRows = nil;
        [app.table reloadData];
        if (!app.tiles.hidden) layoutTiles(selected);
        if (selected < app.positions.count) {
            NSInteger r = app.positions[selected].integerValue;
            [app.table selectRowIndexes:[NSIndexSet indexSetWithIndex:r] byExtendingSelection:NO];
            if (app.layout == 1 && before == r && ![app.events.lastObject isKindOfClass:NSString.class]) {
                [app.scroll.contentView scrollToPoint:origin];
            } else [app.table scrollRowToVisible:selected ? r : 0];
        }
        app.updating = NO;
        [CATransaction commit];
        if (loading) {
            if (app.direction) arrive(app.skeleton, app.direction * 14, 0, 0.17);
        } else if (app.direction || resolved) {
            for (NSView *view in @[app.scroll, app.tiles, app.preview, app.detail])
                if (!view.hidden) arrive(view, app.direction * 14, 0, app.direction ? 0.17 : 0.11);
        }
    }
}
