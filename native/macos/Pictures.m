#import "Launcher.h"

static const NSUInteger pictureLimit = 10 << 20, embeddedLimit = 256 << 10;

NSColor *viewColor(id value) {
    if ([value isKindOfClass:NSArray.class] && [value count] == 4)
        return [NSColor colorWithSRGBRed:[value[0] doubleValue] / 255 green:[value[1] doubleValue] / 255 blue:[value[2] doubleValue] / 255 alpha:[value[3] doubleValue] / 255];
    if (![value isKindOfClass:NSString.class]) return nil;
    NSDictionary *names = @{
        @"blue":NSColor.systemBlueColor, @"green":NSColor.systemGreenColor, @"magenta":NSColor.systemPinkColor,
        @"orange":NSColor.systemOrangeColor, @"purple":NSColor.systemPurpleColor, @"red":NSColor.systemRedColor,
        @"yellow":NSColor.systemYellowColor, @"primary-text":NSColor.labelColor, @"secondary-text":subdued()
    };
    return names[value];
}

static NSString *symbolName(NSString *name) {
    static NSDictionary *names;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableDictionary *all = [NSMutableDictionary new];
        NSString *path = [NSBundle.mainBundle.resourcePath stringByAppendingPathComponent:@"data/raycast-icons.txt"];
        for (NSString *line in [[NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil] componentsSeparatedByString:@"\n"]) {
            NSArray *pair = [line componentsSeparatedByString:@"\t"];
            if (pair.count == 2) all[pair[0]] = pair[1];
        }
        names = all;
    });
    return names[name];
}

static NSImage *written(NSString *text, CGFloat side, CGFloat scale) {
    return [NSImage imageWithSize:NSMakeSize(side, side) flipped:NO drawingHandler:^BOOL(NSRect rect) {
        NSDictionary *style = @{NSFontAttributeName:[NSFont systemFontOfSize:side * scale weight:NSFontWeightMedium], NSForegroundColorAttributeName:NSColor.labelColor};
        NSSize size = [text sizeWithAttributes:style];
        [text drawAtPoint:NSMakePoint(NSMidX(rect) - size.width / 2, NSMidY(rect) - size.height / 2) withAttributes:style];
        return YES;
    }];
}

static NSImage *decoded(NSData *data, CGFloat side) {
    CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
    NSImage *image;
    if (source) {
        NSDictionary *options = @{
            (id)kCGImageSourceCreateThumbnailFromImageAlways:@YES,
            (id)kCGImageSourceThumbnailMaxPixelSize:@(side * 2),
            (id)kCGImageSourceCreateThumbnailWithTransform:@YES
        };
        CGImageRef thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)options);
        if (thumbnail) {
            NSDictionary *traits = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(source, 0, NULL));
            CGFloat wide = [traits[(id)kCGImagePropertyPixelWidth] doubleValue], tall = [traits[(id)kCGImagePropertyPixelHeight] doubleValue];
            CGFloat w = CGImageGetWidth(thumbnail), h = CGImageGetHeight(thumbnail);
            CGFloat ratio = MIN(0.5, MAX(wide, tall) / MAX(w, h));
            image = [[NSImage alloc] initWithCGImage:thumbnail size:NSMakeSize(w * ratio, h * ratio)];
            CGImageRelease(thumbnail);
        }
        CFRelease(source);
    }
    if (!image) image = [[NSImage alloc] initWithData:data];
    return image.valid && image.size.width > 0 ? image : nil;
}

// Animated files keep their data, because frames are drawn as they are needed.
static NSCache<NSString *, NSData *> *moving(void) {
    static NSCache *cache;
    if (!cache) { cache = [NSCache new]; cache.totalCostLimit = 64 << 20; }
    return cache;
}

static void keepMoving(NSData *data, NSString *key) {
    CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
    if (!source) return;
    if (CGImageSourceGetCount(source) > 1 && [(__bridge NSString *)CGImageSourceGetType(source) isEqual:@"com.compuserve.gif"]) [moving() setObject:data forKey:key cost:data.length];
    CFRelease(source);
}

static NSString *pictureKey(NSDictionary *source, CGFloat side) { return [NSString stringWithFormat:@"picture:%g:%@", side, source[@"file"] ?: source[@"url"]]; }

void playPicture(NSDictionary *source, CGFloat side, BOOL (^show)(CGImageRef)) {
    NSData *data = reduceMotion() || ![source isKindOfClass:NSDictionary.class] ? nil : [moving() objectForKey:pictureKey(source, side)];
    if (data) CGAnimateImageDataWithBlock((__bridge CFDataRef)data, NULL, ^(__unused size_t index, CGImageRef frame, bool *stop) { if (!show(frame)) *stop = true; });
}

static NSURLSession *session(void) {
    static NSURLSession *shared;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSURLSessionConfiguration *setup = NSURLSessionConfiguration.ephemeralSessionConfiguration;
        setup.HTTPCookieStorage = nil;
        setup.timeoutIntervalForRequest = 15;
        setup.timeoutIntervalForResource = 30;
        setup.HTTPMaximumConnectionsPerHost = 6;
        shared = [NSURLSession sessionWithConfiguration:setup];
    });
    return shared;
}

static void download(NSString *address, NSString *key, CGFloat side, void (^done)(NSImage *)) {
    static NSMutableDictionary<NSString *, NSMutableArray *> *waiting;
    if (!waiting) waiting = [NSMutableDictionary new];
    if (waiting[key]) { [waiting[key] addObject:done]; return; }
    NSURL *url = [NSURL URLWithString:address];
    if (!url) { done(nil); return; }
    waiting[key] = [NSMutableArray arrayWithObject:done];
    void (^finish)(NSData *) = ^(NSData *data) {
        NSImage *image = data.length && data.length <= pictureLimit ? decoded(data, side) : nil;
        if (image) keepMoving(data, key);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (image) [app.icons setObject:image forKey:key];
            NSArray *blocks = waiting[key];
            [waiting removeObjectForKey:key];
            for (void (^block)(NSImage *) in blocks) block(image);
        });
    };
    if ([address hasPrefix:@"data:"]) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ finish([NSData dataWithContentsOfURL:url]); });
        return;
    }
    [[session() dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *response, __unused NSError *error) {
        NSInteger status = [response isKindOfClass:NSHTTPURLResponse.class] ? [(NSHTTPURLResponse *)response statusCode] : 0;
        finish(status == 200 && [response.URL.scheme isEqual:@"https"] ? data : nil);
    }] resume];
}

BOOL isSymbol(NSDictionary *source) { return source[@"symbol"] != nil; }

void loadPicture(NSDictionary *source, CGFloat side, void (^done)(NSImage *)) {
    if (![source isKindOfClass:NSDictionary.class]) { done(nil); return; }
    NSDictionary *fallback = source[@"fallback"];
    void (^settle)(NSImage *) = ^(NSImage *image) {
        if (!image && fallback) loadPicture(fallback, side, done);
        else done(image);
    };
    NSString *symbol = source[@"symbol"], *text = source[@"text"], *file = source[@"file"], *url = source[@"url"];
    if (symbol) {
        if ([symbol hasPrefix:@"Number"] && symbol.length == 8) { settle(written([symbol substringFromIndex:6], side, 0.62)); return; }
        NSImage *image = [NSImage imageWithSystemSymbolName:symbolName(symbol) ?: @"square.dashed" accessibilityDescription:nil];
        settle([image imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPointSize:side * 0.72 weight:NSFontWeightRegular]]);
        return;
    }
    if (text) { settle(written(text, side, 0.8)); return; }
    if (source[@"icon"]) { settle(icon(source[@"icon"], 0)); return; }
    NSString *key = pictureKey(source, side);
    NSImage *cached = [app.icons objectForKey:key];
    if (cached) { settle(cached); return; }
    if (file) {
        NSNumber *size = [NSFileManager.defaultManager attributesOfItemAtPath:file error:nil][NSFileSize];
        NSData *data = size.unsignedIntegerValue <= 4 * pictureLimit ? [NSData dataWithContentsOfFile:file] : nil;
        NSImage *image = data ? decoded(data, side) : nil;
        if (image) keepMoving(data, key);
        if (image) [app.icons setObject:image forKey:key];
        settle(image);
    } else if ([url hasPrefix:@"data:"] && url.length <= embeddedLimit) {
        // Decoded in place, so a page that redraws its own picture never shows a blank frame.
        NSURL *address = [NSURL URLWithString:url];
        NSImage *image = address ? decoded([NSData dataWithContentsOfURL:address], side) : nil;
        if (image) [app.icons setObject:image forKey:key];
        settle(image);
    } else if (url) download(url, key, side, settle);
    else settle(nil);
}

NSImage *tinted(NSImage *image, NSColor *color) {
    if (!image || !color) return image;
    return [NSImage imageWithSize:image.size flipped:NO drawingHandler:^BOOL(NSRect rect) {
        [image drawInRect:rect];
        [color set];
        NSRectFillUsingOperation(rect, NSCompositingOperationSourceIn);
        return YES;
    }];
}

NSImageView *pictureView(NSDictionary *source, NSRect frame, NSColor *plain) {
    NSImageView *view = [[NSImageView alloc] initWithFrame:frame];
    CGFloat side = MAX(NSWidth(frame), NSHeight(frame));
    view.imageScaling = isSymbol(source) ? NSImageScaleProportionallyDown : NSImageScaleProportionallyUpOrDown;
    NSColor *tint = viewColor(source[@"tint"]) ?: (isSymbol(source) ? plain : nil);
    NSString *mask = source[@"mask"];
    if ([mask isKindOfClass:NSString.class]) {
        view.wantsLayer = YES;
        view.layer.cornerRadius = [mask isEqual:@"circle"] ? side / 2 : side * 0.22;
        view.layer.masksToBounds = YES;
    }
    __weak NSImageView *weak = view;
    loadPicture(source, side, ^(NSImage *image) { weak.image = tint ? tinted(image, tint) : image; });
    return view;
}
