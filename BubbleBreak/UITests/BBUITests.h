#import <Cocoa/Cocoa.h>
#import <SpriteKit/SpriteKit.h>

// In-app UI test harness, launched with `--uitest`.
// Runs model + scene/input tests synchronously on the main thread and returns
// the process exit code (0 = all passed, 1 = at least one failure).
@interface BBUITests : NSObject
+ (int)runWithView:(SKView *)view;
@end
