#import "GameSettings.h"

@implementation GameSettings

+ (instancetype)shared {
    static GameSettings *settings;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        settings = [GameSettings new];
        [settings load];
    });
    return settings;
}

- (void)load {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    self.difficulty = (BBDifficulty)[d integerForKey:@"BBDifficulty"];
    self.characterIndex = [d integerForKey:@"BBCharacterIndex"];
    self.musicVolume = [d objectForKey:@"BBMusicVolume"] ? [d floatForKey:@"BBMusicVolume"] : 0.55f;
    self.sfxVolume = [d objectForKey:@"BBSFXVolume"] ? [d floatForKey:@"BBSFXVolume"] : 0.8f;
    if (self.difficulty < 0 || self.difficulty > 2) self.difficulty = BBDifficultyEasy;
    if (self.characterIndex < 0) self.characterIndex = 0;
}

- (void)save {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    [d setInteger:self.difficulty forKey:@"BBDifficulty"];
    [d setInteger:self.characterIndex forKey:@"BBCharacterIndex"];
    [d setFloat:self.musicVolume forKey:@"BBMusicVolume"];
    [d setFloat:self.sfxVolume forKey:@"BBSFXVolume"];
}

@end
