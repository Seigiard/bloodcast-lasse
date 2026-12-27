#import "../../native/macos/WindowCycle.h"
#include <assert.h>

int main(void) {
    CGRect screen = CGRectMake(-1200, 40, 1200, 800);
    CGRect manual = CGRectMake(-880, 122, 500, 300);
    CGFloat widths[] = {600, 400, 800, 600};
    CGFloat origins[][4] = {{-1200, -1200, -1200, -1200}, {-600, -400, -800, -600}, {-900, -800, -1000, -900}};
    uint32_t actions[] = {1, 2, 17};
    for (int i = 0; i < 3; i++) {
        WindowCycle last = {0};
        for (int n = 0; n < 4; n++) {
            NSUInteger step = nextWindowStep(last, actions[i], screen, last.placed);
            CGRect result = cycleFrame(screen, actions[i], step);
            assert(CGRectEqualToRect(result, CGRectMake(origins[i][n], 40, widths[n], 800)));
            last = (WindowCycle){actions[i], step, screen, result};
        }
        assert(nextWindowStep(last, actions[i], screen, manual) == 0);
        assert(nextWindowStep(last, actions[(i+1)%3], screen, last.placed) == 0);
        assert(nextWindowStep(last, actions[i], CGRectOffset(screen, 1, 0), last.placed) == 0);
    }
    CGRect portrait = CGRectMake(50, 0, 800, 1200);
    assert(CGRectEqualToRect(cycleFrame(portrait, 17, 1), CGRectMake(50, 400, 800, 400)));
    CGRect odd = CGRectMake(0, 0, 1201, 800);
    assert(CGRectGetMaxX(cycleFrame(odd, 1, 0)) == CGRectGetMinX(cycleFrame(odd, 2, 0)));
    assert(CGRectGetMaxX(cycleFrame(odd, 1, 1)) == CGRectGetMinX(cycleFrame(odd, 2, 2)));
}
