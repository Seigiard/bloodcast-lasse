#import "Launcher.h"

static const CGFloat panelGap = 10;

typedef NS_ENUM(NSInteger, PanelStyle) { CodePanel, QuotePanel, RulePanel };

@interface TextPanel : NSTextBlock
@property PanelStyle style;
@end
@implementation TextPanel
- (id)copyWithZone:(NSZone *)zone {
    TextPanel *copy = [super copyWithZone:zone];
    copy.style = _style;
    return copy;
}
- (void)drawBackgroundWithFrame:(NSRect)frame inView:(NSView *)view characterRange:(NSRange)range layoutManager:(NSLayoutManager *)manager {
    frame.size.height -= panelGap;
    [[NSColor.labelColor colorWithAlphaComponent:_style == CodePanel ? 0.06 : 0.16] setFill];
    if (_style == CodePanel) [[NSBezierPath bezierPathWithRoundedRect:frame xRadius:8 yRadius:8] fill];
    if (_style == QuotePanel) [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(NSMinX(frame), NSMinY(frame), 3, NSHeight(frame)) xRadius:1.5 yRadius:1.5] fill];
    if (_style == RulePanel) NSRectFillUsingOperation(NSMakeRect(NSMinX(frame), NSMidY(frame), NSWidth(frame), 1), NSCompositingOperationSourceOver);
}
@end

@interface MarkdownView () <NSTextViewDelegate>
@property NSTextStorage *owner;
@end

@implementation MarkdownView {
    NSMutableArray<NSTextAttachment *> *_pictures;
    NSArray<NSTextAttachment *> *_earlier;
    BOOL _building;
}
+ (instancetype)viewWithWidth:(CGFloat)width {
    NSTextStorage *storage = [NSTextStorage new];
    NSLayoutManager *manager = [NSLayoutManager new];
    NSTextContainer *container = [[NSTextContainer alloc] initWithSize:NSMakeSize(width, CGFLOAT_MAX)];
    container.lineFragmentPadding = 0;
    [manager addTextContainer:container];
    [storage addLayoutManager:manager];
    MarkdownView *view = [[MarkdownView alloc] initWithFrame:NSMakeRect(0, 0, width, 0) textContainer:container];
    view.owner = storage;
    view.editable = NO;
    view.drawsBackground = NO;
    view.textContainerInset = NSZeroSize;
    view.delegate = view;
    view.linkTextAttributes = @{NSForegroundColorAttributeName:NSColor.linkColor, NSCursorAttributeName:NSCursor.pointingHandCursor};
    return view;
}
- (BOOL)textView:(NSTextView *)view clickedOnLink:(id)link atIndex:(NSUInteger)index {
    openLink(link);
    return YES;
}
- (CGFloat)contentHeight {
    if (!self.textStorage.length) return 0;
    [self.layoutManager ensureLayoutForTextContainer:self.textContainer];
    return ceil(NSMaxY([self.layoutManager usedRectForTextContainer:self.textContainer]));
}

- (NSMutableParagraphStyle *)paragraph:(NSDictionary *)style {
    NSMutableParagraphStyle *paragraph = [style[NSParagraphStyleAttributeName] mutableCopy];
    return paragraph;
}
- (void)endLine:(NSMutableAttributedString *)out style:(NSDictionary *)style {
    if (out.length && ![out.string hasSuffix:@"\n"]) [out appendAttributedString:[[NSAttributedString alloc] initWithString:@"\n" attributes:[out attributesAtIndex:out.length - 1 effectiveRange:NULL]]];
}
- (NSDictionary *)style:(NSDictionary *)style font:(NSFont *)font {
    NSMutableDictionary *next = [style mutableCopy];
    next[NSFontAttributeName] = font;
    return next;
}
- (NSDictionary *)style:(NSDictionary *)style trait:(NSFontTraitMask)trait {
    return [self style:style font:[NSFontManager.sharedFontManager convertFont:style[NSFontAttributeName] toHaveTrait:trait]];
}
- (NSDictionary *)style:(NSDictionary *)style block:(NSTextBlock *)block {
    NSMutableDictionary *next = [style mutableCopy];
    NSMutableParagraphStyle *paragraph = [self paragraph:style];
    paragraph.textBlocks = [paragraph.textBlocks arrayByAddingObject:block];
    next[NSParagraphStyleAttributeName] = paragraph;
    return next;
}
- (TextPanel *)panel:(PanelStyle)kind {
    TextPanel *panel = [TextPanel new];
    panel.style = kind;
    [panel setContentWidth:100 type:NSTextBlockPercentageValueType];
    if (kind != RulePanel) {
        [panel setWidth:kind == CodePanel ? 10 : 12 type:NSTextBlockAbsoluteValueType forLayer:NSTextBlockPadding edge:NSRectEdgeMinX];
        [panel setWidth:10 type:NSTextBlockAbsoluteValueType forLayer:NSTextBlockPadding edge:NSRectEdgeMaxX];
        for (NSNumber *edge in @[@(NSRectEdgeMinY), @(NSRectEdgeMaxY)])
            [panel setWidth:kind == CodePanel ? 8 : 1 type:NSTextBlockAbsoluteValueType forLayer:NSTextBlockPadding edge:edge.unsignedIntegerValue];
    }
    [panel setWidth:panelGap type:NSTextBlockAbsoluteValueType forLayer:NSTextBlockMargin edge:NSRectEdgeMaxY];
    return panel;
}
- (void)children:(NSArray *)node to:(NSMutableAttributedString *)out style:(NSDictionary *)style {
    for (NSUInteger i = 2; i < node.count; i++) [self node:node[i] to:out style:style];
}
- (void)list:(NSArray *)node to:(NSMutableAttributedString *)out style:(NSDictionary *)style {
    BOOL ordered = [node[0] isEqual:@"ol"];
    NSInteger number = node[1][@"start"] ? [node[1][@"start"] integerValue] : 1;
    [self endLine:out style:style];
    NSMutableParagraphStyle *paragraph = [self paragraph:style];
    CGFloat indent = paragraph.headIndent;
    paragraph.firstLineHeadIndent = indent;
    paragraph.headIndent = indent + 20;
    paragraph.tabStops = @[[[NSTextTab alloc] initWithTextAlignment:NSTextAlignmentLeft location:indent + 20 options:@{}]];
    paragraph.paragraphSpacing = 4;
    NSMutableDictionary *item = [style mutableCopy];
    item[NSParagraphStyleAttributeName] = paragraph;
    for (NSUInteger i = 2; i < node.count; i++) {
        NSArray *line = node[i];
        if (![line isKindOfClass:NSArray.class]) continue;
        id checked = line[1][@"checked"];
        NSString *mark = checked ? ([checked boolValue] ? @"☑" : @"☐") : ordered ? [NSString stringWithFormat:@"%ld.", (long)number++] : @"•";
        [self endLine:out style:style];
        [out appendAttributedString:[[NSAttributedString alloc] initWithString:[mark stringByAppendingString:@"\t"] attributes:item]];
        for (NSUInteger j = 2; j < line.count; j++) {
            id child = line[j];
            if ([child isKindOfClass:NSArray.class] && [child[0] isEqual:@"p"]) {
                if (![out.string hasSuffix:@"\t"]) [self endLine:out style:style];
                [self children:child to:out style:item];
            } else [self node:child to:out style:item];
        }
    }
    [self endLine:out style:style];
}
- (void)table:(NSArray *)node to:(NSMutableAttributedString *)out style:(NSDictionary *)style {
    NSMutableArray<NSArray *> *rows = [NSMutableArray new];
    for (NSUInteger i = 2; i < node.count; i++)
        for (NSUInteger j = 2; [node[i] isKindOfClass:NSArray.class] && j < [node[i] count]; j++)
            if ([node[i][j] isKindOfClass:NSArray.class]) [rows addObject:node[i][j]];
    if (!rows.count) return;
    [self endLine:out style:style];
    NSTextTable *table = [NSTextTable new];
    table.numberOfColumns = MAX(1, rows[0].count - 2);
    table.collapsesBorders = YES;
    [table setContentWidth:100 type:NSTextBlockPercentageValueType];
    for (NSUInteger r = 0; r < rows.count; r++) {
        NSArray *cells = rows[r];
        for (NSUInteger c = 0; c < (NSUInteger)table.numberOfColumns; c++) {
            NSTextTableBlock *cell = [[NSTextTableBlock alloc] initWithTable:table startingRow:r rowSpan:1 startingColumn:c columnSpan:1];
            [cell setWidth:6 type:NSTextBlockAbsoluteValueType forLayer:NSTextBlockPadding];
            [cell setWidth:1 type:NSTextBlockAbsoluteValueType forLayer:NSTextBlockBorder];
            cell.borderColor = [NSColor.labelColor colorWithAlphaComponent:0.14];
            NSArray *content = c + 2 < cells.count ? cells[c + 2] : @[@"td", @{}];
            NSMutableDictionary *next = [[self style:style block:cell] mutableCopy];
            NSMutableParagraphStyle *paragraph = [self paragraph:next];
            NSString *align = content[1][@"align"];
            paragraph.alignment = [align isEqual:@"center"] ? NSTextAlignmentCenter : [align isEqual:@"right"] ? NSTextAlignmentRight : NSTextAlignmentLeft;
            paragraph.paragraphSpacing = 0;
            next[NSParagraphStyleAttributeName] = paragraph;
            if ([content[0] isEqual:@"th"]) next = [[self style:next trait:NSBoldFontMask] mutableCopy];
            [self children:content to:out style:next];
            [out appendAttributedString:[[NSAttributedString alloc] initWithString:@"\n" attributes:next]];
        }
    }
    [out appendAttributedString:[[NSAttributedString alloc] initWithString:@"\n" attributes:[self style:style font:[NSFont systemFontOfSize:5]]]];
}
- (void)play:(NSDictionary *)source side:(CGFloat)side in:(NSTextAttachment *)attachment {
    __weak MarkdownView *weak = self;
    playPicture(source, side, ^BOOL(CGImageRef frame) {
        MarkdownView *view = weak;
        if (!view.window || view.hiddenOrHasHiddenAncestor || ![view->_pictures containsObject:attachment]) return NO;
        attachment.image = [[NSImage alloc] initWithCGImage:frame size:attachment.bounds.size];
        view.needsDisplay = YES;
        return YES;
    });
}
- (void)picture:(NSDictionary *)source to:(NSMutableAttributedString *)out style:(NSDictionary *)style {
    NSTextAttachment *attachment = [NSTextAttachment new];
    NSTextAttachment *earlier = _pictures.count < _earlier.count ? _earlier[_pictures.count] : nil;
    attachment.image = earlier.image;
    attachment.bounds = earlier.image ? earlier.bounds : NSMakeRect(0, 0, 1, 1);
    [_pictures addObject:attachment];
    NSMutableAttributedString *text = [[NSAttributedString attributedStringWithAttachment:attachment] mutableCopy];
    [text addAttributes:style range:NSMakeRange(0, text.length)];
    [out appendAttributedString:text];
    CGFloat room = self.textContainer.size.width, wide = [source[@"width"] doubleValue], tall = [source[@"height"] doubleValue];
    NSColor *tint = viewColor(source[@"tint"]);
    __weak MarkdownView *weak = self;
    loadPicture(source, room, ^(NSImage *image) {
        MarkdownView *view = weak;
        if (!view || (!image && !attachment.image)) return;
        NSSize size = image.size;
        CGFloat scale = wide && tall ? 1 : wide ? wide / size.width : tall ? tall / size.height : 1;
        if (wide && tall) size = NSMakeSize(wide, tall);
        size = NSMakeSize(size.width * scale, size.height * scale);
        if (size.width > room) size = NSMakeSize(room, size.height * room / size.width);
        attachment.image = tint ? tinted(image, tint) : image;
        attachment.bounds = image ? NSMakeRect(0, 0, size.width, size.height) : NSMakeRect(0, 0, 1, 1);
        if (image && !tint) [view play:source side:room in:attachment];
        if (view->_building) return;
        NSTextStorage *storage = view.textStorage;
        [storage edited:NSTextStorageEditedAttributes range:NSMakeRange(0, storage.length) changeInLength:0];
        if (view.resized) view.resized();
    });
}
- (void)node:(id)node to:(NSMutableAttributedString *)out style:(NSDictionary *)style {
    if ([node isKindOfClass:NSString.class]) {
        [out appendAttributedString:[[NSAttributedString alloc] initWithString:node attributes:style]];
        return;
    }
    if (![node isKindOfClass:NSArray.class] || [node count] < 2) return;
    NSString *type = node[0];
    NSFont *font = style[NSFontAttributeName];
    if ([type isEqual:@"br"]) [self node:@"\u2028" to:out style:style];
    else if ([type isEqual:@"strong"]) [self children:node to:out style:[self style:style trait:NSBoldFontMask]];
    else if ([type isEqual:@"em"]) [self children:node to:out style:[self style:style trait:NSItalicFontMask]];
    else if ([type isEqual:@"del"]) {
        NSMutableDictionary *next = [style mutableCopy];
        next[NSStrikethroughStyleAttributeName] = @(NSUnderlineStyleSingle);
        [self children:node to:out style:next];
    } else if ([type isEqual:@"code"]) {
        NSMutableDictionary *next = [[self style:style font:[NSFont monospacedSystemFontOfSize:font.pointSize - 1 weight:NSFontWeightRegular]] mutableCopy];
        next[NSBackgroundColorAttributeName] = [NSColor.labelColor colorWithAlphaComponent:0.09];
        [self children:node to:out style:next];
    } else if ([type isEqual:@"a"]) {
        NSMutableDictionary *next = [style mutableCopy];
        if ([node[1][@"href"] isKindOfClass:NSString.class]) next[NSLinkAttributeName] = node[1][@"href"];
        [self children:node to:out style:next];
    } else if ([type isEqual:@"img"]) [self picture:node[1] to:out style:style];
    else if ([type isEqual:@"ul"] || [type isEqual:@"ol"]) [self list:node to:out style:style];
    else if ([type isEqual:@"table"]) [self table:node to:out style:style];
    else if ([type isEqual:@"pre"]) {
        [self endLine:out style:style];
        NSMutableAttributedString *code = [NSMutableAttributedString new];
        NSMutableDictionary *next = [[self style:[self style:style block:[self panel:CodePanel]] font:[NSFont monospacedSystemFontOfSize:12 weight:NSFontWeightRegular]] mutableCopy];
        NSMutableParagraphStyle *paragraph = [self paragraph:next];
        paragraph.paragraphSpacing = 0;
        next[NSParagraphStyleAttributeName] = paragraph;
        [self children:node to:code style:next];
        while (code.length && [code.string hasSuffix:@"\n"]) [code deleteCharactersInRange:NSMakeRange(code.length - 1, 1)];
        [out appendAttributedString:code];
        [out appendAttributedString:[[NSAttributedString alloc] initWithString:@"\n" attributes:next]];
    } else if ([type isEqual:@"blockquote"]) {
        [self endLine:out style:style];
        NSMutableDictionary *next = [[self style:style block:[self panel:QuotePanel]] mutableCopy];
        next[NSForegroundColorAttributeName] = subdued();
        [self children:node to:out style:next];
        [self endLine:out style:style];
    } else if ([type isEqual:@"hr"]) {
        [self endLine:out style:style];
        [out appendAttributedString:[[NSAttributedString alloc] initWithString:@"\u00a0\n" attributes:[self style:[self style:style block:[self panel:RulePanel]] font:[NSFont systemFontOfSize:7]]]];
    } else if (type.length == 2 && [type hasPrefix:@"h"]) {
        [self endLine:out style:style];
        NSInteger level = [type substringFromIndex:1].integerValue;
        NSArray *sizes = @[@21, @17, @15];
        NSFont *heading = [NSFont systemFontOfSize:level <= 3 && level > 0 ? [sizes[level - 1] doubleValue] : 13 weight:NSFontWeightSemibold];
        NSMutableDictionary *next = [[self style:style font:heading] mutableCopy];
        NSMutableParagraphStyle *paragraph = [self paragraph:style];
        paragraph.paragraphSpacingBefore = out.length ? 8 : 0;
        next[NSParagraphStyleAttributeName] = paragraph;
        [self children:node to:out style:next];
        [self endLine:out style:style];
    } else if ([type isEqual:@"p"]) {
        [self endLine:out style:style];
        [self children:node to:out style:style];
        [self endLine:out style:style];
    } else [self children:node to:out style:style];
}
- (void)show:(NSArray *)nodes after:(MarkdownView *)previous {
    _building = YES;
    _earlier = previous ? previous->_pictures : nil;
    _pictures = [NSMutableArray new];
    NSMutableParagraphStyle *paragraph = [NSMutableParagraphStyle new];
    paragraph.lineSpacing = 3;
    paragraph.paragraphSpacing = 9;
    NSDictionary *style = @{NSFontAttributeName:[NSFont systemFontOfSize:13], NSForegroundColorAttributeName:NSColor.labelColor, NSParagraphStyleAttributeName:paragraph};
    NSMutableAttributedString *out = [NSMutableAttributedString new];
    if ([nodes isKindOfClass:NSArray.class]) for (id node in nodes) [self node:node to:out style:style];
    while (out.length && [out.string hasSuffix:@"\n"] && ![[out attribute:NSParagraphStyleAttributeName atIndex:out.length - 1 effectiveRange:NULL] textBlocks].count)
        [out deleteCharactersInRange:NSMakeRange(out.length - 1, 1)];
    [self.textStorage setAttributedString:out];
    _earlier = nil;
    _building = NO;
}
@end

void openLink(id link) {
    NSURL *url = [link isKindOfClass:NSURL.class] ? link : [NSURL URLWithString:[link description]];
    if ([@[@"https", @"http", @"mailto"] containsObject:url.scheme.lowercaseString ?: @""]) [NSWorkspace.sharedWorkspace openURL:url];
}
