# Bubble Break

Bubble Break is a Pang-style 2D arcade game for macOS, written in Objective-C with SpriteKit. Fire a wire upward from your shooter at the bottom of the playfield and pop bouncing bubbles before they touch you. Hit a large bubble and it splits into two medium bubbles; hit a medium and it splits into two small bubbles; pop the small ones to clear the board.

![BubbleBreak](preview.png)

All art, music, sound effects, and the app icon are generated procedurally — there are no external image or audio assets.

## Features

- **100 procedural levels** — each level is deterministically generated from the level number and difficulty, so a given level always plays the same.
- **3 difficulties** — Easy, Medium, and Hard, each with its own bubble count, time limit, speed, size scale, color palette, and music style.
- **6 playable characters** — Bolt, Ember, Mint, Nova, Sunny, and Rosa, each with a distinct look, tagline, and animated walk cycle.
- **6 bubble shapes** — circle, hexagon, star, diamond, heart, and blob.
- **Procedural audio** — an endless, difficulty-based synth soundtrack plus eight sound effects (shoot, split, pop, hurt, win, lose, select, back) with independent music and SFX volume controls.
- **Full set of screens** — Main Menu, Level Select (all 100 levels unlocked from the start), Help, High Scores (top 10), and gameplay with pause and result overlays.
- **Local persistence** — difficulty, character, volume settings, and top-10 high scores are saved via `NSUserDefaults`.
- **Mouse support in menus** — hover and click on the Main Menu, Level Select, Help, and High Scores screens; gameplay itself stays keyboard-only.

## Requirements

- macOS 12.0 or later
- Xcode with the macOS SDK
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)

## Build & Run

The Xcode project is generated from `project.yml`:

```sh
xcodegen generate
xcodebuild -project BubbleBreak.xcodeproj -scheme BubbleBreak \
  -configuration Debug -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
open build/Build/Products/Debug/BubbleBreak.app
```

Or open `BubbleBreak.xcodeproj` in Xcode after running `xcodegen generate` and press Run.

## Gameplay

- Each level starts with a set number of large bubbles bouncing around the playfield.
- Press **Space** to fire a vertical wire from your shooter. It hits the first bubble in your column.
- Large bubble hit → two medium bubbles. Medium hit → two small bubbles. Small hit → popped.
- A bubble that touches your shooter costs one of your **3 lives**; you get 2 seconds of invulnerability afterward.
- Clear all bubbles before the timer runs out to advance. Letting the timer expire or losing all lives ends the run.
- Clearing level 100 shows the victory screen.
- Your score carries across levels within a run. Starting from Play begins a new run at level 1; Level Select lets you jump to any level.

### Scoring

| Event | Points |
| --- | --- |
| Hit a large bubble | 10 × (difficulty + 1) |
| Hit a medium bubble | 20 × (difficulty + 1) |
| Pop a small bubble | 50 × (difficulty + 1) |
| Level clear bonus | remaining seconds × 5 × (difficulty + 1) |

Scores that make the top 10 are saved to the High Scores screen.

### Difficulties

| | Easy | Medium | Hard |
| --- | --- | --- | --- |
| Base bubble count | 5 | 7 | 9 |
| Base time limit | 150 s | 120 s | 90 s |
| Base speed scale | 0.85 | 1.05 | 1.30 |
| Size scale | 1.15 | 1.00 | 0.90 |
| Music tempo | 92 BPM | 112 BPM | 140 BPM |

Bubble count increases and the time limit decreases slightly every 20 levels.

## Controls

### Menus

| Action | Keys / Input |
| --- | --- |
| Navigate rows or level grid | Arrow keys |
| Change character / difficulty | Left / Right arrows, or click the left/right half of the row |
| Confirm / play | Enter or Space, or click |
| Back | Esc |

### Gameplay

| Action | Keys |
| --- | --- |
| Move shooter | Left / Right arrows or A / D |
| Fire wire | Space |
| Pause | P or Esc |
| Resume (while paused) | P, Esc, Enter, or Space |
| Quit to menu (while paused) | Q or M |
| Advance after level clear | Enter |
| Game over / victory | Enter for High Scores, Esc for Main Menu |

## Screens

- **Main Menu** — Play, Level Select, Character selector, Difficulty selector, Help, and High Scores.
- **Level Select** — a 10×10 grid of all 100 levels with keyboard and mouse navigation.
- **Help** — control reference and a bubble evolution guide.
- **High Scores** — top 10 scores with medal badges for the top three.
- **Game** — the playfield with HUD (score, lives, level, difficulty, timer), pause overlay, and level clear / game over / victory overlays.

## Project Structure

```
project.yml                 XcodeGen manifest
tools/
  make_icon.swift/.sh       Generates the procedural app icon
  run_tests.sh              Builds the app and runs the in-app UI test suite
BubbleBreak/
  main.m                    Application entry point
  AppDelegate.h/m           Window, SKView, app menu, and debug/test hooks
  BBGameView.h/m            SKView subclass that acts as first responder
  BBCommon.h                Shared enums, helpers, fonts, and layout constants
  BBTheme.h/m               Procedural art toolkit (gradients, glow, titles, panels, backgrounds)
  BBShapes.h/m              Path factory for the six bubble shapes
  Info.plist                Bundle metadata
  Assets.xcassets/          Generated app icon set
  Resources/AppIcon.icns    Generated icon for the app bundle
  Game/
    GameSettings.h/m        Persisted difficulty, character, and volume settings
    LevelConfig.h/m         Per-level configuration object
    LevelsManager.h/m       Deterministic 100-level generator
    BubbleNode.h/m          Bubble rendering, movement, and splitting
    ShooterNode.h/m         Player character and platform with walk animation
    CharacterCatalog.h/m    The six procedurally drawn characters
    ScoreStore.h/m          Top-10 high score persistence
    AudioEngine.h/m         Procedural music and sound-effect synthesizer
  Scenes/
    MainMenuScene.h/m       Main menu
    LevelSelectScene.h/m    100-level grid
    GameScene.h/m           Gameplay, HUD, overlays, and effects
    HelpScene.h/m           Controls and bubble evolution guide
    HighScoreScene.h/m      High score table
  UITests/
    BBUITests.h/m           In-app UI test harness
```

## Testing

The app includes an in-app UI test harness that exercises level generation, characters, bubbles, scoring, settings, audio state, menu navigation, mouse input, walking animation, pause behavior, and full gameplay flows.

```sh
./tools/run_tests.sh
```

The script regenerates the Xcode project, builds the Debug app, runs `BubbleBreak --uitest`, and exits with status `0` when every check passes.

## App Icon

The icon is generated procedurally by `tools/make_icon.swift`, which draws a glossy blue bubble hooked by a golden wire on a starfield. Regenerate the icon assets with:

```sh
./tools/make_icon.sh
```

This updates `BubbleBreak/Assets.xcassets/AppIcon.appiconset` and `BubbleBreak/Resources/AppIcon.icns`.

## Debug & Test Launch Options

These flags are intended for smoke testing and are harmless during normal play:

| Flag | Effect |
| --- | --- |
| `--scene menu\|game\|help\|scores\|levels` | Start on a specific scene |
| `--autostart` | Alias for `--scene game` |
| `--level N` | Start at level `N` (1–100) |
| `--demo` | Auto-aim and fire continuously; player stays invulnerable |
| `--time N` / `--score N` | Override the level timer / starting score |
| `--uitest` | Run the in-app UI test suite and exit (0 pass / 1 fail) |
| `--keys "125,126,36"` | Feed synthetic key presses (comma-separated key codes; trailing `!` holds a key down) |
| `--click "x,y"` | Synthetic mouse move and click at scene coordinates |
| `--screenshot PATH` | Render the active scene to a PNG after `--delay` seconds (default 0.9) and quit |

## Notes

- The deployment target is macOS 12.0, which is required by current Xcode releases.
- A `CoreAudioTypes` auto-link warning during build is harmless — the SDK framework is header-only.
- If `swift` on your PATH is not the Xcode toolchain, use `xcrun swift` for Swift scripts.
