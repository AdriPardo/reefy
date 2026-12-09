# REEFY — Roadmap

The week estimates in the original brief are orientation, not a schedule. A phase is done when its result is in the project, `flutter analyze` is clean, and the critical tests for that phase pass.

The engine changed after the Unity 6.3 foundation was merged. Later phases keep the same product scope. They are built on Flutter and Flame.

## Phase 0 — Foundation (done)

- Flutter and Flame project at the repository root, replacing the Unity tree
- Portrait lock on Android, iOS, and at runtime
- Reference frame 1080 by 1920, with responsive Flutter layout
- Bootstrap, Main Menu, and a Flame gameplay placeholder
- `lib/core`, `lib/shell`, and `lib/game`
- Foundation tests, including the main-menu widget test
- GDD, architecture, this roadmap

**Result:** a project that runs the shell. Gameplay is not in this phase.

Verified with Flutter 3.50.1 and Flame 1.38.2: `flutter analyze` and `flutter test`.

## Phase 1 — Core gameplay (done)

- Conveyor with objects that spawn at one end and move toward the classification end
- Three containers, red, blue, and yellow
- Touch input that classifies the lead object once per press
- Correct sort +10, wrong sort or an unsorted exit spends one life
- HUD score and lives, game over at zero lives, play again, and return to the menu
- Rules in `lib/rules`, Flame playfield in `lib/game`
- Constant belt speed and spawn interval in `RoundConfig`

**Result:** the first playable round, at constant difficulty.

Verified with Flutter 3.50.1 and Flame 1.38.2: `flutter analyze` and `flutter test`.

## Phase 2 — Advanced gameplay (done)

- Combos and multipliers, with extra milestones added on `RoundConfig` only
- A difficulty schedule that changes belt speed or spawn interval, not both in one step, and not the color count
- Personal best on the HUD and on game over
- Pause that freezes belt time, spawns, and life or score changes, while Resume and Menu stay tappable
- `RoundStatus` is `playing`, `paused`, or `gameOver`. Invalid jumps are refused

**Result:** the main loop scores streaks and gets faster.

Verified with Flutter 3.50.1 and Flame 1.38.2: `flutter analyze` and `flutter test`.

## Phase 3 — Progression (done)

- Coins from a finished round and from a completed challenge, with no effect on speed, score, or lives
- About 30 challenges as one data list, evaluated from a round result, each reward granted once
- A daily reward sequence on the local calendar. Claiming is optional and never blocks Play
- Themes, object skins, container looks, and backgrounds. Shop spends coins. Collection shows what is owned
- Versioned JSON save (`saveVersion` 2), migration from version 1, and a backup that a corrupt write does not replace
- Second Chance and Slow Motion behind one `Booster` interface, with a starting stock so the round is testable without ads

**Result:** an offline MVP that remembers the player.

## Phase 4 — Presentation (done)

- Reachable screens: bootstrap, main menu, gameplay, pause, game over / results, challenges, shop, collection, settings
- Music and effect volumes, stored independently
- Original short tones for correct, wrong, combo, button, reward, and game over. Tests use a silent output
- Spawn, travel, correct, wrong, life lost, combo, and game over motion. None of it delays the next tap
- Safe area and a one-line first-run hint with a dismiss control
- The Flame playfield and Flutter screens cover the visual target. No extra shader package

**Result:** a coherent offline shell.

## Phase 5 — Monetization and analytics (policy and seams, SDK not installed)

- `Analytics` with a debug logger and a no-op. Events match the GDD, with score, duration, difficulty step, mistakes, mode, and reward type when the event has them
- `AdPolicy`: rewarded ads are opt-in, interstitials only between rounds, never during a round, never at cold start, frequency capped, never back to back
- A local gateway that records a would-be impression. It completes a reward only when a debug or test double allows it. Normal play does not pop a fake ad
- `storeCatalog`: remove ads 3.99 EUR (non-consumable), coin packs 0.99 / 2.99 / 4.99, themes 1.99 to 3.99. No subscriptions
- `adsRemoved` is a local presentation flag. Documented as something the store must restore later

Not installed: `google_mobile_ads`, `in_app_purchase`, and a live restore.

Analytics (done): Firebase Analytics behind a first-launch opt-in card and a Settings switch. Collection is off by default in Info.plist and the manifest, ad storage and the advertising identifier stay off, and events go out only after a yes. It stays inactive until `lib/core/firebase_config.dart` has the project keys. Steps in `docs/firebase-setup.md`.

**Result:** the rules a later SDK has to obey, without a store account.

## Phase 5b — Engagement and retention (done)

- Rising difficulty that adds things, not only speed: a fourth and fifth color, a second faster belt, wild, bomb, chameleon, and coin objects
- Perfect sorts, fever, color symbols for color-blind players
- Guided first round and one-line banners for each new mechanic
- Redesigned shell and playfield: night theme, chunky buttons, animated menu, icon HUD, combo meter, particles, objects that fly into their container
- Results screen built for "one more round": new best, near-miss line, rewards, level-ups, challenge and mission progress
- Levels with XP and rewards, three daily missions, a seven-day streak calendar, a daily run with a date seed, boosters for coins
- New sound set and music loop, a pool of effect players, combo pitch, haptics
- Spanish and English text
- Save version 3, migrated from version 2

## Phase 6 — QA and release (still manual)

- Device pass
- Performance pass on a phone (60 FPS, pooling if a profile asks for it)
- Icon, screenshots, and the store listing
- TestFlight testing of the build GitHub Actions uploads, and Google Play testing
- Release candidate

**Result:** a candidate build. iOS upload is the workflow in `docs/ios-release.md`. Google Play upload is still manual.

## Acceptance reminder

Ads, IAP, and store assets are not required to call the core game done. The acceptance list is in `Documentation/GDD.md` section 15.
