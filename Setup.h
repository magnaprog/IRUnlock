// The setup window: the camera picture inside a ring whose eight parts fill as the head turns towards them.
#import <Foundation/Foundation.h>

enum { SetupParts = 8, SetupAll = (1 << SetupParts) - 1 };

/// What the infrared camera saw in one picture. The box has its origin at the bottom left and sizes from 0 to 1.
struct Seen {
    CGPoint pose; // where the face points, in radians: x grows to the person's right, y upwards
    CGRect box;
    double light; // how much brighter the face is with the infrared light
    int faces;
};

enum { SetupAhead = 3 }; // straight looks to take

/// Why a picture gave no usable face, and what helps. The last box tells how near the face was.
NSString *SetupProblem(struct Seen seen, CGRect last);

/// Which part of the ring the face points at, counted clockwise from the top, or -1 while it looks straight at the camera.
int SetupPart(CGPoint pose);

/// The looks taken so far.
struct Progress {
    int straight;
    unsigned filled;
    double last; // when the last one was taken
};

/// Whether this look joins the set. known tells how much it resembles the earlier ones, from 0 to 1. When it is the first
/// straight one, the set starts again with it.
BOOL SetupTake(struct Progress *done, int part, double known, double now);

/// What to do next when only this part is missing.
NSString *SetupHint(int part);

/// Show the color camera, or the infrared frames when macOS does not allow the color one, while the infrared camera
/// does the recognizing. Show the window while the work runs beside it. Returns NO if the person closed the window.
BOOL SetupRun(void (^work)(BOOL (^cancelled)(void), void (^show)(NSData *frame, unsigned filled, int now, NSString *hint)));
