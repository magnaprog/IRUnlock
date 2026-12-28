#import "Setup.h"
#import "IRCamera.h"
#import <AVFoundation/AVFoundation.h>
#import <Cocoa/Cocoa.h>
#import <stdatomic.h>

NSString *SetupProblem(struct Seen seen, CGRect last) {
    if (seen.faces > 1) return @"Only one face may be in the picture.";
    const CGRect box = seen.faces ? seen.box : last;
    if (CGRectIsEmpty(box)) return @"Move until your face is in the circle.";
    // The picture cuts off a near face when it turns.
    if (box.size.height > 0.5 || CGRectGetMinY(box) < 0.05 || CGRectGetMaxY(box) > 0.95) return @"Move back a little.";
    if (box.size.width < 0.13) return @"Move a little closer.";
    return seen.faces && seen.light < 13 ? @"Move a little closer, out of bright light." : @"Turn back a little.";
}

int SetupPart(CGPoint pose) {
    // People nod less far than they turn.
    const double x = pose.x / 0.28, y = pose.y / 0.2;
    if (hypot(x, y) < 1) return -1;
    return (int)lround(atan2(x, y) / (2 * M_PI / SetupParts) + SetupParts) % SetupParts;
}

BOOL SetupTake(struct Progress *done, int part, double known, double now) {
    // Another face, or the first look came out badly.
    if (part < 0 && !done->filled && known < 0.7) done->straight = 0;
    // Someone else's face never joins the set.
    if (done->straight && known < 0.7) return NO;
    if (part < 0) {
        if (done->straight == SetupAhead || (done->straight && now - done->last <= 0.2)) return NO;
        done->straight++;
    } else {
        if (!done->straight || done->filled & 1u << part) return NO;
        done->filled |= 1u << part;
    }
    done->last = now;
    return YES;
}

NSString *SetupHint(int part) {
    NSArray *ways = @[@"up", @"up and right", @"right", @"down and right", @"down", @"down and left", @"left", @"up and left"];
    return [NSString stringWithFormat:@"Look %@.", ways[part]];
}

@interface SetupRing : NSView
@property(nonatomic) unsigned filled;
@property(nonatomic) int now; // the part the face points at, or -1
@property(nonatomic) NSImage *picture;
@end

@implementation SetupRing
- (void)drawRect:(NSRect)dirty {
    const NSPoint middle = NSMakePoint(NSMidX(self.bounds), NSMidY(self.bounds));
    [NSGraphicsContext saveGraphicsState];
    const NSRect circle = NSInsetRect(self.bounds, 26, 26);
    [[NSBezierPath bezierPathWithOvalInRect:circle] addClip];
    [NSColor.blackColor setFill];
    NSRectFill(circle);
    // A mirror feels natural, so flip the picture.
    NSAffineTransform *mirror = [NSAffineTransform transform];
    [mirror translateXBy:2 * middle.x yBy:0];
    [mirror scaleXBy:-1 yBy:1];
    [mirror concat];
    const double width = circle.size.height * IRWidth / IRHeight;
    [self.picture drawInRect:NSMakeRect(middle.x - width / 2, circle.origin.y, width, circle.size.height)];
    [NSGraphicsContext restoreGraphicsState];
    enum { Ticks = 72 };
    for (int i = 0; i < Ticks; i++) {
        const int part = (i * SetupParts + Ticks / 2) / Ticks % SetupParts;
        const BOOL on = self.filled & 1u << part, here = part == self.now;
        const double angle = i * 2 * M_PI / Ticks, inner = NSWidth(circle) / 2 + 7, outer = inner + (here ? 19 : on ? 16 : 10);
        NSBezierPath *tick = [NSBezierPath bezierPath];
        [tick moveToPoint:NSMakePoint(middle.x + sin(angle) * inner, middle.y + cos(angle) * inner)];
        [tick lineToPoint:NSMakePoint(middle.x + sin(angle) * outer, middle.y + cos(angle) * outer)];
        tick.lineWidth = 2.5;
        tick.lineCapStyle = NSLineCapStyleRound;
        [on ? NSColor.systemGreenColor : here ? NSColor.labelColor : NSColor.tertiaryLabelColor setStroke];
        [tick stroke];
    }
}
@end

@interface SetupDelegate : NSObject <NSWindowDelegate>
@end
static atomic_bool closed;
@implementation SetupDelegate
- (void)windowWillClose:(NSNotification *)note {
    closed = true;
}
@end

static NSImage *picture(NSData *frame) {
    CGColorSpaceRef gray = CGColorSpaceCreateDeviceGray();
    CGDataProviderRef provider = CGDataProviderCreateWithCFData((CFDataRef)frame);
    CGImageRef image = CGImageCreate(
        IRWidth, IRHeight, 8, 8, IRWidth, gray, (CGBitmapInfo)kCGImageAlphaNone, provider, NULL, true, kCGRenderingIntentDefault);
    NSImage *result = image ? [[NSImage alloc] initWithCGImage:image size:NSZeroSize] : nil;
    CGImageRelease(image);
    CGDataProviderRelease(provider);
    CGColorSpaceRelease(gray);
    return result;
}

// The laptop's own color camera, never a phone that macOS offers as one.
static AVCaptureSession *colorCamera(void) {
    if ([AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeVideo] != AVAuthorizationStatusAuthorized) return nil;
    NSArray *types = @[AVCaptureDeviceTypeBuiltInWideAngleCamera, AVCaptureDeviceTypeExternalUnknown];
    for (AVCaptureDevice *device in [AVCaptureDeviceDiscoverySession discoverySessionWithDeviceTypes:types
             mediaType:AVMediaTypeVideo position:AVCaptureDevicePositionUnspecified].devices) {
        if (![device.modelID containsString:@"VendorID_5075 ProductID_22251"]) continue;
        AVCaptureSession *session = [[AVCaptureSession alloc] init];
        AVCaptureDeviceInput *input = [AVCaptureDeviceInput deviceInputWithDevice:device error:nil];
        if (!input || ![session canAddInput:input]) return nil;
        [session addInput:input];
        return session;
    }
    return nil;
}

BOOL SetupRun(void (^work)(BOOL (^)(void), void (^)(NSData *, unsigned, int, NSString *))) {
    NSApplication *app = NSApplication.sharedApplication;
    [app setActivationPolicy:NSApplicationActivationPolicyRegular];
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 420, 440)
        styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
    window.title = @"HelloID";
    window.releasedWhenClosed = NO;
    SetupDelegate *delegate = [[SetupDelegate alloc] init];
    window.delegate = delegate;
    SetupRing *ring = [[SetupRing alloc] initWithFrame:NSMakeRect(50, 90, 320, 320)];
    ring.wantsLayer = YES;
    ring.now = -1;
    NSTextField *label = [NSTextField labelWithString:@"Look straight at the screen and hold still."];
    label.frame = NSMakeRect(20, 34, 380, 28);
    label.alignment = NSTextAlignmentCenter;
    label.font = [NSFont systemFontOfSize:17 weight:NSFontWeightMedium];
    [window.contentView addSubview:ring];
    [window.contentView addSubview:label];
    [window center];
    [window makeKeyAndOrderFront:nil];
    [app activateIgnoringOtherApps:YES];
    closed = false;
    __block AVCaptureSession *color = nil;
    [AVCaptureDevice requestAccessForMediaType:AVMediaTypeVideo completionHandler:^(BOOL granted) {
        color = colorCamera();
        [color startRunning];
        dispatch_sync(dispatch_get_main_queue(), ^{
            if (!color) return;
            AVCaptureVideoPreviewLayer *preview = [AVCaptureVideoPreviewLayer layerWithSession:color];
            preview.frame = NSInsetRect(ring.bounds, 26, 26);
            preview.cornerRadius = NSWidth(preview.frame) / 2;
            preview.masksToBounds = YES;
            preview.videoGravity = AVLayerVideoGravityResizeAspectFill;
            preview.connection.automaticallyAdjustsVideoMirroring = NO;
            preview.connection.videoMirrored = YES;
            [ring.layer addSublayer:preview];
        });
        work(^BOOL { return closed; }, ^(NSData *frame, unsigned filled, int now, NSString *hint) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (!color) ring.picture = picture(frame);
                ring.filled = filled;
                ring.now = now;
                ring.needsDisplay = YES;
                if (![label.stringValue isEqual:hint]) {
                    label.stringValue = hint;
                    NSAccessibilityPostNotificationWithUserInfo(app, NSAccessibilityAnnouncementRequestedNotification,
                        @{NSAccessibilityAnnouncementKey: hint, NSAccessibilityPriorityKey: @(NSAccessibilityPriorityMedium)});
                }
            });
        });
        dispatch_async(dispatch_get_main_queue(), ^{
            [app stop:nil];
            [app postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint modifierFlags:0
                timestamp:0 windowNumber:0 context:nil subtype:0 data1:0 data2:0] atStart:YES];
        });
    }];
    [app run];
    [color stopRunning];
    const BOOL finished = !closed;
    window.delegate = nil;
    [window close];
    return finished;
}
