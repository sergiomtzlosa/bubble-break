#import <SpriteKit/SpriteKit.h>
#import "BBCommon.h"

#define BB_CHAR_WIDTH 72.0
#define BB_CHAR_HEIGHT 84.0

@interface BBCharacter : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *tagline;
@property (nonatomic, strong) NSColor *bodyColor;
@property (nonatomic, strong) NSColor *accentColor;
@property (nonatomic, assign) NSInteger accessory;
@end

// Idle is the standing pose; WalkA / WalkB are the two alternating stride poses.
typedef NS_ENUM(NSInteger, BBCharacterPose) {
    BBCharacterPoseIdle = 0,
    BBCharacterPoseWalkA,
    BBCharacterPoseWalkB,
    BBCharacterPoseCount
};

@interface CharacterCatalog : NSObject
+ (NSArray<BBCharacter *> *)characters;
+ (BBCharacter *)characterAtIndex:(NSInteger)index; // wraps around
+ (NSString *)nameAtIndex:(NSInteger)index;         // wraps around
+ (SKTexture *)textureAtIndex:(NSInteger)index;     // idle pose, wraps around, cached
+ (SKTexture *)textureAtIndex:(NSInteger)index pose:(BBCharacterPose)pose; // wraps around, cached
+ (SKNode *)characterNodeAtIndex:(NSInteger)index;  // 72x84 idle sprite, cached texture
@end
