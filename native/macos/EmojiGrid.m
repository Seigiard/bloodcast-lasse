#import "Launcher.h"
#import <NaturalLanguage/NaturalLanguage.h>

static const CGFloat cellSide = 82.5, cellGap = 8, gridInset = 17, headerHeight = 37;
static const NSInteger perRow = 8;

@interface GridSection : NSObject
@property NSString *title;
@property NSInteger start, count;
@property CGFloat top;
@end
@implementation GridSection
@end

@implementation EmojiGrid {
    NSData *_data;
    NSMutableArray<NSString *> *_glyphs;
    NSMutableArray<GridSection *> *_sections;
    NSInteger _selected, _hovered;
    NSColor *_tint;
}
- (instancetype)initWithFrame:(NSRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _selected = _hovered = -1;
        NSTrackingAreaOptions options = NSTrackingMouseMoved | NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways | NSTrackingInVisibleRect;
        [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect options:options owner:self userInfo:nil]];
        [self setAccessibilityElement:YES];
        [self setAccessibilityRole:NSAccessibilityGridRole];
        [self setAccessibilityLabel:@"Emoji and symbols"];
    }
    return self;
}
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
- (void)load:(NSData *)data {
    if ([_data isEqual:data]) return;
    _data = data;
    _glyphs = [NSMutableArray new];
    _sections = [NSMutableArray new];
    _selected = _hovered = -1;
    CGFloat top = 0;
    NSString *text = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    for (NSString *line in [text componentsSeparatedByString:@"\n"]) {
        NSRange tab = [line rangeOfString:@"\t"];
        if (tab.location == NSNotFound || tab.location + 1 >= line.length) continue;
        NSString *title = [line substringToIndex:tab.location];
        GridSection *section = _sections.lastObject;
        if (![section.title isEqual:title]) {
            if (section) top += headerHeight + [self rows:section] * (cellSide + cellGap);
            section = [GridSection new];
            section.title = title;
            section.start = _glyphs.count;
            section.top = top;
            [_sections addObject:section];
        }
        section.count++;
        [_glyphs addObject:[line substringFromIndex:tab.location + 1]];
    }
    if (_sections.count) top += headerHeight + [self rows:_sections.lastObject] * (cellSide + cellGap);
    [self setFrameSize:NSMakeSize(panelWidth, MAX(top, listHeight - footerInset))];
    self.needsDisplay = YES;
}
- (NSInteger)rows:(GridSection *)section { return (section.count + perRow - 1) / perRow; }
- (NSRect)cell:(NSInteger)index {
    for (GridSection *section in _sections) {
        NSInteger at = index - section.start;
        if (at < 0 || at >= section.count) continue;
        return NSMakeRect(gridInset + (at % perRow) * (cellSide + cellGap), section.top + headerHeight + (at / perRow) * (cellSide + cellGap), cellSide, cellSide);
    }
    return NSZeroRect;
}
- (NSInteger)indexAt:(NSPoint)point {
    NSInteger column = floor((point.x - gridInset) / (cellSide + cellGap));
    if (column < 0 || column >= perRow) return -1;
    for (GridSection *section in _sections) {
        CGFloat y = point.y - section.top - headerHeight;
        if (y < 0) return -1;
        NSInteger index = (NSInteger)(y / (cellSide + cellGap)) * perRow + column;
        if (y < [self rows:section] * (cellSide + cellGap)) {
            index += section.start;
            return index < section.start + section.count && NSPointInRect(point, [self cell:index]) ? index : -1;
        }
    }
    return -1;
}
- (void)invalidate:(NSInteger)index {
    if (index >= 0) [self setNeedsDisplayInRect:NSInsetRect([self cell:index], -2, -2)];
}
- (void)select:(NSInteger)index {
    if (index >= (NSInteger)_glyphs.count) return;
    if (index != _selected) {
        [self invalidate:_selected];
        _selected = index;
        _tint = tintOf(_glyphs[index]);
        [self invalidate:index];
        [self setAccessibilityValue:app.status.stringValue];
    }
    NSRect cell = [self cell:index];
    for (GridSection *section in _sections)
        if (index >= section.start && index < section.start + perRow) {
            cell.origin.y -= headerHeight;
            cell.size.height += headerHeight;
        }
    [self scrollRectToVisible:NSInsetRect(cell, 0, index < perRow ? 0 : -cellGap)];
}
- (void)hover:(NSInteger)index {
    if (index == _hovered) return;
    [self invalidate:_hovered];
    _hovered = index;
    [self invalidate:index];
}
- (void)mouseMoved:(NSEvent *)event { [self hover:[self indexAt:[self convertPoint:event.locationInWindow fromView:nil]]]; }
- (void)mouseExited:(NSEvent *)event { [self hover:-1]; }
- (void)scrollWheel:(NSEvent *)event {
    [super scrollWheel:event];
    [self mouseMoved:event];
}
- (void)press:(NSEvent *)event code:(uint32_t)code {
    NSInteger index = [self indexAt:[self convertPoint:event.locationInWindow fromView:nil]];
    if (index >= 0) emit(code | ((uint32_t)index << 8));
    [app.window makeFirstResponder:app.field];
}
- (void)mouseDown:(NSEvent *)event { [self press:event code:event.clickCount > 1 ? 12 : 14]; }
- (void)rightMouseDown:(NSEvent *)event { [self press:event code:15]; }

// The selected tile takes on the colour of its emoji.
static NSColor *tintOf(NSString *glyph) {
    enum { Side = 16 };
    uint8_t pixels[Side * Side * 4] = {0};
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef context = CGBitmapContextCreate(pixels, Side, Side, 8, Side * 4, space, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(space);
    if (!context) return NSColor.labelColor;
    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithCGContext:context flipped:NO];
    [glyph drawAtPoint:NSMakePoint(0, 0) withAttributes:@{NSFontAttributeName:[NSFont systemFontOfSize:13], NSForegroundColorAttributeName:NSColor.grayColor}];
    [NSGraphicsContext restoreGraphicsState];
    CGContextRelease(context);
    CGFloat sum[3] = {0}, total = 0;
    for (int i = 0; i < Side * Side; i++) {
        uint8_t *p = pixels + i * 4;
        CGFloat high = MAX(p[0], MAX(p[1], p[2])), low = MIN(p[0], MIN(p[1], p[2]));
        CGFloat weight = (high - low) / 255 + 0.02 * p[3] / 255;
        for (int c = 0; c < 3; c++) sum[c] += weight * p[c] / MAX(1, p[3]);
        total += weight;
    }
    if (total < 0.01) return NSColor.labelColor;
    return [NSColor colorWithSRGBRed:sum[0] / total green:sum[1] / total blue:sum[2] / total alpha:1];
}

- (void)drawCell:(NSInteger)index text:(BOOL)text {
    NSRect rect = [self cell:index];
    NSBezierPath *shape = [NSBezierPath bezierPathWithRoundedRect:rect xRadius:12 yRadius:12];
    BOOL selected = index == _selected;
    [[NSColor.labelColor colorWithAlphaComponent:index == _hovered && !selected ? 0.10 : 0.05] setFill];
    [shape fill];
    if (selected) {
        [[_tint colorWithAlphaComponent:0.30] setFill];
        [shape fill];
        NSBezierPath *edge = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(rect, 1, 1) xRadius:11 yRadius:11];
        edge.lineWidth = 2;
        [[_tint blendedColorWithFraction:0.6 ofColor:NSColor.labelColor] ?: NSColor.labelColor setStroke];
        [edge stroke];
    }
    NSString *glyph = _glyphs[index];
    NSDictionary *style = @{NSFontAttributeName:[NSFont systemFontOfSize:text ? 30 : 36], NSForegroundColorAttributeName:NSColor.labelColor};
    NSSize size = [glyph sizeWithAttributes:style];
    [glyph drawAtPoint:NSMakePoint(NSMidX(rect) - size.width / 2, NSMidY(rect) - size.height / 2) withAttributes:style];
}
- (void)drawRect:(NSRect)dirty {
    for (GridSection *section in _sections) {
        CGFloat body = section.top + headerHeight, bottom = body + [self rows:section] * (cellSide + cellGap);
        if (bottom < NSMinY(dirty)) continue;
        if (section.top > NSMaxY(dirty)) break;
        if (body > NSMinY(dirty)) {
            NSDictionary *name = @{NSFontAttributeName:[NSFont systemFontOfSize:12 weight:NSFontWeightMedium], NSForegroundColorAttributeName:subdued()};
            NSDictionary *count = @{NSFontAttributeName:[NSFont monospacedDigitSystemFontOfSize:12 weight:NSFontWeightRegular], NSForegroundColorAttributeName:ink(0.42)};
            [section.title drawAtPoint:NSMakePoint(gridInset, section.top + 15) withAttributes:name];
            [@(section.count).stringValue drawAtPoint:NSMakePoint(gridInset + [section.title sizeWithAttributes:name].width + 10, section.top + 15) withAttributes:count];
        }
        BOOL text = [@[@"Arrows", @"Currency", @"Math", @"Punctuation", @"Keys"] containsObject:section.title];
        NSInteger from = MAX(0, (NSInteger)((NSMinY(dirty) - body) / (cellSide + cellGap))) * perRow;
        NSInteger to = MIN(section.count, ((NSInteger)((NSMaxY(dirty) - body) / (cellSide + cellGap)) + 1) * perRow);
        for (NSInteger i = from; i < to; i++) {
            NSRect cell = [self cell:section.start + i];
            if (NSIntersectsRect(cell, dirty)) [self drawCell:section.start + i text:text];
        }
    }
}
@end

static NLEmbedding *vocabulary(void) {
    static NLEmbedding *words;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        words = [NLEmbedding wordEmbeddingForLanguage:NLLanguageEnglish];
        [words neighborsForString:@"party" maximumCount:1 distanceType:NLDistanceTypeCosine];
    });
    return words;
}

uint32_t bc_related(const uint8_t *word, size_t len, uint8_t *data, size_t cap) {
    @autoreleasepool {
        NSArray<NSString *> *near = [vocabulary() neighborsForString:str(word, len) maximumCount:12 maximumDistance:1.0 distanceType:NLDistanceTypeCosine];
        NSData *text = [[near componentsJoinedByString:@"\n"] dataUsingEncoding:NSUTF8StringEncoding];
        if (!text.length || text.length > cap) return 0;
        memcpy(data, text.bytes, text.length);
        return (uint32_t)text.length;
    }
}

void bc_grid(const uint8_t *data, size_t len) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{ dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{ vocabulary(); }); });
    @autoreleasepool { [app.emoji load:[NSData dataWithBytes:data length:len]]; }
}

uint32_t bc_emoji_version(void) {
    CTFontRef font = CTFontCreateWithName(CFSTR("AppleColorEmoji"), 16, NULL);
    uint32_t version = 150;
    UniChar samples[2][2] = {{0xD83E, 0xDEE9}, {0xD83E, 0xDEEA}};
    for (int i = 0; i < 2; i++) {
        CGGlyph glyphs[2];
        if (!CTFontGetGlyphsForCharacters(font, samples[i], glyphs, 2)) break;
        version += 10;
    }
    CFRelease(font);
    return version;
}
