// Run on macOS: xcrun clang -fobjc-arc -framework Cocoa -framework AVFoundation Setup.m Setup_test.m -o /tmp/t && /tmp/t
#import "Setup.h"
#import <assert.h>

int main(void) {
    assert(SetupPart(CGPointMake(0, 0)) == -1 && SetupPart(CGPointMake(0.15, 0.05)) == -1);
    assert(SetupPart(CGPointMake(0, 0.3)) == 0);     // up
    assert(SetupPart(CGPointMake(0.3, 0.22)) == 1);
    assert(SetupPart(CGPointMake(0.4, 0)) == 2);     // right
    assert(SetupPart(CGPointMake(0, -0.3)) == 4);    // down
    assert(SetupPart(CGPointMake(-0.4, 0)) == 6);    // left
    assert(SetupPart(CGPointMake(-0.3, 0.22)) == 7);
    for (int part = 0; part < SetupParts; part++) assert(SetupHint(part).length);

    // A real attempt that began with the head tilted up: time, x, and y. Every part must fill.
    const double looks[][3] = {
        {0, 0.01, -0}, {0.5, 0.23, 0.59}, {0.9, 0.22, 0.71}, {1.3, 0.24, 0.72}, {1.6, 0.06, 0.17}, {1.8, -0.02, -0.5}, {2.1, 0.03, -0.57},
        {2.5, 0.07, -0.59}, {2.9, 0.37, -0.12}, {3.3, 0.58, 0.09}, {3.5, 0.78, 0.12}, {4, 0.82, 0.17}, {4.4, 0.38, 0.12}, {4.6, -0.31, 0.03},
        {5, -0.61, 0.03}, {5.4, -0.48, 0.23}, {5.7, -0.05, 0.42}, {6, 0.22, 0.51}, {6.2, 0.45, 0.5}, {6.5, 0.58, 0.48}, {6.8, 0.79, 0.42},
        {7, 0.72, 0.29}, {7.3, 0.67, 0.02}, {7.6, 0.62, -0.06}, {7.9, 0.35, -0.07}, {8.2, 0.15, -0.03}, {8.5, -0, 0.45}, {8.9, 0.05, 0.55},
        {9.3, 0.1, 0.65}, {9.5, 0.02, 0.51}, {10, -0.11, 0.09}, {10.2, -0.55, -0.08}, {10.5, -0.64, -0.03}, {10.8, -0.71, -0.11}, {11.2, -0.72, -0.18},
        {11.4, -0.86, 0.07}, {11.7, -0.79, 0.05}, {12.1, -0.21, -0.01}, {12.5, 0.58, -0.04}, {12.8, 0.75, 0.05}, {13, 0.78, 0.09}, {13.4, 0.63, -0},
        {13.9, 0.17, -0.01}, {14.2, -0.49, 0.05}, {14.5, -0.68, 0.13}, {14.8, -0.71, 0.17}, {15, -0.5, 0.17}, {15.3, 0.21, 0.22}, {15.7, 0.64, 0.31},
        {16, 0.41, 0.7}, {16.5, 0.21, 0.58}, {16.9, 0.29, 0.67}, {17.2, 0.01, 0.13}, {17.4, 0.19, 0.03}, {17.7, 0.63, 0.01}, {18.1, 0.69, 0.24},
        {18.5, -0.08, 0.04}, {18.8, -0.56, 0.09}, {19, -0.66, -0}, {19.3, -0.48, -0.02}, {19.6, -0.16, -0.06}, {19.9, -0.15, -0.17}, {20.1, -0.06, -0.29},
        {20.4, -0.06, -0.4}, {20.6, -0.07, -0.37}, {20.9, -0.04, -0.22}, {21.3, -0.01, -0.1}, {21.6, -0.06, -0.07}, {22, -0.05, -0.06}, {22.5, -0.04, -0.1}};
    struct Progress done = {0};
    int taken = 0;
    for (size_t i = 0; i < sizeof looks / sizeof *looks; i++)
        taken += SetupTake(&done, SetupPart(CGPointMake(looks[i][1], looks[i][2])), 0.9, looks[i][0]);
    assert(done.filled == SetupAll && done.straight == SetupAhead && taken == SetupAhead + SetupParts);

    // Nothing counts before a straight look, a stranger never joins, and a bad first look is replaced.
    done = (struct Progress){0};
    assert(!SetupTake(&done, 2, 0, 1) && SetupTake(&done, -1, 0, 1) && !SetupTake(&done, 2, 0.4, 2));
    assert(SetupTake(&done, -1, 0.4, 2) && done.straight == 1);
    assert(!SetupTake(&done, -1, 0.9, 2.1) && SetupTake(&done, -1, 0.9, 2.3) && done.straight == 2);
    assert(SetupTake(&done, 2, 0.9, 3) && !SetupTake(&done, 2, 0.9, 4) && !SetupTake(&done, -1, 0.4, 4) && done.straight == 2);

    const CGRect fine = CGRectMake(0.35, 0.3, 0.2, 0.4), near = CGRectMake(0.3, 0.1, 0.4, 0.7), far = CGRectMake(0.45, 0.4, 0.1, 0.2);
    assert([SetupProblem((struct Seen){.faces = 0}, near) containsString:@"back"]);
    assert([SetupProblem((struct Seen){.faces = 1, .box = near}, near) containsString:@"back"]);
    assert([SetupProblem((struct Seen){.faces = 1, .box = far}, far) containsString:@"closer"]);
    assert([SetupProblem((struct Seen){.faces = 1, .box = fine, .light = 3}, fine) containsString:@"light"]);
    assert([SetupProblem((struct Seen){.faces = 2}, fine) containsString:@"one face"]);
    assert([SetupProblem((struct Seen){.faces = 0}, CGRectZero) containsString:@"circle"]);
    return 0;
}
