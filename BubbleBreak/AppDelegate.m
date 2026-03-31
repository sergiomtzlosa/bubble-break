#import "AppDelegate.h"
#import "BBGameView.h"
#import "MainMenuScene.h"
#import "GameScene.h"
#import "GameSettings.h"
#import "HelpScene.h"
#import "HighScoreScene.h"
#import "LevelSelectScene.h"
#import "BBUITests.h"

@interface AppDelegate ()
@property (nonatomic, strong) NSWindow *window;
@property (nonatomic, strong) BBGameView *skView;
@end

@implementation AppDelegate

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
    [self buildMenuBar];

    NSRect frame = NSMakeRect(0, 0, 1024, 768);
    NSWindowStyleMask style = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable;
    NSWindow *window = [[NSWindow alloc] initWithContentRect:frame
                                                   styleMask:style
                                                     backing:NSBackingStoreBuffered
                                                       defer:NO];
    window.title = @"Bubble Break";
    window.backgroundColor = [NSColor blackColor];
    [window center];

    BBGameView *view = [[BBGameView alloc] initWithFrame:frame];
    // Keep painter's order (zPosition, then child order) deterministic. With sibling order
    // ignored, equal-depth nodes — e.g. a row pill and its text, or a keycap and its label —
    // can be batched in either order and text may end up painted behind its background.
    view.ignoresSiblingOrder = NO;
    window.contentView = view;
    window.acceptsMouseMovedEvents = YES;

    SKScene *scene = nil;
    NSArray<NSString *> *args = [[NSProcessInfo processInfo] arguments];
    NSString *sceneName = nil;
    NSUInteger sceneIdx = [args indexOfObject:@"--scene"];
    if (sceneIdx != NSNotFound && sceneIdx + 1 < args.count) {
        sceneName = args[sceneIdx + 1];
    }
    BOOL autostart = [args containsObject:@"--autostart"] || [sceneName isEqualToString:@"game"];

    if (autostart) {
        NSInteger level = 1;
        NSUInteger idx = [args indexOfObject:@"--level"];
        if (idx != NSNotFound && idx + 1 < args.count) {
            level = MAX(1, MIN(100, [args[idx + 1] integerValue]));
        }
        GameSettings *settings = [GameSettings shared];
        scene = [[GameScene alloc] initWithSize:frame.size
                                          level:level
                                     difficulty:settings.difficulty
                                 characterIndex:settings.characterIndex
                                     totalScore:0];
    } else if ([sceneName isEqualToString:@"help"]) {
        scene = [[HelpScene alloc] initWithSize:frame.size];
    } else if ([sceneName isEqualToString:@"scores"]) {
        scene = [[HighScoreScene alloc] initWithSize:frame.size];
    } else if ([sceneName isEqualToString:@"levels"]) {
        scene = [[LevelSelectScene alloc] initWithSize:frame.size];
    } else {
        scene = [[MainMenuScene alloc] initWithSize:frame.size];
    }
    scene.scaleMode = SKSceneScaleModeResizeFill;
    [view presentScene:scene];

    [window makeKeyAndOrderFront:nil];
    [window makeFirstResponder:view];
    [NSApp activateIgnoringOtherApps:YES];

    self.window = window;
    self.skView = view;

    if ([args containsObject:@"--uitest"]) {
        int code = [BBUITests runWithView:view];
        exit(code);
    }

    // Debug: --keys "125,126,36" feeds synthetic key presses to the current scene
    // (keyDown then keyUp) 0.25 s apart, so --screenshot can capture post-navigation state.
    NSUInteger keysIdx = [args indexOfObject:@"--keys"];
    if (keysIdx != NSNotFound && keysIdx + 1 < args.count) {
        NSString *keysArg = args[keysIdx + 1];
        NSArray<NSString *> *parts = [keysArg componentsSeparatedByString:@","];
        for (NSUInteger i = 0; i < parts.count; i++) {
            NSString *part = [parts[i] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            if (part.length == 0) continue;
            // A trailing "!" holds the key down (no keyUp), e.g. --keys "2!" to keep walking.
            BOOL hold = [part hasSuffix:@"!"];
            if (hold) part = [part substringToIndex:part.length - 1];
            unsigned short code = (unsigned short)[part integerValue];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((0.25 + 0.20 * i) * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                SKScene *cur = view.scene;
                if (!cur) return;
                NSEvent *down = [NSEvent keyEventWithType:NSEventTypeKeyDown
                                                 location:NSZeroPoint
                                            modifierFlags:0
                                                timestamp:0
                                             windowNumber:window.windowNumber
                                                  context:nil
                                               characters:@""
                              charactersIgnoringModifiers:@""
                                                isARepeat:NO
                                                  keyCode:code];
                [cur keyDown:down];
                if (hold) return;
                NSEvent *up = [NSEvent keyEventWithType:NSEventTypeKeyUp
                                               location:NSZeroPoint
                                          modifierFlags:0
                                              timestamp:0
                                           windowNumber:window.windowNumber
                                                context:nil
                                             characters:@""
                            charactersIgnoringModifiers:@""
                                              isARepeat:NO
                                                keyCode:code];
                [cur keyUp:up];
            });
        }
    }

    // Debug: --click "x,y" synthesises a mouse move then click at scene coordinates.
    NSUInteger clickIdx = [args indexOfObject:@"--click"];
    if (clickIdx != NSNotFound && clickIdx + 1 < args.count) {
        NSArray<NSString *> *xy = [args[clickIdx + 1] componentsSeparatedByString:@","];
        if (xy.count == 2) {
            // Argument is in scene coordinates; convert to window coordinates like a real click.
            CGPoint scenePt = CGPointMake([xy[0] doubleValue], [xy[1] doubleValue]);
            NSPoint loc = scenePt;
            SKScene *clickScene = view.scene;
            if (clickScene) {
                CGPoint vp = [view convertPoint:scenePt fromScene:clickScene];
                loc = [view convertPoint:vp toView:nil];
            }
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                SKScene *cur = view.scene;
                if (!cur) return;
                NSEvent *move = [NSEvent mouseEventWithType:NSEventTypeMouseMoved
                                                   location:loc
                                              modifierFlags:0
                                                  timestamp:0
                                               windowNumber:window.windowNumber
                                                    context:nil
                                                eventNumber:0
                                                 clickCount:0
                                                   pressure:0];
                [cur mouseMoved:move];
            });
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                SKScene *cur = view.scene;
                if (!cur) return;
                NSEvent *down = [NSEvent mouseEventWithType:NSEventTypeLeftMouseDown
                                                    location:loc
                                               modifierFlags:0
                                                   timestamp:0
                                                windowNumber:window.windowNumber
                                                     context:nil
                                                 eventNumber:1
                                                  clickCount:1
                                                    pressure:1.0];
                NSEvent *up = [NSEvent mouseEventWithType:NSEventTypeLeftMouseUp
                                                  location:loc
                                             modifierFlags:0
                                                 timestamp:0
                                              windowNumber:window.windowNumber
                                                   context:nil
                                               eventNumber:2
                                                clickCount:1
                                                  pressure:0.0];
                [cur mouseDown:down];
                [cur mouseUp:up];
            });
        }
    }

    NSUInteger shotIdx = [args indexOfObject:@"--screenshot"];
    if (shotIdx != NSNotFound && shotIdx + 1 < args.count) {
        NSString *path = args[shotIdx + 1];
        double delay = 0.9;
        NSUInteger delayIdx = [args indexOfObject:@"--delay"];
        if (delayIdx != NSNotFound && delayIdx + 1 < args.count) {
            delay = MAX(0.2, [args[delayIdx + 1] doubleValue]);
        }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self snapshotScene:(view.scene ?: scene) fromView:view toPath:path];
        });
    }
}

- (void)snapshotScene:(SKScene *)scene fromView:(SKView *)view toPath:(NSString *)path {
    SKTexture *texture = [view textureFromNode:scene];
    CGImageRef cgImage = texture.CGImage;
    if (!cgImage) {
        NSLog(@"Bubble Break: screenshot failed (no image)");
        [NSApp terminate:nil];
        return;
    }
    NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithCGImage:cgImage];
    NSData *data = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    BOOL ok = [data writeToFile:path atomically:YES];
    NSLog(@"Bubble Break: screenshot %@ -> %@", ok ? @"saved" : @"failed", path);
    [NSApp terminate:nil];
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender {
    return YES;
}

- (BOOL)applicationSupportsSecureRestorableState:(NSApplication *)app {
    return YES;
}

- (void)buildMenuBar {
    NSMenu *menuBar = [[NSMenu alloc] init];
    NSMenuItem *appItem = [[NSMenuItem alloc] init];
    [menuBar addItem:appItem];

    NSMenu *appMenu = [[NSMenu alloc] init];
    NSMenuItem *about = [[NSMenuItem alloc] initWithTitle:@"About Bubble Break"
                                                  action:@selector(orderFrontStandardAboutPanel:)
                                           keyEquivalent:@""];
    [appMenu addItem:about];
    [appMenu addItem:[NSMenuItem separatorItem]];
    NSMenuItem *quit = [[NSMenuItem alloc] initWithTitle:@"Quit Bubble Break"
                                                 action:@selector(terminate:)
                                          keyEquivalent:@"q"];
    [appMenu addItem:quit];
    appItem.submenu = appMenu;
    NSApp.mainMenu = menuBar;
}

@end
