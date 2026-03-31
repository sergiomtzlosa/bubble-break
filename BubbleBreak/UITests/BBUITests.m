#import "BBUITests.h"
#import "BBCommon.h"
#import "BBTheme.h"
#import "BBShapes.h"
#import "LevelsManager.h"
#import "LevelConfig.h"
#import "BubbleNode.h"
#import "ShooterNode.h"
#import "CharacterCatalog.h"
#import "ScoreStore.h"
#import "GameSettings.h"
#import "AudioEngine.h"
#import "MainMenuScene.h"
#import "GameScene.h"
#import "HelpScene.h"
#import "HighScoreScene.h"
#import "LevelSelectScene.h"
#import <AVFoundation/AVFoundation.h>
#import <objc/message.h>
#include <stdio.h>

static NSInteger gBBPassed = 0;
static NSInteger gBBFailed = 0;

static void BBCheck(BOOL cond, NSString *name, NSString *detail) {
    if (cond) {
        gBBPassed++;
        printf("[PASS] %s\n", name.UTF8String);
    } else {
        gBBFailed++;
        printf("[FAIL] %s%s%s\n", name.UTF8String, detail.length ? " — " : "", detail.UTF8String);
    }
    fflush(stdout);
}

static void BBCheckInt(NSInteger actual, NSInteger expected, NSString *name) {
    BBCheck(actual == expected, name,
            [NSString stringWithFormat:@"expected %ld, got %ld", (long)expected, (long)actual]);
}

static void BBSection(NSString *title) {
    printf("\n-- %s --\n", title.UTF8String);
    fflush(stdout);
}

// Key codes
enum {
    kKeyA = 0, kKeyD = 2, kKeyQ = 12, kKeyP = 35, kKeyReturn = 36, kKeyM = 46,
    kKeySpace = 49, kKeyEsc = 53,
    kKeyLeft = 123, kKeyRight = 124, kKeyDown = 125, kKeyUp = 126,
};

static NSEvent *BBKeyEvent(NSInteger type, unsigned short code) {
    return [NSEvent keyEventWithType:(NSEventType)type
                            location:NSZeroPoint
                       modifierFlags:0
                           timestamp:0
                        windowNumber:0
                             context:nil
                          characters:@""
         charactersIgnoringModifiers:@""
                           isARepeat:NO
                             keyCode:code];
}

static void BBKeyDown(SKScene *scene, unsigned short code) {
    [scene keyDown:BBKeyEvent(NSEventTypeKeyDown, code)];
}

static void BBKeyUp(SKScene *scene, unsigned short code) {
    [scene keyUp:BBKeyEvent(NSEventTypeKeyUp, code)];
}

// Builds a mouse event whose locationInWindow maps back to `scenePoint`
// (scene → view → window base coordinates), exactly like a real AppKit event.
static NSEvent *BBMouseEvent(SKScene *scene, CGPoint scenePoint, NSEventType type) {
    NSPoint winPoint = scenePoint;
    SKView *view = scene.view;
    if (view) {
        CGPoint viewPoint = [view convertPoint:scenePoint fromScene:scene];
        winPoint = [view convertPoint:viewPoint toView:nil];
    }
    return [NSEvent mouseEventWithType:type
                              location:winPoint
                         modifierFlags:0
                             timestamp:0
                          windowNumber:0
                               context:nil
                           eventNumber:0
                            clickCount:1
                              pressure:(type == NSEventTypeLeftMouseDown ? 1.0 : 0.0)];
}

static void BBMouseMoveTo(SKScene *scene, CGPoint scenePoint) {
    [scene mouseMoved:BBMouseEvent(scene, scenePoint, NSEventTypeMouseMoved)];
}

static void BBMouseClickAt(SKScene *scene, CGPoint scenePoint) {
    [scene mouseDown:BBMouseEvent(scene, scenePoint, NSEventTypeLeftMouseDown)];
    [scene mouseUp:BBMouseEvent(scene, scenePoint, NSEventTypeLeftMouseUp)];
}

static CGFloat BBColorBrightness(NSColor *color) {
    NSColor *rgb = [color colorUsingColorSpace:[NSColorSpace sRGBColorSpace]];
    if (!rgb) return 0.0;
    return (rgb.redComponent + rgb.greenComponent + rgb.blueComponent) / 3.0;
}

static NSData *BBTexturePixels(SKTexture *tex) {
    CGImageRef img = tex.CGImage;
    if (!img) return nil;
    CGDataProviderRef provider = CGImageGetDataProvider(img);
    return provider ? (__bridge_transfer NSData *)CGDataProviderCopyData(provider) : nil;
}

// Recursive lookup by name (SKNode's plain child lookup only checks direct children).
static SKNode *BBFindNode(SKNode *root, NSString *name) {
    if ([root.name isEqualToString:name]) return root;
    for (SKNode *child in root.children) {
        SKNode *found = BBFindNode(child, name);
        if (found) return found;
    }
    return nil;
}

static void BBCollectNodesNamed(SKNode *root, NSString *name, NSMutableArray<SKNode *> *out) {
    if ([root.name isEqualToString:name]) [out addObject:root];
    for (SKNode *child in root.children) BBCollectNodesNamed(child, name, out);
}

// Accumulated frames of two siblings (direct children of the same parent) overlap?
static BOOL BBSiblingFramesOverlap(SKNode *a, SKNode *b) {
    CGRect fa = [a calculateAccumulatedFrame];
    CGRect fb = [b calculateAccumulatedFrame];
    return CGRectIntersectsRect(CGRectInset(fa, 0.5, 0.5), CGRectInset(fb, 0.5, 0.5));
}

@interface BBUITests ()
@property (nonatomic, strong) SKView *view;
@end

@implementation BBUITests

#pragma mark - Entry point

+ (int)runWithView:(SKView *)view {
    BBUITests *runner = [BBUITests new];
    runner.view = view;
    return [runner runAll];
}

- (int)runAll {
    printf("== Bubble Break UI Tests ==\n");

    // ---- backup user defaults touched by the tests
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSArray<NSString *> *keys = @[@"BBHighScores", @"BBDifficulty", @"BBCharacterIndex",
                                  @"BBMusicVolume", @"BBSFXVolume"];
    NSMutableDictionary *backup = [NSMutableDictionary dictionary];
    for (NSString *k in keys) {
        id v = [defaults objectForKey:k];
        if (v) backup[k] = v;
    }
    [defaults removeObjectForKey:@"BBHighScores"];
    GameSettings *settings = [GameSettings shared];
    settings.difficulty = BBDifficultyEasy;
    settings.characterIndex = 0;
    [settings save];

    [self testLevels];
    [self testCharacterCatalog];
    [self testBubbleNode];
    [self testScoreStore];
    [self testSettings];
    [self testAudio];
    [self testMenuAndNavigation];
    [self testLevelSelectPlay];
    [self testMenuTextStability];
    [self testTextStackingAndLegends];
    [self testCharacterWalkPoses];
    [self testWalkingAnimation];
    [self testMenuMouse];
    [self testLevelSelectMouse];
    [self testPause];
    [self testGameplay];
    [self testLivesAndGameOverByCollision];
    [self testVictory];

    // ---- restore user defaults
    for (NSString *k in keys) {
        if (backup[k]) [defaults setObject:backup[k] forKey:k];
        else [defaults removeObjectForKey:k];
    }
    [defaults synchronize];
    settings.difficulty = backup[@"BBDifficulty"] ? (BBDifficulty)[backup[@"BBDifficulty"] integerValue] : BBDifficultyEasy;
    settings.characterIndex = backup[@"BBCharacterIndex"] ? [backup[@"BBCharacterIndex"] integerValue] : 0;
    settings.musicVolume = backup[@"BBMusicVolume"] ? [backup[@"BBMusicVolume"] floatValue] : 0.55f;
    settings.sfxVolume = backup[@"BBSFXVolume"] ? [backup[@"BBSFXVolume"] floatValue] : 0.8f;
    [[AudioEngine shared] stopMusic];

    printf("\n== %ld passed, %ld failed ==\n", (long)gBBPassed, (long)gBBFailed);
    fflush(stdout);
    return gBBFailed == 0 ? 0 : 1;
}

#pragma mark - Model tests

- (void)testLevels {
    BBSection(@"LevelsManager");
    BBCheckInt([LevelsManager totalLevels], 100, @"levels.total == 100");

    BOOL allValid = YES;
    NSString *badDetail = nil;
    double sumSpeed[3] = {0, 0, 0};
    double sumCount[3] = {0, 0, 0};
    for (NSInteger diff = 0; diff < 3 && allValid; diff++) {
        for (NSInteger lv = 1; lv <= 100; lv++) {
            LevelConfig *c = [LevelsManager configForLevel:lv difficulty:(BBDifficulty)diff];
            LevelConfig *c2 = [LevelsManager configForLevel:lv difficulty:(BBDifficulty)diff];
            BOOL ok = c && c2
                && c.level == lv && c.difficulty == diff
                && c.seed == c2.seed
                && c.initialBubbles == c2.initialBubbles
                && fabs(c.timeLimit - c2.timeLimit) < 1e-9
                && fabs(c.speedScale - c2.speedScale) < 1e-9
                && fabs(c.sizeScale - c2.sizeScale) < 1e-9
                && fabs(c.baseHue - c2.baseHue) < 1e-9
                && [c.shapeTypes isEqualToArray:c2.shapeTypes]
                && c.initialBubbles >= 1 && c.initialBubbles <= 20
                && c.timeLimit >= 30.0 && c.timeLimit <= 200.0
                && c.speedScale > 0.5 && c.speedScale < 3.0
                && c.sizeScale > 0.5 && c.sizeScale < 2.0
                && c.baseHue >= 0.0 && c.baseHue <= 1.0
                && c.shapeTypes.count > 0 && c.shapeTypes.count <= BBShapeCount;
            for (NSNumber *s in c.shapeTypes) {
                if (s.integerValue < 0 || s.integerValue >= BBShapeCount) ok = NO;
            }
            if ([NSSet setWithArray:c.shapeTypes].count != c.shapeTypes.count) ok = NO;
            if (!ok) {
                allValid = NO;
                badDetail = [NSString stringWithFormat:@"level %ld difficulty %ld", (long)lv, (long)diff];
                break;
            }
            sumSpeed[diff] += c.speedScale;
            sumCount[diff] += c.initialBubbles;
        }
    }
    BBCheck(allValid, @"levels.all 300 configs valid, in range and deterministic", badDetail);
    BBCheck(sumSpeed[0] < sumSpeed[1] && sumSpeed[1] < sumSpeed[2],
            @"levels.speed scales up with difficulty", nil);
    BBCheck(sumCount[0] < sumCount[1] && sumCount[1] < sumCount[2],
            @"levels.bubble count scales up with difficulty", nil);

    LevelConfig *e = [LevelsManager configForLevel:10 difficulty:BBDifficultyEasy];
    LevelConfig *m = [LevelsManager configForLevel:10 difficulty:BBDifficultyMedium];
    LevelConfig *h = [LevelsManager configForLevel:10 difficulty:BBDifficultyHard];
    BBCheck(e.seed != m.seed && m.seed != h.seed && e.seed != h.seed,
            @"levels.seeds differ per difficulty", nil);
    BBCheck([LevelsManager configForLevel:0 difficulty:BBDifficultyEasy].level == 1,
            @"levels.level clamps below 1", nil);
    BBCheck([LevelsManager configForLevel:999 difficulty:BBDifficultyEasy].level == 100,
            @"levels.level clamps above 100", nil);
    LevelConfig *first = [LevelsManager configForLevel:1 difficulty:BBDifficultyEasy];
    LevelConfig *last = [LevelsManager configForLevel:100 difficulty:BBDifficultyHard];
    BBCheck(last.initialBubbles > first.initialBubbles && last.speedScale > first.speedScale,
            @"levels.later levels are denser and faster", nil);
}

- (void)testCharacterCatalog {
    BBSection(@"CharacterCatalog");
    NSArray<BBCharacter *> *chars = [CharacterCatalog characters];
    BBCheckInt((NSInteger)chars.count, 6, @"characters.count == 6");

    NSMutableSet *names = [NSMutableSet set];
    NSMutableSet *taglines = [NSMutableSet set];
    NSMutableSet *textures = [NSMutableSet set];
    BOOL ok = YES;
    NSString *bad = nil;
    for (NSInteger i = 0; i < (NSInteger)chars.count; i++) {
        BBCharacter *ch = chars[i];
        SKTexture *tex = [CharacterCatalog textureAtIndex:i];
        SKNode *node = [CharacterCatalog characterNodeAtIndex:i];
        BOOL good = ch.name.length > 0 && ch.tagline.length > 0
            && ch.bodyColor != nil && ch.accentColor != nil
            && ch.accessory >= 0 && ch.accessory <= 5
            && tex != nil && ![textures containsObject:tex]
            && [node isKindOfClass:[SKSpriteNode class]]
            && fabs(node.frame.size.width - BB_CHAR_WIDTH) < 1.0
            && fabs(node.frame.size.height - BB_CHAR_HEIGHT) < 1.0;
        if (!good) { ok = NO; bad = [NSString stringWithFormat:@"index %ld (%@)", (long)i, ch.name]; break; }
        [textures addObject:tex];
        [names addObject:ch.name];
        [taglines addObject:ch.tagline];
    }
    BBCheck(ok, @"characters.all 6 have unique art, colors, taglines and 72x84 nodes", bad);
    BBCheckInt((NSInteger)names.count, 6, @"characters.names are unique");
    BBCheckInt((NSInteger)taglines.count, 6, @"characters.taglines are unique");

    BBCheck([CharacterCatalog characterAtIndex:6] == chars[0], @"characters.wrap at +count", nil);
    BBCheck([CharacterCatalog characterAtIndex:-1] == chars[5], @"characters.wrap at -1", nil);
    BBCheck([[CharacterCatalog nameAtIndex:7] isEqualToString:chars[1].name], @"characters.nameAtIndex wraps", nil);
    BBCheck([CharacterCatalog textureAtIndex:6] == [CharacterCatalog textureAtIndex:0],
            @"characters.textureAtIndex wraps & caches", nil);
    BBCheck([chars[0].name isEqualToString:@"Bolt"] && [chars[0].tagline isEqualToString:@"The Spark"],
            @"characters.first is Bolt, The Spark", nil);

    // Character node can be attached & re-attached (menu + shooter use it)
    SKNode *holder = [SKNode node];
    [holder addChild:[CharacterCatalog characterNodeAtIndex:3]];
    BBCheck(holder.children.count == 1, @"characters.node can be attached to a parent", nil);
}

- (void)testBubbleNode {
    BBSection(@"BubbleNode");
    NSColor *pink = BBHex(0xFF6FA5, 1.0);
    BubbleNode *b = [[BubbleNode alloc] initWithRadius:46 shapeType:BBShapeCircle color:pink tier:3 seed:1234];
    BBCheck(fabs(b.bubbleRadius - 46.0) < 0.001 && b.tier == 3 && b.shapeType == BBShapeCircle && b.shapeSeed == 1234,
            @"bubble.initial properties", nil);
    BBCheck([b.name isEqualToString:@"bubble"] && b.children.count == 1
            && [b.children.firstObject isKindOfClass:[SKSpriteNode class]],
            @"bubble.has glossy body sprite", nil);
    SKSpriteNode *body = (SKSpriteNode *)b.children.firstObject;
    BBCheck(body.size.width > 92.0 && fabs(body.size.width - body.size.height) < 0.01,
            @"bubble.body texture padded around radius", nil);

    b.velocity = CGVectorMake(100, 90);
    NSArray<BubbleNode *> *kids = [b splitBubble];
    BBCheckInt((NSInteger)kids.count, 2, @"bubble.large splits into 2");
    BubbleNode *k0 = kids.firstObject, *k1 = kids.lastObject;
    BOOL kidOK = kids.count == 2
        && k0.tier == 2 && k1.tier == 2
        && fabs(k0.bubbleRadius - 46.0 * 0.62) < 0.001 && fabs(k1.bubbleRadius - 46.0 * 0.62) < 0.001
        && k0.shapeType == BBShapeCircle && k1.shapeType == BBShapeCircle
        && [k0.bubbleColor isEqual:pink] && [k1.bubbleColor isEqual:pink]
        && k0.shapeSeed != k1.shapeSeed && k0.shapeSeed != b.shapeSeed
        && hypot(k0.velocity.dx, k0.velocity.dy) > 1.0 && hypot(k1.velocity.dx, k1.velocity.dy) > 1.0
        && (k0.velocity.dx < 0) != (k1.velocity.dx < 0);
    BBCheck(kidOK, @"bubble.children are medium, smaller, same color, bounce apart", nil);

    NSArray<BubbleNode *> *grand = [k0 splitBubble];
    BBCheck(grand.count == 2 && grand[0].tier == 1 && grand[1].tier == 1
            && fabs(grand[0].bubbleRadius - 46.0 * 0.62 * 0.62) < 0.001,
            @"bubble.medium splits into 2 small", nil);
    BBCheck([grand[0] splitBubble].count == 0, @"bubble.small pops (no split)", nil);

    // movement + bouncing
    BubbleNode *mv = [[BubbleNode alloc] initWithRadius:20 shapeType:BBShapeStar color:pink tier:1 seed:55];
    CGRect bounds = CGRectMake(0, 24, 1024, 600); // maxX 1024, maxY 624
    mv.position = CGPointMake(50, 50);
    mv.velocity = CGVectorMake(-120, -80);
    [mv updateMovementWithDelta:1.0 bounds:bounds];
    BBCheck(fabs(mv.position.x - 20.0) < 0.01 && mv.velocity.dx > 0
            && fabs(mv.position.y - 44.0) < 0.01 && mv.velocity.dy > 0,
            @"bubble.bounces off left and bottom walls", nil);
    mv.position = CGPointMake(1000, 610);
    mv.velocity = CGVectorMake(200, 150);
    [mv updateMovementWithDelta:1.0 bounds:bounds];
    BBCheck(fabs(mv.position.x - 1004.0) < 0.01 && mv.velocity.dx < 0
            && fabs(mv.position.y - 604.0) < 0.01 && mv.velocity.dy < 0,
            @"bubble.bounces off right and top walls", nil);
    mv.position = CGPointMake(500, 300);
    mv.velocity = CGVectorMake(60, 40);
    [mv updateMovementWithDelta:0.5 bounds:bounds];
    BBCheck(fabs(mv.position.x - 530.0) < 0.01 && fabs(mv.position.y - 320.0) < 0.01
            && mv.velocity.dx == 60 && mv.velocity.dy == 40,
            @"bubble.moves freely inside bounds", nil);
}

- (void)testScoreStore {
    BBSection(@"ScoreStore");
    BBCheck([ScoreStore topScores].count == 0, @"scores.start empty", nil);
    BBCheck(![ScoreStore addScore:0 level:1 difficulty:BBDifficultyEasy character:@"Bolt"],
            @"scores.zero score is rejected", nil);
    BBCheck(![ScoreStore addScore:-5 level:1 difficulty:BBDifficultyEasy character:@"Bolt"],
            @"scores.negative score is rejected", nil);
    BBCheck([ScoreStore topScores].count == 0, @"scores.nothing stored after rejects", nil);

    BOOL a = [ScoreStore addScore:500 level:3 difficulty:BBDifficultyEasy character:@"Bolt"];
    BOOL b = [ScoreStore addScore:1500 level:9 difficulty:BBDifficultyHard character:@"Nova"];
    BOOL c = [ScoreStore addScore:900 level:6 difficulty:BBDifficultyMedium character:@"Ember"];
    NSArray<NSDictionary *> *top = [ScoreStore topScores];
    BOOL sorted = a && b && c && top.count == 3
        && [top[0][@"score"] integerValue] == 1500 && [top[1][@"score"] integerValue] == 900
        && [top[2][@"score"] integerValue] == 500;
    BBCheck(sorted, @"scores.add inserts and sorts descending", nil);
    NSDictionary *first = top.firstObject;
    BBCheck([first[@"level"] integerValue] == 9 && [first[@"difficulty"] integerValue] == 2
            && [first[@"character"] isEqualToString:@"Nova"] && first[@"date"] != nil,
            @"scores.entry stores level, difficulty, character, date", nil);

    for (NSInteger i = 1; i <= 7; i++) {
        [ScoreStore addScore:i * 100 level:i difficulty:BBDifficultyEasy character:@"Mint"];
    }
    top = [ScoreStore topScores];
    BBCheck(top.count == 10 && [top.lastObject[@"score"] integerValue] == 100,
            @"scores.board caps at 10 entries", nil);
    BOOL low = [ScoreStore addScore:50 level:2 difficulty:BBDifficultyHard character:@"Rosa"];
    top = [ScoreStore topScores];
    BBCheck(!low && top.count == 10 && [top.lastObject[@"score"] integerValue] == 100,
            @"scores.low score rejected once board is full", nil);
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"BBHighScores"];
}

- (void)testSettings {
    BBSection(@"GameSettings");
    GameSettings *s = [GameSettings shared];
    BBCheck(s == [GameSettings shared], @"settings.is a singleton", nil);
    s.difficulty = BBDifficultyHard;
    s.characterIndex = 4;
    s.musicVolume = 0.33f;
    s.sfxVolume = 0.66f;
    [s save];
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    BBCheck([d integerForKey:@"BBDifficulty"] == 2 && [d integerForKey:@"BBCharacterIndex"] == 4
            && fabs([d floatForKey:@"BBMusicVolume"] - 0.33f) < 0.001f
            && fabs([d floatForKey:@"BBSFXVolume"] - 0.66f) < 0.001f,
            @"settings.save persists difficulty, character and volumes", nil);
    s.difficulty = BBDifficultyEasy;
    s.characterIndex = 0;
    s.musicVolume = 0.55f;
    s.sfxVolume = 0.8f;
    [s save];
    BBCheck([d integerForKey:@"BBDifficulty"] == 0 && [d integerForKey:@"BBCharacterIndex"] == 0,
            @"settings.restore defaults persists", nil);
}

- (void)testAudio {
    BBSection(@"AudioEngine");
    AudioEngine *audio = [AudioEngine shared];
    BBCheck(audio != nil && audio == [AudioEngine shared], @"audio.is a singleton", nil);
    [audio setMusicVolume:0.5f];
    [audio setSFXVolume:0.6f];
    AVAudioMixerNode *mixer = [audio valueForKey:@"musicMixer"];
    BBCheck(mixer != nil && fabs(mixer.volume - 0.35f) < 0.001f,
            @"audio.music mixer runs at 0.7 x music volume",
            [NSString stringWithFormat:@"mixer=%.3f", mixer.volume]);
    [audio setMusicMuted:YES];
    BOOL mutedOK = mixer.volume < 0.0001f;
    [audio setMusicMuted:NO];
    BOOL restoredOK = fabs(mixer.volume - 0.35f) < 0.001f;
    [audio setMusicVolume:0.3f];
    BOOL volumeOK = fabs(mixer.volume - 0.21f) < 0.001f;
    [audio setMusicMuted:YES];
    [audio setMusicVolume:0.5f];
    BOOL staysMutedOK = mixer.volume < 0.0001f;
    [audio setMusicMuted:NO];
    BBCheck(mutedOK && restoredOK && volumeOK && staysMutedOK,
            @"audio.setMusicMuted silences the music mixer and unmuting restores the user's volume",
            [NSString stringWithFormat:@"muted=%d restored=%d volume=%d staysMuted=%d mixer=%.3f",
             mutedOK, restoredOK, volumeOK, staysMutedOK, mixer.volume]);
    [audio startMusicForDifficulty:BBDifficultyEasy];
    for (NSInteger d = 0; d < 3; d++) {
        [audio startMusicForDifficulty:(BBDifficulty)d];
    }
    for (NSInteger t = BBSFXShoot; t <= BBSFXBack; t++) {
        [audio playSFX:(BBSFXType)t];
    }
    [audio stopMusic];
    [audio stopMusic];
    BBCheck(YES, @"audio.music, sfx and volume calls run without crashing", nil);
}

#pragma mark - Scene helpers

- (void)pump:(NSTimeInterval)seconds {
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:seconds];
    NSInteger guard = 0;
    while ([deadline timeIntervalSinceNow] > 0 && guard < 200000) {
        [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
        guard++;
    }
}

// Waits until `view.scene` is of the given class (and not `old`), has been built
// by didMoveToView (has children), and has rendered for a few frames.
- (SKScene *)waitForSceneClass:(Class)cls differentFrom:(SKScene *)old timeout:(NSTimeInterval)timeout {
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:timeout];
    while ([deadline timeIntervalSinceNow] > 0) {
        SKScene *cur = self.view.scene;
        if (cur && (!cls || [cur isKindOfClass:cls]) && cur != old && cur.children.count > 0) {
            [self pump:0.12];
            cur = self.view.scene;
            if (cur && (!cls || [cur isKindOfClass:cls]) && cur != old && cur.children.count > 0) return cur;
        }
        [self pump:0.02];
    }
    return nil;
}

- (SKScene *)presentSceneClass:(Class)cls {
    SKScene *scene = [[cls alloc] initWithSize:self.view.bounds.size];
    scene.scaleMode = SKSceneScaleModeResizeFill;
    [self.view presentScene:scene];
    return [self waitForSceneClass:cls differentFrom:nil timeout:4.0];
}

- (MainMenuScene *)freshMenu {
    GameSettings *s = [GameSettings shared];
    s.difficulty = BBDifficultyEasy;
    s.characterIndex = 0;
    s.musicVolume = 0.55f;
    s.sfxVolume = 0.8f;
    [s save];
    return (MainMenuScene *)[self presentSceneClass:[MainMenuScene class]];
}

#pragma mark - Menu & navigation

- (void)testMenuAndNavigation {
    BBSection(@"Main menu + navigation");
    GameSettings *s = [GameSettings shared];
    MainMenuScene *menu = [self freshMenu];
    BBCheck(menu != nil, @"menu.presents", menu ? nil : @"scene did not become ready");
    if (!menu) return;

    BBCheck(BBFindNode(menu, @"titleLabel") != nil
            && BBFindNode(menu, @"subtitleLabel") != nil
            && BBFindNode(menu, @"pedestal") != nil
            && BBFindNode(menu, @"previewName") != nil
            && BBFindNode(menu, @"previewTagline") != nil
            && BBFindNode(menu, @"bestLabel") != nil
            && BBFindNode(menu, @"featuresLabel") != nil,
            @"menu.has title, subtitle, showcase and footer nodes", nil);
    NSInteger missingRows = 0;
    for (NSInteger i = 0; i < 6; i++) {
        if (!BBFindNode(menu, [NSString stringWithFormat:@"menuPill%ld", (long)i])
            || !BBFindNode(menu, [NSString stringWithFormat:@"menuLabel%ld", (long)i])
            || !BBFindNode(menu, [NSString stringWithFormat:@"menuValue%ld", (long)i])) {
            missingRows++;
        }
    }
    BBCheckInt(missingRows, 0, @"menu.all 6 row pills, labels and values exist");

    SKLabelNode *previewName = (SKLabelNode *)BBFindNode(menu, @"previewName");
    SKLabelNode *previewTag = (SKLabelNode *)BBFindNode(menu, @"previewTagline");
    SKLabelNode *bestLabel = (SKLabelNode *)BBFindNode(menu, @"bestLabel");
    SKLabelNode *value2 = (SKLabelNode *)BBFindNode(menu, @"menuValue2");
    SKLabelNode *value3 = (SKLabelNode *)BBFindNode(menu, @"menuValue3");
    SKSpriteNode *pill0 = (SKSpriteNode *)BBFindNode(menu, @"menuPill0");
    SKSpriteNode *pill2 = (SKSpriteNode *)BBFindNode(menu, @"menuPill2");

    BBCheckInt([[menu valueForKey:@"selectedRow"] integerValue], 0, @"menu.starts on PLAY row");
    BBCheck([previewName.text isEqualToString:@"Bolt"] && [previewTag.text isEqualToString:@"The Spark"],
            @"menu.showcase starts with Bolt, The Spark", previewName.text);
    BBCheck([bestLabel.text containsString:@"------"], @"menu.best label shows placeholder with no scores", bestLabel.text);
    BBCheck([value2.text containsString:@"Bolt"] && [value3.text containsString:@"EASY"],
            @"menu.values show current character and difficulty", nil);
    SKTexture *selTex = pill0.texture;
    BBCheck(selTex != nil && pill2.texture != nil && selTex != pill2.texture,
            @"menu.selected pill uses a different texture from idle rows", nil);

    // vertical navigation with wrap
    BBKeyDown(menu, kKeyDown);
    BBCheckInt([[menu valueForKey:@"selectedRow"] integerValue], 1, @"menu.down moves to row 1");
    BBKeyDown(menu, kKeyUp);
    BBCheckInt([[menu valueForKey:@"selectedRow"] integerValue], 0, @"menu.up moves back to row 0");
    BBKeyDown(menu, kKeyUp);
    BBCheckInt([[menu valueForKey:@"selectedRow"] integerValue], 5, @"menu.up wraps to the last row");
    BBKeyDown(menu, kKeyDown);
    BBCheckInt([[menu valueForKey:@"selectedRow"] integerValue], 0, @"menu.down wraps to the first row");
    BBCheck(pill0.texture == selTex && pill2.texture != selTex,
            @"menu.pill texture follows selection", nil);

    // character row
    BBKeyDown(menu, kKeyDown);
    BBKeyDown(menu, kKeyDown);
    BBCheckInt([[menu valueForKey:@"selectedRow"] integerValue], 2, @"menu.navigates to CHARACTER row");
    BBKeyDown(menu, kKeyRight);
    BBCheckInt(s.characterIndex, 1, @"menu.right changes character to Ember");
    BBCheck([previewName.text isEqualToString:@"Ember"] && [previewTag.text isEqualToString:@"The Hotshot"],
            @"menu.showcase updates to Ember", previewName.text);
    BBCheck([value2.text containsString:@"Ember"], @"menu.character row label updates", value2.text);
    BBCheck([[NSUserDefaults standardUserDefaults] integerForKey:@"BBCharacterIndex"] == 1,
            @"menu.character choice is persisted", nil);
    BBKeyDown(menu, kKeyLeft);
    BBCheckInt(s.characterIndex, 0, @"menu.left changes character back to Bolt");
    BBCheck([previewName.text isEqualToString:@"Bolt"], @"menu.showcase returns to Bolt", previewName.text);

    // difficulty row
    BBKeyDown(menu, kKeyDown);
    BBCheckInt([[menu valueForKey:@"selectedRow"] integerValue], 3, @"menu.navigates to DIFFICULTY row");
    BBKeyDown(menu, kKeyRight);
    BBCheck(s.difficulty == BBDifficultyMedium, @"menu.right changes difficulty to MEDIUM", nil);
    BBCheck([value3.text containsString:@"MEDIUM"], @"menu.difficulty row label updates", value3.text);
    BBKeyDown(menu, kKeyRight);
    BBCheck(s.difficulty == BBDifficultyHard, @"menu.right changes difficulty to HARD", nil);
    BBKeyDown(menu, kKeyLeft);
    BBKeyDown(menu, kKeyLeft);
    BBCheck(s.difficulty == BBDifficultyEasy, @"menu.left returns difficulty to EASY", nil);

    // ---- Help screen
    BBKeyDown(menu, kKeyDown); // row 4 HELP
    BBKeyDown(menu, kKeyReturn);
    HelpScene *help = (HelpScene *)[self waitForSceneClass:[HelpScene class] differentFrom:menu timeout:4.0];
    BBCheck(help != nil, @"help.ENTER on HELP opens HelpScene", nil);
    if (help) {
        BBCheck(BBFindNode(help, @"titleLabel") != nil && BBFindNode(help, @"helpPanel") != nil
                && BBFindNode(help, @"promptLabel") != nil,
                @"help.has title, panel and prompt", nil);
        NSInteger headers = 0;
        for (NSString *h in @[@"header_CONTROLS", @"header_OBJECTIVE", @"header_DANGER",
                              @"header_BUBBLE EVOLUTION", @"header_LEVELS", @"header_SCORING"]) {
            if (BBFindNode(help, h)) headers++;
        }
        BBCheckInt(headers, 6, @"help.all 6 section headers exist");
        SKLabelNode *prompt = (SKLabelNode *)BBFindNode(help, @"promptLabel");
        BBCheck([prompt.text containsString:@"ENTER"] && [prompt.text containsString:@"ESC"],
                @"help.prompt mentions ENTER and ESC", prompt.text);
        BBCheck([prompt.text containsString:@"Click"], @"help.prompt mentions clicking to return", prompt.text);
        BBCheck(BBFindNode(help, @"helpRow_← →") != nil && BBFindNode(help, @"helpRow_SPACE") != nil
                && BBFindNode(help, @"helpRow_P / ESC") != nil && BBFindNode(help, @"helpRow_ENTER") != nil
                && BBFindNode(help, @"helpRow_ESC") != nil && BBFindNode(help, @"helpRow_CLICK") != nil,
                @"help.all 6 control rows exist (including P / ESC pause)", nil);
        SKLabelNode *pauseRow = (SKLabelNode *)BBFindNode(help, @"helpRow_P / ESC");
        BBCheck(pauseRow != nil && [pauseRow.text containsString:@"Pause"],
                @"help.pause row explains pausing during play", pauseRow.text);

        BBKeyDown(help, kKeyEsc);
        MainMenuScene *menu2 = (MainMenuScene *)[self waitForSceneClass:[MainMenuScene class] differentFrom:help timeout:4.0];
        BBCheck(menu2 != nil, @"help.ESC returns to the main menu", nil);
        if (!menu2) return;
        menu = menu2;
        BBCheck([((SKLabelNode *)BBFindNode(menu, @"previewName")).text isEqualToString:@"Bolt"],
                @"menu.returning from help rebuilds showcase", nil);
    }

    // ---- High scores (empty board)
    for (NSInteger i = 0; i < 5; i++) BBKeyDown(menu, kKeyDown);
    BBCheckInt([[menu valueForKey:@"selectedRow"] integerValue], 5, @"menu.navigates to HIGH SCORES row");
    BBKeyDown(menu, kKeyReturn);
    HighScoreScene *scores = (HighScoreScene *)[self waitForSceneClass:[HighScoreScene class] differentFrom:menu timeout:4.0];
    BBCheck(scores != nil, @"scores.ENTER on HIGH SCORES opens HighScoreScene", nil);
    if (scores) {
        BBCheck(BBFindNode(scores, @"titleLabel") != nil && BBFindNode(scores, @"scorePanel") != nil
                && BBFindNode(scores, @"promptLabel") != nil,
                @"scores.has title, panel and prompt", nil);
        SKLabelNode *empty = (SKLabelNode *)BBFindNode(scores, @"emptyLabel");
        BBCheck(empty != nil && [empty.text containsString:@"No scores yet"],
                @"scores.empty board shows a friendly message", empty.text);
        BBCheck(BBFindNode(scores, @"scoreRow0") == nil, @"scores.no rows when board is empty", nil);
        BBKeyDown(scores, kKeyReturn);
        MainMenuScene *menu3 = (MainMenuScene *)[self waitForSceneClass:[MainMenuScene class] differentFrom:scores timeout:4.0];
        BBCheck(menu3 != nil, @"scores.ENTER returns to the main menu", nil);
        if (!menu3) return;
        menu = menu3;
        BBCheckInt([[menu valueForKey:@"selectedRow"] integerValue], 0, @"menu.fresh menu starts on PLAY");
    }

    // ---- Level select
    BBKeyDown(menu, kKeyDown); // row 1 LEVEL SELECT
    BBKeyDown(menu, kKeyReturn);
    LevelSelectScene *levels = (LevelSelectScene *)[self waitForSceneClass:[LevelSelectScene class] differentFrom:menu timeout:4.0];
    BBCheck(levels != nil, @"levels.ENTER on LEVEL SELECT opens LevelSelectScene", nil);
    if (levels) {
        BBCheck(BBFindNode(levels, @"titleLabel") != nil && BBFindNode(levels, @"subtitleLabel") != nil
                && BBFindNode(levels, @"selectedGlow") != nil,
                @"levels.has title, subtitle and selection glow", nil);
        SKLabelNode *sub = (SKLabelNode *)BBFindNode(levels, @"subtitleLabel");
        NSString *subText = sub.attributedText.string ?: sub.text;
        BBCheck([subText containsString:@"EASY"], @"levels.subtitle shows current difficulty", subText);
        NSInteger missing = 0;
        for (NSInteger i = 0; i < 100; i++) {
            if (!BBFindNode(levels, [NSString stringWithFormat:@"levelCell%ld", (long)i])
                || !BBFindNode(levels, [NSString stringWithFormat:@"levelLabel%ld", (long)i])) missing++;
        }
        BBCheckInt(missing, 0, @"levels.all 100 cells and labels exist");
        BBCheckInt([[levels valueForKey:@"selected"] integerValue], 0, @"levels.starts at level 1");

        SKSpriteNode *cell0 = (SKSpriteNode *)BBFindNode(levels, @"levelCell0");
        SKSpriteNode *cell1 = (SKSpriteNode *)BBFindNode(levels, @"levelCell1");
        SKLabelNode *lab0 = (SKLabelNode *)BBFindNode(levels, @"levelLabel0");
        SKLabelNode *lab1 = (SKLabelNode *)BBFindNode(levels, @"levelLabel1");
        SKLabelNode *lab99 = (SKLabelNode *)BBFindNode(levels, @"levelLabel99");
        SKSpriteNode *glow = (SKSpriteNode *)BBFindNode(levels, @"selectedGlow");
        BBCheck([lab0.text isEqualToString:@"1"] && [lab1.text isEqualToString:@"2"] && [lab99.text isEqualToString:@"100"],
                @"levels.cell labels run 1..100", nil);
        BBCheck(cell0.texture != cell1.texture && cell0.xScale > 1.02 && fabs(cell1.xScale - 1.0) < 0.001,
                @"levels.selected cell is highlighted and enlarged", nil);
        // Fixed font on every cell: selection is conveyed by color/scale/background only.
        BBCheck([lab0.fontName isEqualToString:BB_FONT_BOLD] && [lab1.fontName isEqualToString:BB_FONT_BOLD],
                @"levels.cell labels use one fixed font (BOLD)", [NSString stringWithFormat:@"%@ / %@", lab0.fontName, lab1.fontName]);
        BBCheck(BBColorBrightness(lab0.fontColor) < 0.35 && BBColorBrightness(lab1.fontColor) > 0.6,
                @"levels.selected label uses the dark selected color, idle labels stay light", nil);
        BBCheck(fabs(glow.position.x - cell0.position.x) < 0.01 && fabs(glow.position.y - cell0.position.y) < 0.01,
                @"levels.glow sits on the selected cell", nil);
        SKTexture *normalTex = cell1.texture;

        BBKeyDown(levels, kKeyRight);
        BBKeyDown(levels, kKeyRight);
        BBCheckInt([[levels valueForKey:@"selected"] integerValue], 2, @"levels.right moves selection");
        BBKeyDown(levels, kKeyDown);
        BBKeyDown(levels, kKeyDown);
        BBKeyDown(levels, kKeyDown);
        BBCheckInt([[levels valueForKey:@"selected"] integerValue], 32, @"levels.down moves selection");
        BBKeyDown(levels, kKeyLeft);
        BBCheckInt([[levels valueForKey:@"selected"] integerValue], 31, @"levels.left moves selection");
        BBKeyDown(levels, kKeyUp);
        BBCheckInt([[levels valueForKey:@"selected"] integerValue], 21, @"levels.up moves selection");

        SKSpriteNode *cell21 = (SKSpriteNode *)BBFindNode(levels, @"levelCell21");
        BBCheckInt((NSInteger)lround(cell21.position.x), 260 + 56, @"levels.cell 22 grid position x");
        BBCheckInt((NSInteger)lround(cell21.position.y), 606 - 2 * 56, @"levels.cell 22 grid position y");
        BBCheck(cell21.texture != normalTex && cell21.xScale > 1.02 && fabs(cell0.xScale - 1.0) < 0.001,
                @"levels.highlight moved to cell 22", nil);
        SKLabelNode *lab21 = (SKLabelNode *)BBFindNode(levels, @"levelLabel21");
        BBCheck([lab21.text isEqualToString:@"22"] && [lab21.fontName isEqualToString:BB_FONT_BOLD]
                && BBColorBrightness(lab21.fontColor) < 0.35 && BBColorBrightness(lab1.fontColor) > 0.6,
                @"levels.selected label is 22 with dark text on the fixed font",
                [NSString stringWithFormat:@"text=%@ font=%@", lab21.text, lab21.fontName]);
        BBCheck(fabs(glow.position.x - cell21.position.x) < 0.01 && fabs(glow.position.y - cell21.position.y) < 0.01,
                @"levels.glow moved to cell 22", nil);

        for (int i = 0; i < 12; i++) BBKeyDown(levels, kKeyRight);
        BBCheckInt([[levels valueForKey:@"selected"] integerValue], 29, @"levels.right stops at column 10");
        BBKeyDown(levels, kKeyRight);
        BBCheckInt([[levels valueForKey:@"selected"] integerValue], 29, @"levels.right holds at column 10");
        for (int i = 0; i < 9; i++) BBKeyDown(levels, kKeyDown);
        BBCheckInt([[levels valueForKey:@"selected"] integerValue], 99, @"levels.down reaches level 100");
        BBKeyDown(levels, kKeyDown);
        BBCheckInt([[levels valueForKey:@"selected"] integerValue], 99, @"levels.down holds at row 10");
        for (int i = 0; i < 12; i++) BBKeyDown(levels, kKeyLeft);
        BBCheckInt([[levels valueForKey:@"selected"] integerValue], 90, @"levels.left stops at column 1");
        BBKeyDown(levels, kKeyLeft);
        BBCheckInt([[levels valueForKey:@"selected"] integerValue], 90, @"levels.left holds at column 1");
        for (int i = 0; i < 10; i++) BBKeyDown(levels, kKeyUp);
        BBCheckInt([[levels valueForKey:@"selected"] integerValue], 0, @"levels.up returns to level 1");
        BBKeyDown(levels, kKeyUp);
        BBCheckInt([[levels valueForKey:@"selected"] integerValue], 0, @"levels.up holds at row 1");

        BBKeyDown(levels, kKeyEsc);
        MainMenuScene *menu4 = (MainMenuScene *)[self waitForSceneClass:[MainMenuScene class] differentFrom:levels timeout:4.0];
        BBCheck(menu4 != nil, @"levels.ESC returns to the main menu", nil);
    }
}

#pragma mark - Level select → play

- (void)testLevelSelectPlay {
    BBSection(@"Level select → game");
    MainMenuScene *menu = [self freshMenu];
    if (!menu) { BBCheck(NO, @"levelplay.menu presents", nil); return; }
    BBKeyDown(menu, kKeyDown); // row 1 LEVEL SELECT
    BBKeyDown(menu, kKeyReturn);
    LevelSelectScene *levels = (LevelSelectScene *)[self waitForSceneClass:[LevelSelectScene class] differentFrom:menu timeout:4.0];
    if (!levels) { BBCheck(NO, @"levelplay.LevelSelect opens", nil); return; }
    BBKeyDown(levels, kKeyRight); // 1
    BBKeyDown(levels, kKeyDown);  // 11
    BBKeyDown(levels, kKeyDown);  // 21
    BBCheckInt([[levels valueForKey:@"selected"] integerValue], 21, @"levelplay.selected cell is level 22");
    BBKeyDown(levels, kKeyReturn);
    GameScene *game = (GameScene *)[self waitForSceneClass:[GameScene class] differentFrom:levels timeout:4.0];
    BBCheck(game != nil, @"levelplay.ENTER launches GameScene", nil);
    if (!game) return;
    BBCheckInt([[game valueForKey:@"level"] integerValue], 22, @"levelplay.GameScene uses selected level (22)");
    BBCheckInt([[game valueForKey:@"difficulty"] integerValue], BBDifficultyEasy, @"levelplay.GameScene uses menu difficulty");
    BBCheckInt([[game valueForKey:@"characterIndex"] integerValue], 0, @"levelplay.GameScene uses menu character");
    BBCheckInt([[game valueForKey:@"lives"] integerValue], 3, @"levelplay.GameScene starts with 3 lives");
    BBCheckInt([[game valueForKey:@"state"] integerValue], 0, @"levelplay.GameScene starts playing");
    LevelConfig *cfg = [LevelsManager configForLevel:22 difficulty:BBDifficultyEasy];
    NSMutableArray *bubbles = [game valueForKey:@"bubbles"];
    BBCheckInt((NSInteger)bubbles.count, cfg.initialBubbles, @"levelplay.spawns the level's bubble count");
    double rem = [[game valueForKey:@"remainingTime"] doubleValue];
    BBCheck(fabs(rem - cfg.timeLimit) < 1.5, @"levelplay.timer starts at the level time limit",
            [NSString stringWithFormat:@"remaining %.2f limit %.1f", rem, cfg.timeLimit]);
    SKLabelNode *levelLabel = (SKLabelNode *)BBFindNode(game, @"levelLabel");
    BBCheck([levelLabel.text isEqualToString:@"LEVEL 22 / 100"], @"levelplay.HUD shows LEVEL 22 / 100", levelLabel.text);
    BBCheck(BBFindNode(game, @"shooter") != nil, @"levelplay.shooter exists", nil);

    BBKeyDown(game, kKeyEsc);
    BBCheckInt([[game valueForKey:@"state"] integerValue], 4, @"levelplay.ESC in game pauses instead of leaving");
    BBCheck(self.view.scene == game && BBFindNode(game, @"overlay") != nil,
            @"levelplay.pause keeps the game on screen with its overlay", nil);
    BBKeyDown(game, kKeyQ);
    MainMenuScene *menu2 = (MainMenuScene *)[self waitForSceneClass:[MainMenuScene class] differentFrom:game timeout:4.0];
    BBCheck(menu2 != nil, @"levelplay.Q from pause returns to the menu", nil);
}

#pragma mark - Menu text stability, walking animation, mouse menus

- (void)testMenuTextStability {
    BBSection(@"Menu text stays visible after navigation (no runtime font swaps)");
    MainMenuScene *menu = [self freshMenu];
    if (!menu) { BBCheck(NO, @"textstability.menu presents", nil); return; }
    NSArray<NSString *> *titles = @[@"PLAY", @"LEVEL SELECT", @"CHARACTER", @"DIFFICULTY", @"HELP", @"HIGH SCORES"];
    SKLabelNode *lab0 = (SKLabelNode *)BBFindNode(menu, @"menuLabel0");
    SKLabelNode *val0 = (SKLabelNode *)BBFindNode(menu, @"menuValue0");
    BBCheck([lab0.fontName isEqualToString:BB_FONT_BOLD] && [val0.fontName isEqualToString:BB_FONT_DEMI],
            @"textstability.menu title/value labels use fixed fonts",
            [NSString stringWithFormat:@"%@ / %@", lab0.fontName, val0.fontName]);

    BOOL ok = YES;
    NSString *bad = nil;
    for (NSInteger step = 0; step <= 6 && ok; step++) {
        if (step > 0) BBKeyDown(menu, kKeyDown);
        NSInteger sel = [[menu valueForKey:@"selectedRow"] integerValue];
        if (sel != (step % 6)) {
            ok = NO;
            bad = [NSString stringWithFormat:@"step %ld selectedRow=%ld", (long)step, (long)sel];
            break;
        }
        for (NSInteger i = 0; i < 6; i++) {
            SKLabelNode *l = (SKLabelNode *)BBFindNode(menu, [NSString stringWithFormat:@"menuLabel%ld", (long)i]);
            SKLabelNode *v = (SKLabelNode *)BBFindNode(menu, [NSString stringWithFormat:@"menuValue%ld", (long)i]);
            BOOL selected = (i == sel);
            if (l == nil || v == nil) { ok = NO; bad = [NSString stringWithFormat:@"missing row %ld", (long)i]; break; }
            if (![l.text isEqualToString:titles[i]]) {
                ok = NO; bad = [NSString stringWithFormat:@"row %ld title='%@'", (long)i, l.text]; break;
            }
            if (![l.fontName isEqualToString:BB_FONT_BOLD] || ![v.fontName isEqualToString:BB_FONT_DEMI]) {
                ok = NO; bad = [NSString stringWithFormat:@"row %ld font %@/%@", (long)i, l.fontName, v.fontName]; break;
            }
            if (l.alpha < 0.99 || v.alpha < 0.99) {
                ok = NO; bad = [NSString stringWithFormat:@"row %ld faded %.2f/%.2f", (long)i, l.alpha, v.alpha]; break;
            }
            if (selected) {
                if (BBColorBrightness(l.fontColor) > 0.35 || BBColorBrightness(v.fontColor) > 0.35) {
                    ok = NO; bad = [NSString stringWithFormat:@"row %ld selected text not dark", (long)i]; break;
                }
            } else if (BBColorBrightness(l.fontColor) < 0.6 || BBColorBrightness(v.fontColor) < 0.6) {
                ok = NO; bad = [NSString stringWithFormat:@"row %ld idle text not light", (long)i]; break;
            }
            NSString *expectedValue = (i == 2) ? @"‹  Bolt  ›" : (i == 3 ? @"‹  EASY  ›" : @"");
            if (![v.text isEqualToString:expectedValue]) {
                ok = NO; bad = [NSString stringWithFormat:@"row %ld value='%@'", (long)i, v.text]; break;
            }
        }
    }
    BBCheck(ok, @"textstability.menu every selection change keeps all 6 titles/values visible with fixed fonts", bad);

    // Character + difficulty changes refresh values without losing text
    BBKeyDown(menu, kKeyDown);
    BBKeyDown(menu, kKeyDown);
    BBCheckInt([[menu valueForKey:@"selectedRow"] integerValue], 2, @"textstability.back on CHARACTER row after wrapping");
    BBKeyDown(menu, kKeyRight);
    SKLabelNode *value2 = (SKLabelNode *)BBFindNode(menu, @"menuValue2");
    BBCheck([value2.text isEqualToString:@"‹  Ember  ›"] && [value2.fontName isEqualToString:BB_FONT_DEMI]
            && BBColorBrightness(value2.fontColor) < 0.35,
            @"textstability.character change keeps value text visible (Ember)", value2.text);
    SKLabelNode *label2 = (SKLabelNode *)BBFindNode(menu, @"menuLabel2");
    BBCheck([label2.text isEqualToString:@"CHARACTER"] && [label2.fontName isEqualToString:BB_FONT_BOLD],
            @"textstability.selected title text survives value change", label2.text);
    BBKeyDown(menu, kKeyLeft);
    BBCheck([value2.text isEqualToString:@"‹  Bolt  ›"], @"textstability.character left restores Bolt text", value2.text);
    BBKeyDown(menu, kKeyDown);
    BBKeyDown(menu, kKeyRight);
    SKLabelNode *value3 = (SKLabelNode *)BBFindNode(menu, @"menuValue3");
    BBCheck([value3.text isEqualToString:@"‹  MEDIUM  ›"] && [value3.fontName isEqualToString:BB_FONT_DEMI],
            @"textstability.difficulty change keeps value text visible (MEDIUM)", value3.text);
    BBKeyDown(menu, kKeyLeft);
    BBCheck([value3.text isEqualToString:@"‹  EASY  ›"], @"textstability.difficulty left restores EASY text", value3.text);

    // Level select labels never swap fonts or lose their number
    LevelSelectScene *levels = (LevelSelectScene *)[self presentSceneClass:[LevelSelectScene class]];
    if (!levels) { BBCheck(NO, @"textstability.levels presents", nil); return; }
    BOOL cellsOK = YES;
    NSString *cellBad = nil;
    for (NSInteger i = 0; i < 100 && cellsOK; i++) {
        SKLabelNode *l = (SKLabelNode *)BBFindNode(levels, [NSString stringWithFormat:@"levelLabel%ld", (long)i]);
        if (l == nil || ![l.text isEqualToString:[NSString stringWithFormat:@"%ld", (long)(i + 1)]]
            || ![l.fontName isEqualToString:BB_FONT_BOLD]) {
            cellsOK = NO;
            cellBad = [NSString stringWithFormat:@"cell %ld text='%@' font=%@", (long)i, l.text, l.fontName];
        }
    }
    BBCheck(cellsOK, @"textstability.levels all 100 labels start with 1..100 text and a fixed font", cellBad);

    const unsigned short moves[] = {kKeyRight, kKeyRight, kKeyDown, kKeyDown, kKeyLeft, kKeyUp, kKeyDown, kKeyRight};
    BOOL navOK = YES;
    NSString *navBad = nil;
    for (NSInteger m = 0; m < (NSInteger)(sizeof(moves) / sizeof(moves[0])) && navOK; m++) {
        BBKeyDown(levels, moves[m]);
        NSInteger sel = [[levels valueForKey:@"selected"] integerValue];
        for (NSInteger i = 0; i < 100; i++) {
            SKLabelNode *l = (SKLabelNode *)BBFindNode(levels, [NSString stringWithFormat:@"levelLabel%ld", (long)i]);
            BOOL selected = (i == sel);
            CGFloat bright = BBColorBrightness(l.fontColor);
            if (![l.text isEqualToString:[NSString stringWithFormat:@"%ld", (long)(i + 1)]]
                || ![l.fontName isEqualToString:BB_FONT_BOLD]
                || (selected && bright > 0.35) || (!selected && bright < 0.6)) {
                navOK = NO;
                navBad = [NSString stringWithFormat:@"move %ld sel %ld cell %ld text='%@' font=%@ bright=%.2f",
                          (long)m, (long)sel, (long)i, l.text, l.fontName, bright];
                break;
            }
        }
    }
    BBCheck(navOK, @"textstability.levels every label stays populated with the fixed font through navigation", navBad);
}

- (void)testTextStackingAndLegends {
    BBSection(@"Text stacking above sprites + footer control legends");
    BBCheck(self.view.ignoresSiblingOrder == NO,
            @"stacking.view keeps deterministic sibling order (labels can never be batched behind pills)", nil);

    // ---- Main menu
    MainMenuScene *menu = [self freshMenu];
    if (!menu) { BBCheck(NO, @"stacking.menu presents", nil); return; }

    BOOL rowsOK = YES;
    NSString *rowsBad = nil;
    for (NSInteger i = 0; i < 6; i++) {
        SKNode *pill = BBFindNode(menu, [NSString stringWithFormat:@"menuPill%ld", (long)i]);
        SKLabelNode *label = (SKLabelNode *)BBFindNode(menu, [NSString stringWithFormat:@"menuLabel%ld", (long)i]);
        SKLabelNode *value = (SKLabelNode *)BBFindNode(menu, [NSString stringWithFormat:@"menuValue%ld", (long)i]);
        if (!pill || !label || !value || !(label.zPosition > pill.zPosition) || !(value.zPosition > pill.zPosition)) {
            rowsOK = NO;
            rowsBad = [NSString stringWithFormat:@"row %ld pill z=%.1f label z=%.1f value z=%.1f",
                       (long)i, pill.zPosition, label.zPosition, value.zPosition];
            break;
        }
    }
    BBCheck(rowsOK, @"stacking.all 6 menu titles and values paint above their pill background", rowsBad);

    // Footer legend: keycap / mouse icons + captions explaining how to move around.
    NSArray<NSArray<NSString *> *> *menuKeys = @[
        @[@"footerMove_key0", @"← →", @"footerMove_caption", @"MOVE"],
        @[@"footerNavigate_key0", @"↑ ↓", @"footerNavigate_caption", @"NAVIGATE"],
        @[@"footerSelect_key0", @"ENTER", @"footerSelect_caption", @"SELECT"],
    ];
    BOOL legendOK = YES;
    NSString *legendBad = nil;
    for (NSArray<NSString *> *spec in menuKeys) {
        SKNode *key = BBFindNode(menu, spec[0]);
        SKNode *bg = BBFindNode(key, @"keycapBg");
        SKLabelNode *keyLabel = (SKLabelNode *)BBFindNode(key, @"keycapLabel");
        SKLabelNode *caption = (SKLabelNode *)BBFindNode(menu, spec[2]);
        if (!key || !bg || !keyLabel || !caption
            || ![keyLabel.text isEqualToString:spec[1]]
            || ![caption.text isEqualToString:spec[3]]
            || !(keyLabel.zPosition > bg.zPosition)
            || keyLabel.alpha < 0.99 || keyLabel.hidden || caption.alpha < 0.99 || caption.hidden) {
            legendOK = NO;
            legendBad = [NSString stringWithFormat:@"%@: key='%@' caption='%@' z=%.1f/%.1f", spec[0],
                         keyLabel.text, caption.text, keyLabel.zPosition, bg.zPosition];
            break;
        }
    }
    BBCheck(legendOK, @"legend.main menu footer shows readable ← → MOVE, ↑ ↓ NAVIGATE and ENTER SELECT keycaps", legendBad);

    SKNode *mouse = BBFindNode(menu, @"footerSelect_mouse");
    SKNode *mouseBg = BBFindNode(mouse, @"mouseBg");
    SKNode *mouseGlyph = BBFindNode(mouse, @"mouseGlyph");
    BBCheck(mouse != nil && mouseBg != nil && mouseGlyph != nil && mouseGlyph.zPosition > mouseBg.zPosition
            && mouseGlyph.alpha > 0.99 && !mouseGlyph.hidden && !mouseBg.hidden,
            @"legend.main menu footer draws a mouse icon next to the ENTER keycap",
            [NSString stringWithFormat:@"mouse=%@ bg=%@ glyph=%@", mouse, mouseBg, mouseGlyph]);

    // Footer legend must stay clear of the version tag (left) and feature list (right).
    SKNode *features = BBFindNode(menu, @"featuresLabel");
    SKNode *version = BBFindNode(menu, @"versionLabel");
    BOOL layoutOK = features != nil && version != nil;
    NSString *layoutBad = nil;
    NSArray<NSString *> *footerNodes = @[@"footerMove_key0", @"footerMove_caption",
                                         @"footerNavigate_key0", @"footerNavigate_caption",
                                         @"footerSelect_key0", @"footerSelect_mouse", @"footerSelect_caption"];
    for (NSString *n in footerNodes) {
        SKNode *node = BBFindNode(menu, n);
        if (!node) { layoutOK = NO; layoutBad = [NSString stringWithFormat:@"missing %@", n]; break; }
        if (features && BBSiblingFramesOverlap(node, features)) {
            layoutOK = NO; layoutBad = [NSString stringWithFormat:@"%@ overlaps features label", n]; break;
        }
        if (version && BBSiblingFramesOverlap(node, version)) {
            layoutOK = NO; layoutBad = [NSString stringWithFormat:@"%@ overlaps version label", n]; break;
        }
        if (node.position.y < 20 || node.position.y > 80) {
            layoutOK = NO; layoutBad = [NSString stringWithFormat:@"%@ y=%.1f not in footer band", n, node.position.y]; break;
        }
    }
    BBCheck(layoutOK, @"legend.main menu footer row is centered in the bottom band without overlapping side labels", layoutBad);

    // ---- Level select legend
    LevelSelectScene *levels = (LevelSelectScene *)[self presentSceneClass:[LevelSelectScene class]];
    if (!levels) { BBCheck(NO, @"stacking.levels presents", nil); return; }
    NSArray<NSArray<NSString *> *> *levelKeys = @[
        @[@"footerSelect_key0", @"← ↑ ↓ →", @"footerSelect_caption", @"SELECT"],
        @[@"footerPlay_key0", @"ENTER", @"footerPlay_caption", @"PLAY"],
        @[@"footerBack_key0", @"ESC", @"footerBack_caption", @"BACK"],
    ];
    BOOL levelLegendOK = YES;
    NSString *levelLegendBad = nil;
    for (NSArray<NSString *> *spec in levelKeys) {
        SKNode *key = BBFindNode(levels, spec[0]);
        SKNode *bg = BBFindNode(key, @"keycapBg");
        SKLabelNode *keyLabel = (SKLabelNode *)BBFindNode(key, @"keycapLabel");
        SKLabelNode *caption = (SKLabelNode *)BBFindNode(levels, spec[2]);
        if (!key || !bg || !keyLabel || !caption
            || ![keyLabel.text isEqualToString:spec[1]]
            || ![caption.text isEqualToString:spec[3]]
            || !(keyLabel.zPosition > bg.zPosition)
            || keyLabel.alpha < 0.99 || keyLabel.hidden) {
            levelLegendOK = NO;
            levelLegendBad = [NSString stringWithFormat:@"%@: key='%@' caption='%@'", spec[0], keyLabel.text, caption.text];
            break;
        }
    }
    BBCheck(levelLegendOK, @"legend.level grid footer shows readable arrows SELECT, ENTER PLAY and ESC BACK keycaps", levelLegendBad);
    SKNode *playMouse = BBFindNode(levels, @"footerPlay_mouse");
    SKNode *playMouseBg = BBFindNode(playMouse, @"mouseBg");
    SKNode *playMouseGlyph = BBFindNode(playMouse, @"mouseGlyph");
    BBCheck(playMouse != nil && playMouseBg != nil && playMouseGlyph != nil
            && playMouseGlyph.zPosition > playMouseBg.zPosition,
            @"legend.level grid footer pairs the ENTER keycap with a mouse icon for PLAY", nil);

    // ---- Help screen keycaps and prompt layering
    HelpScene *help = (HelpScene *)[self presentSceneClass:[HelpScene class]];
    if (!help) { BBCheck(NO, @"stacking.help presents", nil); return; }
    NSMutableArray<SKNode *> *keyLabels = [NSMutableArray array];
    BBCollectNodesNamed(help, @"keycapLabel", keyLabels);
    NSArray<NSString *> *expectedHelpKeys = @[@"← →", @"A D", @"SPACE", @"P / ESC", @"ENTER", @"ESC", @"CLICK"];
    BOOL helpKeysOK = (keyLabels.count == expectedHelpKeys.count);
    NSString *helpKeysBad = [NSString stringWithFormat:@"count=%lu", (unsigned long)keyLabels.count];
    for (NSInteger i = 0; i < (NSInteger)keyLabels.count && helpKeysOK; i++) {
        SKLabelNode *l = (SKLabelNode *)keyLabels[i];
        SKNode *bg = BBFindNode(l.parent, @"keycapBg");
        NSString *expected = (i < (NSInteger)expectedHelpKeys.count) ? expectedHelpKeys[i] : @"?";
        if (![l.text isEqualToString:expected] || !bg || !(l.zPosition > bg.zPosition)
            || l.alpha < 0.99 || l.hidden) {
            helpKeysOK = NO;
            helpKeysBad = [NSString stringWithFormat:@"index %ld text='%@' expected='%@' z=%.1f",
                           (long)i, l.text, expected, l.zPosition];
        }
    }
    BBCheck(helpKeysOK, @"legend.help all 7 keycaps (← →, A D, SPACE, P / ESC, ENTER, ESC, CLICK) draw their glyphs above the pills", helpKeysBad);
    SKLabelNode *helpPrompt = (SKLabelNode *)BBFindNode(help, @"promptLabel");
    SKSpriteNode *helpPill = (SKSpriteNode *)BBFindNode(help, @"promptPill");
    BBCheck(helpPrompt != nil && helpPill != nil && helpPrompt.zPosition > helpPill.zPosition,
            @"stacking.help prompt text layer sits above its pill", nil);

    // ---- High score screen prompt layering
    HighScoreScene *scores = (HighScoreScene *)[self presentSceneClass:[HighScoreScene class]];
    if (scores) {
        SKLabelNode *prompt = (SKLabelNode *)BBFindNode(scores, @"promptLabel");
        SKSpriteNode *pill = (SKSpriteNode *)BBFindNode(scores, @"promptPill");
        BBCheck(prompt != nil && pill != nil && prompt.zPosition > pill.zPosition,
                @"stacking.high score prompt text layer sits above its pill", nil);
    }
}

- (void)testCharacterWalkPoses {
    BBSection(@"CharacterCatalog walking poses");
    for (NSInteger i = 0; i < 6; i++) {
        SKTexture *idle = [CharacterCatalog textureAtIndex:i pose:BBCharacterPoseIdle];
        SKTexture *walkA = [CharacterCatalog textureAtIndex:i pose:BBCharacterPoseWalkA];
        SKTexture *walkB = [CharacterCatalog textureAtIndex:i pose:BBCharacterPoseWalkB];
        NSString *name = [CharacterCatalog nameAtIndex:i];
        BBCheck(idle != nil && walkA != nil && walkB != nil
                && idle != walkA && walkA != walkB && idle != walkB
                && idle == [CharacterCatalog textureAtIndex:i]
                && walkA == [CharacterCatalog textureAtIndex:i pose:BBCharacterPoseWalkA]
                && walkB == [CharacterCatalog textureAtIndex:i pose:BBCharacterPoseWalkB],
                [NSString stringWithFormat:@"poses.%@ idle + 2 stride frames are distinct cached textures", name], nil);
        NSData *dIdle = BBTexturePixels(idle), *dA = BBTexturePixels(walkA), *dB = BBTexturePixels(walkB);
        BBCheck(dIdle.length > 0 && dA.length == dIdle.length && dB.length == dIdle.length
                && ![dIdle isEqualToData:dA] && ![dA isEqualToData:dB] && ![dIdle isEqualToData:dB],
                [NSString stringWithFormat:@"poses.%@ each pose renders different pixels (real sprite change)", name],
                [NSString stringWithFormat:@"idle=%lu A=%lu B=%lu", (unsigned long)dIdle.length, (unsigned long)dA.length, (unsigned long)dB.length]);
    }
    BBCheck([CharacterCatalog textureAtIndex:7 pose:BBCharacterPoseWalkB] == [CharacterCatalog textureAtIndex:1 pose:BBCharacterPoseWalkB],
            @"poses.pose lookup wraps character index", nil);
    BBCheck([CharacterCatalog textureAtIndex:-1 pose:BBCharacterPoseWalkA] == [CharacterCatalog textureAtIndex:5 pose:BBCharacterPoseWalkA],
            @"poses.pose lookup wraps negative character index", nil);
    SKTexture *wrapped = [CharacterCatalog textureAtIndex:2 pose:(BBCharacterPose)99];
    BBCheck(wrapped == [CharacterCatalog textureAtIndex:2 pose:BBCharacterPoseIdle]
            || wrapped == [CharacterCatalog textureAtIndex:2 pose:BBCharacterPoseWalkA]
            || wrapped == [CharacterCatalog textureAtIndex:2 pose:BBCharacterPoseWalkB],
            @"poses.out-of-range pose wraps safely", nil);
}

- (void)testWalkingAnimation {
    BBSection(@"Walking animation in GameScene");
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"BBHighScores"];
    GameSettings *s = [GameSettings shared];
    s.difficulty = BBDifficultyEasy;
    s.characterIndex = 0;
    [s save];
    CGSize size = self.view.bounds.size;
    GameScene *scene = [[GameScene alloc] initWithSize:size level:1 difficulty:BBDifficultyEasy characterIndex:0 totalScore:0];
    scene.scaleMode = SKSceneScaleModeResizeFill;
    [self.view presentScene:scene];
    GameScene *g = (GameScene *)[self waitForSceneClass:[GameScene class] differentFrom:nil timeout:4.0];
    if (!g) { BBCheck(NO, @"walk.scene presents", nil); return; }
    [g setValue:@(1.0e9) forKey:@"invulnerableTimer"];
    ShooterNode *shooter = [g valueForKey:@"shooter"];
    SKSpriteNode *ch = (SKSpriteNode *)BBFindNode(shooter, @"character");
    SKTexture *idleTex = [CharacterCatalog textureAtIndex:0 pose:BBCharacterPoseIdle];
    SKTexture *walkATex = [CharacterCatalog textureAtIndex:0 pose:BBCharacterPoseWalkA];
    SKTexture *walkBTex = [CharacterCatalog textureAtIndex:0 pose:BBCharacterPoseWalkB];

    BBCheck(shooter != nil && ch != nil && shooter.walkDirection == 0 && ch.texture == idleTex
            && ch.xScale > 0 && [ch actionForKey:@"bob"] != nil && [ch actionForKey:@"walk"] == nil,
            @"walk.starts idle: idle texture, unmirrored, bobbing", nil);

    // ---- hold D: walks right with alternating stride frames
    shooter.position = CGPointMake(512, shooter.position.y);
    [g setValue:@(0.0) forKey:@"lastUpdateTime"];
    BBKeyDown(g, kKeyD);
    [g update:600.0];
    [g update:600.05];
    BBCheck(shooter.walkDirection == 1 && shooter.position.x > 512.0 + 5.0,
            @"walk.D starts walking right", [NSString stringWithFormat:@"dir=%ld x=%.1f", (long)shooter.walkDirection, shooter.position.x]);
    BBCheck(ch.texture == walkATex && ch.xScale > 0 && fabs(ch.xScale - 1.25) < 0.001
            && [ch actionForKey:@"walk"] != nil && [ch actionForKey:@"bob"] == nil,
            @"walk.first step shows stride frame A, unmirrored, with the walk action running",
            [NSString stringWithFormat:@"tex=%@ xScale=%.2f", ch.texture, ch.xScale]);

    NSMutableSet *seenRight = [NSMutableSet set];
    for (int i = 0; i < 40 && seenRight.count < 2; i++) {
        [self pump:0.03];
        if (ch.texture) [seenRight addObject:ch.texture];
    }
    BBCheck([seenRight containsObject:walkATex] && [seenRight containsObject:walkBTex] && ![seenRight containsObject:idleTex]
            && ch.xScale > 0,
            @"walk.right alternates both stride frames while D is held",
            [NSString stringWithFormat:@"seen=%lu", (unsigned long)seenRight.count]);
    BBCheck(shooter.walkDirection == 1 && shooter.position.x > 512.0 + 30.0,
            @"walk.keeps walking right while D stays down", [NSString stringWithFormat:@"x=%.1f", shooter.position.x]);

    // ---- release: back to idle
    BBKeyUp(g, kKeyD);
    [g setValue:@(0.0) forKey:@"lastUpdateTime"];
    [g update:601.0];
    [g update:601.05];
    BBCheck(shooter.walkDirection == 0 && ch.texture == idleTex && ch.xScale > 0
            && [ch actionForKey:@"walk"] == nil && [ch actionForKey:@"bob"] != nil,
            @"walk.releasing D returns to the idle texture and bob", nil);

    // ---- hold A: mirrored sprite, both stride frames
    shooter.position = CGPointMake(512, shooter.position.y);
    [g setValue:@(0.0) forKey:@"lastUpdateTime"];
    BBKeyDown(g, kKeyA);
    [g update:602.0];
    [g update:602.05];
    BBCheck(shooter.walkDirection == -1 && shooter.position.x < 512.0 - 5.0,
            @"walk.A starts walking left", [NSString stringWithFormat:@"dir=%ld x=%.1f", (long)shooter.walkDirection, shooter.position.x]);
    BBCheck(ch.texture == walkATex && ch.xScale < 0 && fabs(ch.xScale + 1.25) < 0.001 && [ch actionForKey:@"walk"] != nil,
            @"walk.walking left mirrors the character horizontally",
            [NSString stringWithFormat:@"xScale=%.2f", ch.xScale]);
    NSMutableSet *seenLeft = [NSMutableSet set];
    for (int i = 0; i < 40 && seenLeft.count < 2; i++) {
        [self pump:0.03];
        if (ch.texture) [seenLeft addObject:ch.texture];
    }
    BBCheck([seenLeft containsObject:walkATex] && [seenLeft containsObject:walkBTex] && ![seenLeft containsObject:idleTex] && ch.xScale < 0,
            @"walk.left alternates both stride frames while A is held",
            [NSString stringWithFormat:@"seen=%lu xScale=%.2f", (unsigned long)seenLeft.count, ch.xScale]);

    // ---- both directions held cancels movement → idle
    BBKeyDown(g, kKeyD);
    [g setValue:@(0.0) forKey:@"lastUpdateTime"];
    [g update:603.0];
    [g update:603.05];
    BBCheck(shooter.walkDirection == 0 && ch.texture == idleTex && ch.xScale > 0,
            @"walk.holding both directions stands idle", nil);
    BBKeyUp(g, kKeyA);
    BBKeyUp(g, kKeyD);

    // ---- arrow keys drive the same walk animation
    BBKeyDown(g, kKeyLeft);
    [g setValue:@(0.0) forKey:@"lastUpdateTime"];
    [g update:604.0];
    [g update:604.05];
    BBCheck(shooter.walkDirection == -1 && ch.xScale < 0 && ch.texture == walkATex,
            @"walk.left arrow triggers the mirrored walk pose", nil);
    BBKeyUp(g, kKeyLeft);

    // ---- walk direction clamps to -1 / 0 / +1
    [shooter setWalkDirection:9];
    BBCheck(shooter.walkDirection == 1 && ch.xScale > 0 && ch.texture == walkATex,
            @"walk.direction clamps large positive input to +1", nil);
    [shooter setWalkDirection:-9];
    BBCheck(shooter.walkDirection == -1 && ch.xScale < 0 && ch.texture == walkATex,
            @"walk.direction clamps large negative input to -1", nil);
    [shooter setWalkDirection:0];
    BBCheck(shooter.walkDirection == 0 && ch.texture == idleTex && ch.xScale > 0 && [ch actionForKey:@"bob"] != nil,
            @"walk.direction 0 restores idle", nil);

    // ---- leaving play (game over) stops the walk cycle immediately
    BBKeyDown(g, kKeyRight);
    [g setValue:@(0.0) forKey:@"lastUpdateTime"];
    [g update:605.0];
    [g update:605.05];
    BBCheck(shooter.walkDirection == 1 && ch.texture == walkATex,
            @"walk.walking again before game over", nil);
    [g setValue:@(0.01) forKey:@"remainingTime"];
    [g update:605.10];
    BBCheckInt([[g valueForKey:@"state"] integerValue], 2, @"walk.timer expiry triggers game over");
    BBCheck(shooter.walkDirection == 0 && ch.texture == idleTex && ch.xScale > 0
            && [ch actionForKey:@"walk"] == nil && [ch actionForKey:@"bob"] != nil,
            @"walk.game over stops the walk and restores idle", nil);
    BBKeyUp(g, kKeyRight);
}

- (void)testMenuMouse {
    BBSection(@"Main menu mouse hover/click, help/scores click-to-return, gameplay ignores mouse");
    MainMenuScene *menu = [self freshMenu];
    if (!menu) { BBCheck(NO, @"mouse.menu presents", nil); return; }
    GameSettings *s = [GameSettings shared];
    const CGFloat rowX = 316, rowY = 528, rowStep = 58;

    NSEvent *probe = BBMouseEvent(menu, CGPointMake(rowX, rowY - 3 * rowStep), NSEventTypeMouseMoved);
    CGPoint back = BBScenePointForEvent(menu, probe);
    BBCheck(fabs(back.x - rowX) < 0.01 && fabs(back.y - (rowY - 3 * rowStep)) < 0.01,
            @"mouse.window→scene point conversion round-trips",
            [NSString stringWithFormat:@"(%.2f, %.2f)", back.x, back.y]);

    SKLabelNode *lab0 = (SKLabelNode *)BBFindNode(menu, @"menuLabel0");
    SKLabelNode *lab3 = (SKLabelNode *)BBFindNode(menu, @"menuLabel3");

    // hover selects row 3 (DIFFICULTY) and keeps all text intact
    BBMouseMoveTo(menu, CGPointMake(rowX, rowY - 3 * rowStep));
    BBCheckInt([[menu valueForKey:@"selectedRow"] integerValue], 3, @"mouse.hover highlights the DIFFICULTY row");
    BBCheck(BBColorBrightness(lab3.fontColor) < 0.35 && BBColorBrightness(lab0.fontColor) > 0.6
            && [lab3.text isEqualToString:@"DIFFICULTY"] && [lab0.text isEqualToString:@"PLAY"]
            && [lab3.fontName isEqualToString:BB_FONT_BOLD],
            @"mouse.hovered row shows dark text with its label still visible", lab3.text);

    // hover outside rows does nothing
    BBMouseMoveTo(menu, CGPointMake(512, 700));
    BBMouseMoveTo(menu, CGPointMake(760, 442));
    BBCheckInt([[menu valueForKey:@"selectedRow"] integerValue], 3, @"mouse.hover over empty space keeps the selection");
    BBMouseMoveTo(menu, CGPointMake(rowX, rowY));
    BBCheckInt([[menu valueForKey:@"selectedRow"] integerValue], 0, @"mouse.hover over PLAY selects it again");

    // ---- click HELP → HelpScene, then click anywhere → back to menu
    BBMouseClickAt(menu, CGPointMake(rowX, rowY - 4 * rowStep));
    HelpScene *help = (HelpScene *)[self waitForSceneClass:[HelpScene class] differentFrom:menu timeout:4.0];
    BBCheck(help != nil, @"mouse.clicking HELP opens HelpScene", nil);
    if (help) {
        SKLabelNode *prompt = (SKLabelNode *)BBFindNode(help, @"promptLabel");
        BBCheck([prompt.text containsString:@"Click"] && [prompt.text containsString:@"ENTER"] && [prompt.text containsString:@"ESC"],
                @"mouse.help prompt invites clicking or keys to return", prompt.text);
        BBMouseClickAt(help, CGPointMake(840, 610));
        MainMenuScene *m2 = (MainMenuScene *)[self waitForSceneClass:[MainMenuScene class] differentFrom:help timeout:4.0];
        BBCheck(m2 != nil, @"mouse.clicking in Help returns to the main menu", nil);
        if (!m2) return;
        menu = m2;
        BBCheck([((SKLabelNode *)BBFindNode(menu, @"menuLabel0")).text isEqualToString:@"PLAY"]
                && [((SKLabelNode *)BBFindNode(menu, @"menuLabel5")).text isEqualToString:@"HIGH SCORES"],
                @"mouse.returned menu shows its label text", nil);
    }

    // ---- hover + click HIGH SCORES → HighScoreScene, then click → back
    BBMouseMoveTo(menu, CGPointMake(rowX, rowY - 5 * rowStep));
    BBCheckInt([[menu valueForKey:@"selectedRow"] integerValue], 5, @"mouse.hover highlights HIGH SCORES");
    BBMouseClickAt(menu, CGPointMake(rowX, rowY - 5 * rowStep));
    HighScoreScene *scores = (HighScoreScene *)[self waitForSceneClass:[HighScoreScene class] differentFrom:menu timeout:4.0];
    BBCheck(scores != nil, @"mouse.clicking HIGH SCORES opens HighScoreScene", nil);
    if (scores) {
        SKLabelNode *prompt = (SKLabelNode *)BBFindNode(scores, @"promptLabel");
        BBCheck([prompt.text containsString:@"Click"] && [prompt.text containsString:@"ENTER"] && [prompt.text containsString:@"ESC"],
                @"mouse.high-scores prompt invites clicking or keys to return", prompt.text);
        BBMouseClickAt(scores, CGPointMake(120, 150));
        MainMenuScene *m3 = (MainMenuScene *)[self waitForSceneClass:[MainMenuScene class] differentFrom:scores timeout:4.0];
        BBCheck(m3 != nil, @"mouse.clicking in High Scores returns to the main menu", nil);
        if (!m3) return;
        menu = m3;
    }

    // ---- CHARACTER row: right half cycles forward, left half cycles back
    BBMouseMoveTo(menu, CGPointMake(rowX, rowY - 2 * rowStep));
    BBCheckInt([[menu valueForKey:@"selectedRow"] integerValue], 2, @"mouse.hover highlights CHARACTER");
    BBMouseClickAt(menu, CGPointMake(rowX + 140, rowY - 2 * rowStep));
    SKLabelNode *value2 = (SKLabelNode *)BBFindNode(menu, @"menuValue2");
    SKLabelNode *previewName = (SKLabelNode *)BBFindNode(menu, @"previewName");
    BBCheck(s.characterIndex == 1 && [previewName.text isEqualToString:@"Ember"]
            && [value2.text containsString:@"Ember"] && [value2.fontName isEqualToString:BB_FONT_DEMI],
            @"mouse.clicking right half of CHARACTER advances to Ember", value2.text);
    BBCheck(self.view.scene == menu, @"mouse.value-row click stays in the menu", nil);
    BBMouseClickAt(menu, CGPointMake(rowX - 140, rowY - 2 * rowStep));
    BBCheck(s.characterIndex == 0 && [previewName.text isEqualToString:@"Bolt"] && [value2.text containsString:@"Bolt"],
            @"mouse.clicking left half of CHARACTER steps back to Bolt", value2.text);

    // ---- DIFFICULTY row: right half cycles up, left half cycles down
    BBMouseMoveTo(menu, CGPointMake(rowX, rowY - 3 * rowStep));
    SKLabelNode *value3 = (SKLabelNode *)BBFindNode(menu, @"menuValue3");
    BBMouseClickAt(menu, CGPointMake(rowX + 140, rowY - 3 * rowStep));
    BBCheck(s.difficulty == BBDifficultyMedium && [value3.text containsString:@"MEDIUM"],
            @"mouse.clicking right half of DIFFICULTY advances to MEDIUM", value3.text);
    BBMouseClickAt(menu, CGPointMake(rowX + 140, rowY - 3 * rowStep));
    BBCheck(s.difficulty == BBDifficultyHard && [value3.text containsString:@"HARD"],
            @"mouse.clicking right half again advances to HARD", value3.text);
    BBMouseClickAt(menu, CGPointMake(rowX - 140, rowY - 3 * rowStep));
    BBCheck(s.difficulty == BBDifficultyMedium && [value3.text containsString:@"MEDIUM"],
            @"mouse.clicking left half of DIFFICULTY steps back to MEDIUM", value3.text);
    BBMouseClickAt(menu, CGPointMake(rowX - 140, rowY - 3 * rowStep));
    BBCheck(s.difficulty == BBDifficultyEasy && [value3.text containsString:@"EASY"],
            @"mouse.clicking left half again returns to EASY", value3.text);

    // ---- clicks outside any row are ignored
    BBMouseClickAt(menu, CGPointMake(60, 690));
    BBCheck(self.view.scene == menu && [[menu valueForKey:@"selectedRow"] integerValue] == 3,
            @"mouse.clicking outside the rows does nothing", nil);

    // ---- click PLAY → GameScene; mouse does nothing during gameplay
    BBMouseClickAt(menu, CGPointMake(rowX, rowY));
    GameScene *g = (GameScene *)[self waitForSceneClass:[GameScene class] differentFrom:menu timeout:4.0];
    BBCheck(g != nil, @"mouse.clicking PLAY starts GameScene", nil);
    if (!g) return;
    BBCheckInt([[g valueForKey:@"level"] integerValue], 1, @"mouse.PLAY starts level 1");
    BBCheckInt([[g valueForKey:@"difficulty"] integerValue], BBDifficultyEasy, @"mouse.PLAY uses the selected difficulty (EASY)");
    BBCheckInt([[g valueForKey:@"characterIndex"] integerValue], 0, @"mouse.PLAY uses the selected character (Bolt)");
    [g setValue:@(1.0e9) forKey:@"invulnerableTimer"];
    ShooterNode *shooter = [g valueForKey:@"shooter"];
    NSMutableArray<BubbleNode *> *bubbles = [g valueForKey:@"bubbles"];
    CGFloat x0 = shooter.position.x;
    CGFloat y0 = shooter.position.y;
    NSInteger bubblesBefore = (NSInteger)bubbles.count;
    BBMouseMoveTo(g, CGPointMake(700, 600));
    BBMouseMoveTo(g, CGPointMake(x0, y0 + 10));
    BBMouseClickAt(g, CGPointMake(x0, y0 + 10));
    BBMouseClickAt(g, CGPointMake(512, 384));
    BBMouseClickAt(g, CGPointMake(rowX, rowY));
    [g setValue:@(0.0) forKey:@"lastUpdateTime"];
    [g update:9000.0];
    [g update:9000.05];
    BBCheck(self.view.scene == g && [[g valueForKey:@"state"] integerValue] == 0,
            @"mouse.gameplay ignores mouse clicks (still playing, no navigation)", nil);
    BBCheck(fabs(shooter.position.x - x0) < 0.001 && fabs(shooter.position.y - y0) < 0.001,
            @"mouse.gameplay shooter does not move on mouse input",
            [NSString stringWithFormat:@"x %.1f -> %.1f", x0, shooter.position.x]);
    BBCheck((NSInteger)bubbles.count == bubblesBefore && [[g valueForKey:@"score"] integerValue] == 0
            && [[g valueForKey:@"wireCooldown"] doubleValue] <= 0.0 && BBFindNode(g, @"overlay") == nil,
            @"mouse.gameplay does not fire, pop or open overlays", nil);
    BBKeyDown(g, kKeyEsc);
    BBCheckInt([[g valueForKey:@"state"] integerValue], 4,
               @"mouse.ESC pauses the active game instead of leaving it");
    BBKeyDown(g, kKeyQ);
    MainMenuScene *m4 = (MainMenuScene *)[self waitForSceneClass:[MainMenuScene class] differentFrom:g timeout:4.0];
    BBCheck(m4 != nil, @"mouse.Q from pause leaves the game for the menu", nil);
}

- (void)testLevelSelectMouse {
    BBSection(@"Level select mouse hover/click");
    MainMenuScene *menu = [self freshMenu];
    if (!menu) { BBCheck(NO, @"levelmouse.menu presents", nil); return; }
    BBCheck(BBFindNode(menu, @"footerMove_caption") != nil && BBFindNode(menu, @"footerNavigate_key0") != nil
            && BBFindNode(menu, @"footerSelect_mouse") != nil,
            @"levelmouse.main menu footer shows MOVE / NAVIGATE keycaps and a mouse icon", nil);

    BBMouseMoveTo(menu, CGPointMake(316, 528 - 58));
    BBCheckInt([[menu valueForKey:@"selectedRow"] integerValue], 1, @"levelmouse.hover highlights LEVEL SELECT");
    BBMouseClickAt(menu, CGPointMake(316, 528 - 58));
    LevelSelectScene *levels = (LevelSelectScene *)[self waitForSceneClass:[LevelSelectScene class] differentFrom:menu timeout:4.0];
    BBCheck(levels != nil, @"levelmouse.clicking LEVEL SELECT opens the level grid", nil);
    if (!levels) return;
    BBCheck(BBFindNode(levels, @"footerSelect_caption") != nil && BBFindNode(levels, @"footerPlay_mouse") != nil
            && BBFindNode(levels, @"footerBack_key0") != nil,
            @"levelmouse.level grid footer shows arrow/ENTER/ESC keycaps and a mouse icon", nil);
    BBCheckInt([[levels valueForKey:@"selected"] integerValue], 0, @"levelmouse.grid starts on level 1");

    // hover cell 36 (row 3, col 5) → highlighted, not launched
    CGPoint c35 = CGPointMake(260 + 5 * 56, 606 - 3 * 56);
    BBMouseMoveTo(levels, c35);
    BBCheckInt([[levels valueForKey:@"selected"] integerValue], 35, @"levelmouse.hover highlights cell 36");
    SKSpriteNode *cell35 = (SKSpriteNode *)BBFindNode(levels, @"levelCell35");
    SKSpriteNode *cell0 = (SKSpriteNode *)BBFindNode(levels, @"levelCell0");
    SKLabelNode *lab35 = (SKLabelNode *)BBFindNode(levels, @"levelLabel35");
    SKLabelNode *lab0 = (SKLabelNode *)BBFindNode(levels, @"levelLabel0");
    BBCheck(cell35.texture != cell0.texture && cell35.xScale > 1.02 && fabs(cell0.xScale - 1.0) < 0.001
            && !cell0.hidden && cell35.hidden == NO,
            @"levelmouse.hovered cell is highlighted and enlarged", nil);
    BBCheck([lab35.text isEqualToString:@"36"] && [lab0.text isEqualToString:@"1"]
            && BBColorBrightness(lab35.fontColor) < 0.35 && BBColorBrightness(lab0.fontColor) > 0.6
            && [lab35.fontName isEqualToString:lab0.fontName] && [lab35.fontName isEqualToString:BB_FONT_BOLD],
            @"levelmouse.hovered cell keeps its number visible (dark text, fixed font)", lab35.text);
    BBCheck(self.view.scene == levels, @"levelmouse.hover alone does not launch a level", nil);

    // hover outside the grid keeps the selection
    BBMouseMoveTo(levels, CGPointMake(512, 700));
    BBMouseMoveTo(levels, CGPointMake(40, 400));
    BBCheckInt([[levels valueForKey:@"selected"] integerValue], 35, @"levelmouse.hover outside the grid keeps the selection");

    // hover another cell, then click it → launches that level
    CGPoint c21 = CGPointMake(260 + 1 * 56, 606 - 2 * 56);
    BBMouseMoveTo(levels, c21);
    BBCheckInt([[levels valueForKey:@"selected"] integerValue], 21, @"levelmouse.hover highlights cell 22");
    BBMouseClickAt(levels, c21);
    GameScene *g = (GameScene *)[self waitForSceneClass:[GameScene class] differentFrom:levels timeout:4.0];
    BBCheck(g != nil, @"levelmouse.clicking a cell launches GameScene", nil);
    if (g) {
        BBCheckInt([[g valueForKey:@"level"] integerValue], 22, @"levelmouse.launched level is the clicked cell (22)");
        BBCheckInt([[g valueForKey:@"difficulty"] integerValue], BBDifficultyEasy, @"levelmouse.launched level uses menu difficulty");
        BBCheckInt([[g valueForKey:@"characterIndex"] integerValue], 0, @"levelmouse.launched level uses menu character");
        BBCheckInt([[g valueForKey:@"state"] integerValue], 0, @"levelmouse.launched level starts playing");
        BBKeyDown(g, kKeyEsc);
        BBCheckInt([[g valueForKey:@"state"] integerValue], 4, @"levelmouse.ESC pauses the launched level");
        BBKeyDown(g, kKeyM);
        MainMenuScene *m2 = (MainMenuScene *)[self waitForSceneClass:[MainMenuScene class] differentFrom:g timeout:4.0];
        BBCheck(m2 != nil, @"levelmouse.M from pause returns to the menu", nil);
    }
}

#pragma mark - Pause

- (void)testPause {
    BBSection(@"Pause control");
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"BBHighScores"];
    GameSettings *s = [GameSettings shared];
    s.difficulty = BBDifficultyMedium;
    s.characterIndex = 1; // Ember
    s.musicVolume = 0.55f;
    s.sfxVolume = 0.8f;
    [s save];

    CGSize size = self.view.bounds.size;
    GameScene *scene = [[GameScene alloc] initWithSize:size level:7 difficulty:BBDifficultyMedium characterIndex:1 totalScore:1234];
    scene.scaleMode = SKSceneScaleModeResizeFill;
    SKScene *old = self.view.scene;
    [self.view presentScene:scene];
    GameScene *g = (GameScene *)[self waitForSceneClass:[GameScene class] differentFrom:old timeout:4.0];
    if (!g) { BBCheck(NO, @"pause.scene presents", nil); return; }

    AudioEngine *audio = [AudioEngine shared];
    AVAudioMixerNode *mixer = [audio valueForKey:@"musicMixer"];
    float audibleVolume = mixer.volume;
    BBCheck(mixer != nil && audibleVolume > 0.1f, @"pause.music is audible while playing",
            [NSString stringWithFormat:@"volume=%.3f", audibleVolume]);

    ShooterNode *shooter = [g valueForKey:@"shooter"];
    NSMutableArray<BubbleNode *> *bubbles = [g valueForKey:@"bubbles"];
    SKSpriteNode *ch = (SKSpriteNode *)BBFindNode(shooter, @"character");
    SKTexture *idleTex = [CharacterCatalog textureAtIndex:1 pose:BBCharacterPoseIdle];

    // ---- HUD hint: "P PAUSE" wedged between the difficulty chip and the TIME block
    SKNode *hintKey = BBFindNode(g, @"hudPause_key0");
    SKNode *hintBg = BBFindNode(hintKey, @"keycapBg");
    SKLabelNode *hintKeyLabel = (SKLabelNode *)BBFindNode(hintKey, @"keycapLabel");
    SKLabelNode *hintCaption = (SKLabelNode *)BBFindNode(g, @"hudPause_caption");
    SKNode *chip = BBFindNode(g, @"difficultyChip");
    SKNode *timeNode = BBFindNode(g, @"timeLabel");
    BOOL hintOK = hintKey != nil && hintBg != nil && hintKeyLabel != nil && hintCaption != nil
        && [hintKeyLabel.text isEqualToString:@"P"] && [hintCaption.text isEqualToString:@"PAUSE"]
        && hintKeyLabel.zPosition > hintBg.zPosition
        && hintKeyLabel.alpha > 0.99 && !hintKeyLabel.hidden
        && hintCaption.alpha > 0.99 && !hintCaption.hidden
        && hintKey.zPosition >= 52 && hintCaption.zPosition >= 52;
    BBCheck(hintOK, @"pause.HUD hint shows a P keycap and PAUSE caption stacked above the HUD bar",
            [NSString stringWithFormat:@"key='%@' caption='%@' z=%.1f/%.1f", hintKeyLabel.text, hintCaption.text,
             hintKeyLabel.zPosition, hintBg.zPosition]);
    BOOL gapOK = NO;
    if (hintKey && hintCaption && chip && timeNode) {
        CGRect chipRect = [chip calculateAccumulatedFrame];
        CGRect keyRect = [hintKey calculateAccumulatedFrame];
        CGRect capRect = [hintCaption calculateAccumulatedFrame];
        CGRect timeRect = [timeNode calculateAccumulatedFrame];
        gapOK = CGRectGetMinX(keyRect) > CGRectGetMaxX(chipRect) + 4.0
            && CGRectGetMaxX(capRect) < CGRectGetMinX(timeRect) - 4.0
            && fabs(CGRectGetMidY(capRect) - chip.position.y) < 1.0;
        if (!gapOK) {
            BBCheck(NO, @"pause.HUD hint sits between the difficulty chip and the TIME block without overlap",
                    [NSString stringWithFormat:@"chip maxX=%.1f hint=[%.1f..%.1f] time minX=%.1f",
                     CGRectGetMaxX(chipRect), CGRectGetMinX(keyRect), CGRectGetMaxX(capRect), CGRectGetMinX(timeRect)]);
        } else {
            BBCheck(YES, @"pause.HUD hint sits between the difficulty chip and the TIME block without overlap", nil);
        }
    } else {
        BBCheck(NO, @"pause.HUD hint sits between the difficulty chip and the TIME block without overlap", @"missing node");
    }

    // ---- play a little with D held, then pause with P
    [g setValue:@(100.0) forKey:@"invulnerableTimer"];
    [g setValue:@(45.5) forKey:@"remainingTime"];
    [g setValue:@(0.15) forKey:@"wireCooldown"];
    shooter.position = CGPointMake(512, shooter.position.y);
    BBKeyDown(g, kKeyD);
    [g setValue:@(0.0) forKey:@"lastUpdateTime"];
    [g update:1000.0];
    [g update:1000.1];
    CGFloat walkingX = shooter.position.x;
    BBCheckInt([[g valueForKey:@"state"] integerValue], 0, @"pause.game is playing before pausing");
    BBCheck(shooter.walkDirection == 1 && walkingX > 512.0 + 5.0,
            @"pause.shooter walks right while D is held", [NSString stringWithFormat:@"x=%.1f", walkingX]);

    BBKeyDown(g, kKeyP);
    BBCheckInt([[g valueForKey:@"state"] integerValue], 4, @"pause.P switches to the paused state (4)");
    BBCheck([[g valueForKey:@"keyLeft"] boolValue] == NO && [[g valueForKey:@"keyRight"] boolValue] == NO,
            @"pause.pausing clears held movement key flags", nil);
    BBCheck(shooter.walkDirection == 0 && ch.texture == idleTex
            && [ch actionForKey:@"bob"] != nil && [ch actionForKey:@"walk"] == nil,
            @"pause.shooter stops walking and returns to the idle pose immediately", nil);
    BBCheck(mixer.volume < 0.0001f, @"pause.music is muted while paused",
            [NSString stringWithFormat:@"volume=%.3f", mixer.volume]);

    SKNode *ov = BBFindNode(g, @"overlay");
    SKNode *ovTitle = BBFindNode(g, @"overlayTitle");
    SKLabelNode *prompt = (SKLabelNode *)BBFindNode(g, @"overlayPrompt");
    NSMutableArray<SKNode *> *ovLines = [NSMutableArray array];
    BBCollectNodesNamed(g, @"overlayLine", ovLines);
    NSMutableString *ovText = [NSMutableString string];
    for (SKLabelNode *l in ovLines) {
        if ([l isKindOfClass:[SKLabelNode class]]) [ovText appendFormat:@"%@\n", l.text];
    }
    BBCheck(ov != nil && ovTitle != nil && prompt != nil && ovLines.count == 2,
            @"pause.pause overlay shows a title, two info lines and a prompt",
            [NSString stringWithFormat:@"ov=%@ lines=%lu", ov, (unsigned long)ovLines.count]);
    BBCheck([ovText containsString:@"Level 07 / 100"] && [ovText containsString:@"001234"],
            @"pause.overlay shows the current level and score", ovText);
    BBCheck([prompt.text containsString:@"P / ESC"] && [prompt.text containsString:@"resume"]
            && [prompt.text containsString:@"Q"] && [prompt.text containsString:@"quit to menu"],
            @"pause.overlay prompt explains resume (P / ESC) and quit (Q)", prompt.text);

    // ---- snapshot everything that must stay frozen
    double remAtPause = [[g valueForKey:@"remainingTime"] doubleValue];
    double cdAtPause = [[g valueForKey:@"wireCooldown"] doubleValue];
    double invAtPause = [[g valueForKey:@"invulnerableTimer"] doubleValue];
    CGFloat xAtPause = shooter.position.x;
    NSInteger scoreAtPause = [[g valueForKey:@"score"] integerValue];
    NSMutableArray<NSValue *> *bubblePos = [NSMutableArray array];
    for (BubbleNode *b in bubbles) [bubblePos addObject:[NSValue valueWithPoint:NSPointFromCGPoint(b.position)]];
    BBCheck(remAtPause < 45.5 && remAtPause > 44.0 && cdAtPause < 0.15 && cdAtPause > 0.05 && invAtPause < 100.0,
            @"pause.timer, wire cooldown and invulnerability were running before the pause",
            [NSString stringWithFormat:@"rem=%.4f cd=%.4f inv=%.4f", remAtPause, cdAtPause, invAtPause]);

    // ---- movement keys and time do nothing while paused
    BBKeyDown(g, kKeyD);
    BBKeyDown(g, kKeyRight);
    BBKeyDown(g, kKeyA);
    BBKeyDown(g, kKeyLeft);
    for (int i = 1; i <= 8; i++) [g update:1000.1 + i * 0.05];
    BOOL frozen = [[g valueForKey:@"state"] integerValue] == 4
        && fabs([[g valueForKey:@"remainingTime"] doubleValue] - remAtPause) < 1e-9
        && fabs([[g valueForKey:@"wireCooldown"] doubleValue] - cdAtPause) < 1e-9
        && fabs([[g valueForKey:@"invulnerableTimer"] doubleValue] - invAtPause) < 1e-9
        && fabs(shooter.position.x - xAtPause) < 1e-9 && shooter.walkDirection == 0
        && [[g valueForKey:@"keyLeft"] boolValue] == NO && [[g valueForKey:@"keyRight"] boolValue] == NO
        && [[g valueForKey:@"score"] integerValue] == scoreAtPause
        && bubbles.count == bubblePos.count;
    if (frozen) {
        for (NSUInteger i = 0; i < bubbles.count; i++) {
            CGPoint p = bubbles[i].position;
            NSPoint e = bubblePos[i].pointValue;
            if (fabs(p.x - e.x) > 1e-9 || fabs(p.y - e.y) > 1e-9) { frozen = NO; break; }
        }
    }
    BBCheck(frozen, @"pause.timer, cooldowns, bubbles, shooter and held keys stay frozen during paused updates",
            [NSString stringWithFormat:@"state=%ld rem=%.4f/%.4f cd=%.4f/%.4f inv=%.4f/%.4f x=%.2f/%.2f dir=%ld",
             (long)[[g valueForKey:@"state"] integerValue],
             [[g valueForKey:@"remainingTime"] doubleValue], remAtPause,
             [[g valueForKey:@"wireCooldown"] doubleValue], cdAtPause,
             [[g valueForKey:@"invulnerableTimer"] doubleValue], invAtPause,
             shooter.position.x, xAtPause, (long)shooter.walkDirection]);

    // ---- Space resumes without firing; the timer and bubbles start moving again
    [g setValue:@(0.0) forKey:@"wireCooldown"]; // wire ready: any accidental shot would fire
    NSInteger countBeforeResume = (NSInteger)bubbles.count;
    BBKeyDown(g, kKeySpace);
    BBCheckInt([[g valueForKey:@"state"] integerValue], 0, @"pause.Space resumes play");
    BBCheck(BBFindNode(g, @"overlay") == nil && mixer.volume > 0.1f && fabs(mixer.volume - audibleVolume) < 0.001f,
            @"pause.resuming removes the overlay and restores the music volume",
            [NSString stringWithFormat:@"overlay=%@ volume=%.3f", BBFindNode(g, @"overlay"), mixer.volume]);
    BBCheck((NSInteger)bubbles.count == countBeforeResume && [[g valueForKey:@"score"] integerValue] == scoreAtPause
            && fabs([[g valueForKey:@"wireCooldown"] doubleValue]) < 1e-9,
            @"pause.Space used to resume does not fire the wire",
            [NSString stringWithFormat:@"bubbles=%ld score=%ld cd=%.4f", (long)bubbles.count,
             (long)[[g valueForKey:@"score"] integerValue], [[g valueForKey:@"wireCooldown"] doubleValue]]);
    BBCheck([[g valueForKey:@"keyLeft"] boolValue] == NO && [[g valueForKey:@"keyRight"] boolValue] == NO,
            @"pause.movement keys pressed while paused stay ignored after resume", nil);
    BBKeyUp(g, kKeyD);
    BBKeyUp(g, kKeyA);
    BBKeyUp(g, kKeyLeft);
    BBKeyUp(g, kKeyRight);

    double remBeforeRun = [[g valueForKey:@"remainingTime"] doubleValue];
    [g update:1000.6];
    [g update:1000.7];
    double remAfterRun = [[g valueForKey:@"remainingTime"] doubleValue];
    BBCheck(remAfterRun < remBeforeRun - 0.02, @"pause.timer resumes counting down after resume",
            [NSString stringWithFormat:@"%.4f -> %.4f", remBeforeRun, remAfterRun]);
    BOOL moved = NO;
    for (NSUInteger i = 0; i < bubbles.count && i < bubblePos.count; i++) {
        CGPoint p = bubbles[i].position;
        NSPoint e = bubblePos[i].pointValue;
        if (fabs(p.x - e.x) > 0.5 || fabs(p.y - e.y) > 0.5) { moved = YES; break; }
    }
    BBCheck(moved, @"pause.bubbles start moving again after resume", nil);

    // ---- ESC pauses too; a clock at 0.01 must not expire while paused
    [g setValue:@(0.01) forKey:@"remainingTime"];
    [g setValue:@(1.0e9) forKey:@"invulnerableTimer"];
    BBKeyDown(g, kKeyEsc);
    BBCheckInt([[g valueForKey:@"state"] integerValue], 4, @"pause.ESC pauses the game while playing");
    BBCheck(mixer.volume < 0.0001f && BBFindNode(g, @"overlay") != nil,
            @"pause.ESC pause shows the overlay and mutes the music", nil);
    for (int i = 0; i < 6; i++) [g update:1000.7 + 0.05 * (i + 1)];
    BBCheckInt([[g valueForKey:@"state"] integerValue], 4, @"pause.clock at 0.01 does not trigger game over while paused");
    BBCheck(fabs([[g valueForKey:@"remainingTime"] doubleValue] - 0.01) < 1e-9,
            @"pause.clock stays frozen at 0.01 while paused",
            [NSString stringWithFormat:@"remaining=%.4f", [[g valueForKey:@"remainingTime"] doubleValue]]);

    // ---- ENTER resumes as well; P and ESC both toggle
    [g setValue:@(30.0) forKey:@"remainingTime"];
    BBKeyDown(g, kKeyReturn);
    BBCheckInt([[g valueForKey:@"state"] integerValue], 0, @"pause.ENTER resumes play");
    BBCheck(BBFindNode(g, @"overlay") == nil && mixer.volume > 0.1f,
            @"pause.ENTER resume removes the overlay and unmutes the music", nil);
    BBKeyDown(g, kKeyP);
    BBCheckInt([[g valueForKey:@"state"] integerValue], 4, @"pause.P pauses again");
    BBKeyDown(g, kKeyP);
    BBCheckInt([[g valueForKey:@"state"] integerValue], 0, @"pause.P in pause resumes play");
    BBKeyDown(g, kKeyEsc);
    BBCheckInt([[g valueForKey:@"state"] integerValue], 4, @"pause.ESC pauses again");
    BBCheck(mixer.volume < 0.0001f, @"pause.second pause mutes the music again", nil);
    BBKeyDown(g, kKeyEsc);
    BBCheckInt([[g valueForKey:@"state"] integerValue], 0, @"pause.ESC in pause resumes play");
    BBCheck(mixer.volume > 0.1f, @"pause.ESC resume unmutes the music again", nil);

    // ---- Q quits from pause: menu shown, music unmuted, score never saved
    BBKeyDown(g, kKeyEsc);
    BBCheckInt([[g valueForKey:@"state"] integerValue], 4, @"pause.paused before quitting with Q");
    BBKeyDown(g, kKeyQ);
    MainMenuScene *menu = (MainMenuScene *)[self waitForSceneClass:[MainMenuScene class] differentFrom:g timeout:4.0];
    BBCheck(menu != nil, @"pause.Q from pause returns to the main menu", nil);
    BBCheck(mixer.volume > 0.1f && fabs(mixer.volume - audibleVolume) < 0.001f,
            @"pause.music is unmuted in the main menu after quitting a pause",
            [NSString stringWithFormat:@"volume=%.3f", mixer.volume]);
    BBCheck([ScoreStore topScores].count == 0, @"pause.quitting a paused game never saves a score", nil);

    // ---- M is the alternate quit key in pause
    if (!menu) return;
    GameScene *scene2 = [[GameScene alloc] initWithSize:size level:9 difficulty:BBDifficultyMedium characterIndex:1 totalScore:500];
    scene2.scaleMode = SKSceneScaleModeResizeFill;
    [self.view presentScene:scene2];
    GameScene *g2 = (GameScene *)[self waitForSceneClass:[GameScene class] differentFrom:menu timeout:4.0];
    if (!g2) { BBCheck(NO, @"pause.second scene presents", nil); return; }
    BBKeyDown(g2, kKeyP);
    BBCheckInt([[g2 valueForKey:@"state"] integerValue], 4, @"pause.fresh game pauses with P");
    BBKeyDown(g2, kKeyM);
    MainMenuScene *menu2 = (MainMenuScene *)[self waitForSceneClass:[MainMenuScene class] differentFrom:g2 timeout:4.0];
    BBCheck(menu2 != nil, @"pause.M from pause also returns to the menu", nil);
    BBCheck(mixer.volume > 0.1f, @"pause.music is unmuted after an M quit", nil);
    BBCheck([ScoreStore topScores].count == 0, @"pause.M quit never saves a score", nil);
}

#pragma mark - Gameplay

// Mirrors GameScene's bubbleIntersectingFrom:to: (vertical wire from startY up to topY).
static BubbleNode *BBWireTarget(NSArray<BubbleNode *> *bubbles, CGFloat x, CGFloat startY, CGFloat topY) {
    BubbleNode *best = nil;
    CGFloat bestY = CGFLOAT_MAX;
    CGFloat lo = MIN(startY, topY), hi = MAX(startY, topY);
    for (BubbleNode *b in bubbles) {
        CGPoint p = b.position;
        CGFloat closestY = BBClamp(p.y, lo, hi);
        if (hypot(p.x - x, p.y - closestY) <= b.bubbleRadius && p.y < bestY) {
            best = b;
            bestY = p.y;
        }
    }
    return best;
}

// Aims the shooter under the lowest bubble, clears the wire cooldown and presses Space.
// Returns the bubble the wire was expected to hit (now removed from the scene).
- (BubbleNode *)aimAndFire:(GameScene *)game {
    NSMutableArray<BubbleNode *> *bubbles = [game valueForKey:@"bubbles"];
    ShooterNode *shooter = [game valueForKey:@"shooter"];
    BubbleNode *lowest = nil;
    for (BubbleNode *b in bubbles) {
        if (!lowest || b.position.y < lowest.position.y) lowest = b;
    }
    if (!lowest) return nil;
    CGFloat x = BBClamp(lowest.position.x, 44.0, game.size.width - 44.0);
    shooter.position = CGPointMake(x, shooter.position.y);
    [game setValue:@(0.0) forKey:@"wireCooldown"];
    BubbleNode *expected = BBWireTarget(bubbles, x, shooter.position.y + 60.0,
                                        game.size.height - BB_HUD_HEIGHT - 8.0);
    BBKeyDown(game, kKeySpace);
    BBKeyUp(game, kKeySpace);
    return expected;
}

- (void)testGameplay {
    BBSection(@"Gameplay: play, fire, split, pop, clear, advance, game over");
    MainMenuScene *menu = [self freshMenu];
    if (!menu) { BBCheck(NO, @"play.menu presents", nil); return; }
    BBCheckInt([[menu valueForKey:@"selectedRow"] integerValue], 0, @"play.menu starts on PLAY");
    BBKeyDown(menu, kKeyReturn);
    GameScene *g = (GameScene *)[self waitForSceneClass:[GameScene class] differentFrom:menu timeout:4.0];
    BBCheck(g != nil, @"play.ENTER on PLAY starts GameScene", nil);
    if (!g) return;

    LevelConfig *cfg = [LevelsManager configForLevel:1 difficulty:BBDifficultyEasy];
    NSMutableArray<BubbleNode *> *bubbles = [g valueForKey:@"bubbles"];
    BBCheckInt([[g valueForKey:@"level"] integerValue], 1, @"play.starts at level 1");
    BBCheckInt([[g valueForKey:@"lives"] integerValue], 3, @"play.starts with 3 lives");
    BBCheckInt([[g valueForKey:@"state"] integerValue], 0, @"play.state is playing");
    BBCheckInt([[g valueForKey:@"score"] integerValue], 0, @"play.starts with score 0");
    BBCheckInt((NSInteger)bubbles.count, cfg.initialBubbles, @"play.spawns the config bubble count");
    BOOL allLarge = YES;
    for (BubbleNode *b in bubbles) if (b.tier != 3) allLarge = NO;
    BBCheck(allLarge, @"play.every spawned bubble starts large (tier 3)", nil);

    // HUD
    SKLabelNode *scoreLabel = (SKLabelNode *)BBFindNode(g, @"scoreLabel");
    SKLabelNode *timeLabel = (SKLabelNode *)BBFindNode(g, @"timeLabel");
    SKLabelNode *levelLabel = (SKLabelNode *)BBFindNode(g, @"levelLabel");
    SKLabelNode *diffLabel = (SKLabelNode *)BBFindNode(g, @"difficultyLabel");
    NSArray<SKSpriteNode *> *hearts = [g valueForKey:@"heartIcons"];
    BOOL hudOK = scoreLabel && timeLabel && levelLabel && diffLabel
        && [scoreLabel.text isEqualToString:@"000000"]
        && [levelLabel.text isEqualToString:@"LEVEL 01 / 100"]
        && [diffLabel.text containsString:@"EASY"] && [diffLabel.text containsString:@"BOLT"]
        && hearts.count == 3;
    for (SKSpriteNode *h in hearts) if (h.alpha < 0.9) hudOK = NO;
    BBCheck(hudOK, @"play.HUD shows 000000, LEVEL 01 / 100, EASY · BOLT, 3 lit hearts",
            [NSString stringWithFormat:@"level='%@' diff='%@' score='%@'", levelLabel.text, diffLabel.text, scoreLabel.text]);
    BBCheck([timeLabel.text rangeOfString:@":"].location != NSNotFound, @"play.HUD clock is formatted m:ss", timeLabel.text);
    BBCheck(BBFindNode(g, @"hudBar") != nil && BBFindNode(g, @"floorLine") != nil
            && BBFindNode(g, @"spaceBackground") != nil,
            @"play.scene has HUD bar, neon floor line and space background", nil);

    [g setValue:@(1.0e9) forKey:@"invulnerableTimer"];

    // ---- first shot
    NSInteger countBefore = (NSInteger)bubbles.count;
    BubbleNode *target = [self aimAndFire:g];
    BBCheck(target != nil && ![bubbles containsObject:target],
            @"play.space fires the wire at the lowest bubble and removes it", nil);
    if (target) {
        NSInteger gain = (target.tier == 3) ? 10 : (target.tier == 2 ? 20 : 50);
        BBCheckInt([[g valueForKey:@"score"] integerValue], gain, @"play.large hit awards 10 points on EASY");
        BBCheckInt((NSInteger)bubbles.count, countBefore + 1, @"play.large bubble splits into 2 (+1 net)");
        BBCheck([scoreLabel.text isEqualToString:@"000010"], @"play.score label refreshes after the hit", scoreLabel.text);
        NSInteger children = 0;
        for (BubbleNode *b in bubbles) {
            if (b.tier == 2 && fabs(b.bubbleRadius - target.bubbleRadius * 0.62) < 0.01) children++;
        }
        BBCheckInt(children, 2, @"play.two medium children replace the large bubble");
    }

    // ---- cooldown blocks an immediate second shot
    NSInteger countAtCooldown = (NSInteger)bubbles.count;
    BBKeyDown(g, kKeySpace);
    BBCheckInt((NSInteger)bubbles.count, countAtCooldown, @"play.wire cooldown blocks an immediate refire");

    // ---- A / D keyboard movement through update:
    ShooterNode *shooter = [g valueForKey:@"shooter"];
    shooter.position = CGPointMake(512, shooter.position.y);
    BBKeyDown(g, kKeyD);
    [g setValue:@(0.0) forKey:@"lastUpdateTime"];
    [g update:500.0];
    [g update:500.1];
    BBCheck(shooter.position.x > 512.0 + 5.0, @"play.D key moves the shooter right",
            [NSString stringWithFormat:@"x=%.1f", shooter.position.x]);
    BBKeyUp(g, kKeyD);
    CGFloat rightX = shooter.position.x;
    BBKeyDown(g, kKeyA);
    [g update:500.2];
    BBCheck(shooter.position.x < rightX - 5.0, @"play.A key moves the shooter left",
            [NSString stringWithFormat:@"x=%.1f", shooter.position.x]);
    BBKeyUp(g, kKeyA);
    CGFloat afterA = shooter.position.x;
    [g update:500.3];
    BBKeyDown(g, kKeyLeft);
    [g update:500.4];
    BBCheck(shooter.position.x < afterA - 5.0, @"play.left arrow also moves the shooter", nil);
    BBKeyUp(g, kKeyLeft);
    CGFloat afterLeft = shooter.position.x;
    BBKeyDown(g, kKeyRight);
    [g update:500.5];
    BBCheck(shooter.position.x > afterLeft + 5.0, @"play.right arrow also moves the shooter", nil);
    BBKeyUp(g, kKeyRight);

    // ---- clear the rest of the level through real Space presses
    [g setValue:@(1.0e9) forKey:@"invulnerableTimer"];
    NSInteger shots = 0;
    NSInteger guard = 0;
    while (bubbles.count > 0 && guard < 500) {
        guard++;
        BubbleNode *hit = [self aimAndFire:g];
        if (!hit) break;
        shots++;
    }
    BBCheckInt((NSInteger)bubbles.count, 0, @"play.all bubbles cleared by firing");
    BBCheckInt(shots, (NSInteger)cfg.initialBubbles * 7 - 1,
               @"play.level 1 takes 7 shots per large bubble (first already fired)");

    BBCheckInt([[g valueForKey:@"state"] integerValue], 1, @"play.emptying bubbles enters level-cleared state");
    double tRemaining = [[g valueForKey:@"remainingTime"] doubleValue];
    NSInteger bonus = (NSInteger)tRemaining * 5;
    NSInteger expectedScore = 250 * (NSInteger)cfg.initialBubbles + bonus;
    BBCheckInt([[g valueForKey:@"score"] integerValue], expectedScore,
               @"play.score = 250 per large bubble + time-left x5 bonus");
    SKNode *overlay = BBFindNode(g, @"overlay");
    SKLabelNode *prompt = (SKLabelNode *)BBFindNode(g, @"overlayPrompt");
    BBCheck(overlay != nil && BBFindNode(g, @"overlayPanel") != nil
            && BBFindNode(g, @"overlayTitle") != nil && prompt != nil,
            @"play.level-cleared overlay appears with panel, title and prompt", nil);
    BBCheck([prompt.text containsString:@"ENTER"], @"play.level-cleared prompt mentions ENTER", prompt.text);
    SKNode *ovBox = BBFindNode(g, @"overlayBox");
    SKNode *ovDim = BBFindNode(g, @"overlayDim");
    SKNode *ovPanel = BBFindNode(g, @"overlayPanel");
    BBCheck(ovBox != nil && ovDim != nil && ovPanel != nil && ovBox.zPosition > ovDim.zPosition
            && prompt.zPosition > ovPanel.zPosition,
            @"play.overlay text box and prompt stack above the dim layer and panel", nil);

    // ---- ENTER advances to the next level, carrying score
    NSInteger clearedScore = [[g valueForKey:@"score"] integerValue];
    BBKeyDown(g, kKeyReturn);
    GameScene *g2 = (GameScene *)[self waitForSceneClass:[GameScene class] differentFrom:g timeout:4.0];
    BBCheck(g2 != nil, @"play.ENTER on the level-cleared overlay advances", nil);
    if (!g2) return;
    BBCheckInt([[g2 valueForKey:@"level"] integerValue], 2, @"play.next level is 2");
    BBCheckInt([[g2 valueForKey:@"score"] integerValue], clearedScore, @"play.score carries into the next level");
    BBCheckInt([[g2 valueForKey:@"lives"] integerValue], 3, @"play.lives reset to 3 on the next level");
    BBCheckInt([[g2 valueForKey:@"state"] integerValue], 0, @"play.next level starts playing");
    LevelConfig *cfg2 = [LevelsManager configForLevel:2 difficulty:BBDifficultyEasy];
    NSMutableArray<BubbleNode *> *bubbles2 = [g2 valueForKey:@"bubbles"];
    BBCheckInt((NSInteger)bubbles2.count, cfg2.initialBubbles, @"play.next level spawns its own bubbles");
    BBCheck(BBFindNode(g2, @"overlay") == nil, @"play.next level has no overlay", nil);
    BBCheck([((SKLabelNode *)BBFindNode(g2, @"levelLabel")).text isEqualToString:@"LEVEL 02 / 100"],
            @"play.next level HUD shows LEVEL 02 / 100", nil);

    // ---- timer expiry -> game over
    [g2 setValue:@(1.0e9) forKey:@"invulnerableTimer"];
    [g2 setValue:@(0.01) forKey:@"remainingTime"];
    [g2 setValue:@(0.0) forKey:@"lastUpdateTime"];
    [g2 update:8000.0];
    [g2 update:8000.05];
    BBCheckInt([[g2 valueForKey:@"state"] integerValue], 2, @"gameover.timer expiry enters game-over state");
    SKNode *overlay2 = BBFindNode(g2, @"overlay");
    SKLabelNode *prompt2 = (SKLabelNode *)BBFindNode(g2, @"overlayPrompt");
    BBCheck(overlay2 != nil && BBFindNode(g2, @"overlayTitle") != nil && prompt2 != nil
            && [prompt2.text containsString:@"ENTER"] && [prompt2.text containsString:@"ESC"],
            @"gameover.overlay prompt offers ENTER high scores / ESC menu", prompt2.text);
    BBCheck([((SKLabelNode *)BBFindNode(g2, @"timeLabel")).text isEqualToString:@"0:00"],
            @"gameover.HUD clock reads 0:00", ((SKLabelNode *)BBFindNode(g2, @"timeLabel")).text);

    NSArray<NSDictionary *> *board = [ScoreStore topScores];
    NSDictionary *top = board.firstObject;
    BBCheck(board.count == 1 && top != nil
            && [top[@"score"] integerValue] == clearedScore
            && [top[@"level"] integerValue] == 2
            && [top[@"difficulty"] integerValue] == BBDifficultyEasy
            && [top[@"character"] isEqualToString:@"Bolt"],
            @"gameover.score is saved with level, difficulty and character", nil);

    // Space must not resume a finished run
    [g2 setValue:@(0.0) forKey:@"wireCooldown"];
    BBKeyDown(g2, kKeySpace);
    BBCheckInt([[g2 valueForKey:@"state"] integerValue], 2, @"gameover.space does not resume play");

    // ---- ENTER -> high scores showing the new entry
    BBKeyDown(g2, kKeyReturn);
    HighScoreScene *hs = (HighScoreScene *)[self waitForSceneClass:[HighScoreScene class] differentFrom:g2 timeout:4.0];
    BBCheck(hs != nil, @"gameover.ENTER opens HighScoreScene", nil);
    if (hs) {
        SKLabelNode *v0 = (SKLabelNode *)BBFindNode(hs, @"scoreValue0");
        SKLabelNode *d0 = (SKLabelNode *)BBFindNode(hs, @"scoreDifficulty0");
        NSString *expectedText = [NSString stringWithFormat:@"%06ld", (long)clearedScore];
        BBCheck(v0 != nil && [v0.text isEqualToString:expectedText],
                @"gameover.high scores lists the new score at rank 1", v0.text);
        BBCheck(d0 != nil && [d0.text isEqualToString:@"EASY"], @"gameover.high scores shows EASY", d0.text);
        BBCheck(BBFindNode(hs, @"medal0") != nil && BBFindNode(hs, @"scoreRow0") != nil
                && BBFindNode(hs, @"emptyLabel") == nil,
                @"gameover.high scores renders medal + row (not the empty state)", nil);
        BBKeyDown(hs, kKeyReturn);
        MainMenuScene *m2 = (MainMenuScene *)[self waitForSceneClass:[MainMenuScene class] differentFrom:hs timeout:4.0];
        BBCheck(m2 != nil, @"gameover.ENTER in high scores returns to the menu", nil);
        if (m2) {
            SKLabelNode *best = (SKLabelNode *)BBFindNode(m2, @"bestLabel");
            BBCheck([best.text containsString:expectedText], @"gameover.menu BEST reflects the saved score", best.text);
        }
    }
}

#pragma mark - Lives, game over by collision, victory

- (void)testLivesAndGameOverByCollision {
    BBSection(@"Lives & game over by collision");
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"BBHighScores"];
    GameSettings *s = [GameSettings shared];
    s.difficulty = BBDifficultyMedium;
    s.characterIndex = 1; // Ember
    [s save];

    CGSize size = self.view.bounds.size;
    GameScene *scene = [[GameScene alloc] initWithSize:size level:5 difficulty:BBDifficultyMedium characterIndex:1 totalScore:300];
    scene.scaleMode = SKSceneScaleModeResizeFill;
    [self.view presentScene:scene];
    GameScene *g = (GameScene *)[self waitForSceneClass:[GameScene class] differentFrom:nil timeout:4.0];
    if (!g) { BBCheck(NO, @"lives.scene presents", nil); return; }
    [g setValue:@(1.0e9) forKey:@"invulnerableTimer"];

    NSMutableArray<BubbleNode *> *bubbles = [g valueForKey:@"bubbles"];
    LevelConfig *cfg = [LevelsManager configForLevel:5 difficulty:BBDifficultyMedium];
    BBCheckInt((NSInteger)bubbles.count, cfg.initialBubbles, @"lives.level 5 spawns its config bubble count");
    BBCheckInt([[g valueForKey:@"score"] integerValue], 300, @"lives.carried-in score is kept");
    SKLabelNode *diffLabel = (SKLabelNode *)BBFindNode(g, @"difficultyLabel");
    BBCheck([diffLabel.text containsString:@"MEDIUM"] && [diffLabel.text containsString:@"EMBER"],
            @"lives.HUD shows MEDIUM · EMBER", diffLabel.text);
    NSArray<SKSpriteNode *> *hearts = [g valueForKey:@"heartIcons"];

    SEL hitSel = NSSelectorFromString(@"playerHitByBubble:");
    // first hit: survives
    BubbleNode *b1 = bubbles.firstObject;
    NSUInteger c0 = bubbles.count;
    ((void (*)(id, SEL, id))objc_msgSend)(g, hitSel, b1);
    BBCheckInt([[g valueForKey:@"lives"] integerValue], 2, @"lives.a collision costs one life");
    BBCheck(![bubbles containsObject:b1] && bubbles.count == c0 - 1, @"lives.the colliding bubble is removed", nil);
    BBCheckInt([[g valueForKey:@"state"] integerValue], 0, @"lives.play continues with 2 lives");
    BBCheck([[g valueForKey:@"invulnerableTimer"] doubleValue] > 0.5, @"lives.hit grants brief invulnerability", nil);
    BBCheck(hearts[2].alpha < 0.5 && hearts[0].alpha > 0.9 && hearts[1].alpha > 0.9, @"lives.third heart dims after one hit", nil);
    BBCheck(BBFindNode(g, @"overlay") == nil, @"lives.no overlay while still alive", nil);

    // second & third hit
    ((void (*)(id, SEL, id))objc_msgSend)(g, hitSel, bubbles.firstObject);
    BBCheckInt([[g valueForKey:@"lives"] integerValue], 1, @"lives.second hit leaves 1 life");
    BBCheck(hearts[1].alpha < 0.5 && hearts[0].alpha > 0.9, @"lives.second heart dims after two hits", nil);
    ((void (*)(id, SEL, id))objc_msgSend)(g, hitSel, bubbles.firstObject);
    BBCheckInt([[g valueForKey:@"lives"] integerValue], 0, @"lives.third hit leaves 0 lives");
    BBCheckInt([[g valueForKey:@"state"] integerValue], 2, @"lives.losing all lives triggers game over");
    BBCheck(hearts[0].alpha < 0.5 && hearts[1].alpha < 0.5 && hearts[2].alpha < 0.5, @"lives.all hearts dim at game over", nil);
    BBCheck(BBFindNode(g, @"overlay") != nil && BBFindNode(g, @"overlayTitle") != nil,
            @"lives.game-over overlay appears", nil);

    NSDictionary *top = [ScoreStore topScores].firstObject;
    BBCheck([top[@"score"] integerValue] == 300 && [top[@"level"] integerValue] == 5
            && [top[@"difficulty"] integerValue] == BBDifficultyMedium
            && [top[@"character"] isEqualToString:@"Ember"],
            @"lives.game over saves score with level 5, MEDIUM, Ember", nil);

    BBKeyDown(g, kKeyEsc);
    MainMenuScene *m = (MainMenuScene *)[self waitForSceneClass:[MainMenuScene class] differentFrom:g timeout:4.0];
    BBCheck(m != nil, @"lives.ESC from game over returns to the menu", nil);
}

- (void)testVictory {
    BBSection(@"Victory on level 100");
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"BBHighScores"];
    GameSettings *s = [GameSettings shared];
    s.difficulty = BBDifficultyHard;
    s.characterIndex = 3; // Nova
    [s save];

    CGSize size = self.view.bounds.size;
    GameScene *scene = [[GameScene alloc] initWithSize:size level:100 difficulty:BBDifficultyHard characterIndex:3 totalScore:1000];
    scene.scaleMode = SKSceneScaleModeResizeFill;
    [self.view presentScene:scene];
    GameScene *g = (GameScene *)[self waitForSceneClass:[GameScene class] differentFrom:nil timeout:4.0];
    if (!g) { BBCheck(NO, @"victory.scene presents", nil); return; }
    [g setValue:@(1.0e9) forKey:@"invulnerableTimer"];

    NSMutableArray<BubbleNode *> *bubbles = [g valueForKey:@"bubbles"];
    BBCheckInt((NSInteger)bubbles.count, [LevelsManager configForLevel:100 difficulty:BBDifficultyHard].initialBubbles,
               @"victory.level 100 spawns bubbles");
    SKLabelNode *diffLabel = (SKLabelNode *)BBFindNode(g, @"difficultyLabel");
    BBCheck([diffLabel.text containsString:@"HARD"] && [diffLabel.text containsString:@"NOVA"],
            @"victory.HUD shows HARD · NOVA", diffLabel.text);

    // Clear the board instantly and re-run the clear check.
    for (BubbleNode *b in [bubbles copy]) [b removeFromParent];
    [bubbles removeAllObjects];
    ((void (*)(id, SEL))objc_msgSend)(g, NSSelectorFromString(@"checkLevelCleared"));
    BBCheckInt([[g valueForKey:@"state"] integerValue], 3, @"victory.clearing level 100 enters victory state");
    SKNode *ov = BBFindNode(g, @"overlay");
    SKLabelNode *prompt = (SKLabelNode *)BBFindNode(g, @"overlayPrompt");
    BBCheck(ov != nil && BBFindNode(g, @"overlayTitle") != nil && prompt != nil && [prompt.text containsString:@"ENTER"],
            @"victory.overlay appears with an ENTER prompt", prompt.text);

    NSDictionary *top = [ScoreStore topScores].firstObject;
    BBCheck([top[@"score"] integerValue] == 1000 && [top[@"level"] integerValue] == 100
            && [top[@"difficulty"] integerValue] == BBDifficultyHard
            && [top[@"character"] isEqualToString:@"Nova"],
            @"victory.final score saved with level 100, HARD, Nova", nil);

    BBKeyDown(g, kKeyReturn);
    HighScoreScene *hs = (HighScoreScene *)[self waitForSceneClass:[HighScoreScene class] differentFrom:g timeout:4.0];
    BBCheck(hs != nil, @"victory.ENTER opens HighScoreScene", nil);
    if (hs) {
        SKLabelNode *v0 = (SKLabelNode *)BBFindNode(hs, @"scoreValue0");
        SKLabelNode *d0 = (SKLabelNode *)BBFindNode(hs, @"scoreDifficulty0");
        BBCheck(v0 != nil && [v0.text isEqualToString:@"001000"] && d0 != nil && [d0.text isEqualToString:@"HARD"],
                @"victory.high scores lists 001000 · HARD", [NSString stringWithFormat:@"%@ %@", v0.text, d0.text]);
        BBKeyDown(hs, kKeyEsc);
        MainMenuScene *m = (MainMenuScene *)[self waitForSceneClass:[MainMenuScene class] differentFrom:hs timeout:4.0];
        BBCheck(m != nil, @"victory.ESC from high scores returns to the menu", nil);
    }
}

@end
