#import <AppKit/AppKit.h>

typedef struct {
    uint32_t action;
    NSUInteger step;
    CGRect screen, placed;
} WindowCycle;

static inline BOOL cyclesSize(uint32_t action) {
    return action == 1 || action == 2 || action == 17;
}

static inline NSUInteger nextWindowStep(WindowCycle last, uint32_t action, CGRect screen, CGRect current) {
    if (action != last.action || !CGRectEqualToRect(screen, last.screen)) return 0;
    CGRect placed = last.placed;
    if (fabs(placed.origin.x - current.origin.x) > 1 || fabs(placed.origin.y - current.origin.y) > 1 ||
        fabs(placed.size.width - current.size.width) > 1 || fabs(placed.size.height - current.size.height) > 1)
        return 0;
    return (last.step + 1) % 3;
}

static inline CGRect cycleFrame(CGRect screen, uint32_t action, NSUInteger step) {
    BOOL vertical = action == 17 && screen.size.height > screen.size.width;
    CGFloat extent = vertical ? screen.size.height : screen.size.width;
    CGFloat fraction = step == 0 ? 0.5 : step == 1 ? 1.0 / 3 : 2.0 / 3;
    CGFloat size = round(extent * fraction);
    if (action == 2) {
        // Round the shared edge once so complementary tiles meet on odd-width screens.
        CGFloat edge = round(extent * (1 - fraction));
        screen.origin.x += edge;
        screen.size.width = extent - edge;
    } else if (vertical) {
        screen.origin.y += round((extent - size) / 2);
        screen.size.height = size;
    } else {
        if (action == 17) screen.origin.x += round((extent - size) / 2);
        screen.size.width = size;
    }
    return screen;
}
