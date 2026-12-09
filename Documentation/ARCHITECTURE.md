# REEFY — Architecture

The playable round, the local save, and the meta screens live in this tree. Domain rules stay in pure Dart. Flame draws the belt and forwards taps. The shell shows the HUD, pause, results, and the menu screens. Analytics, ads, and the store are interfaces. The only vendor SDK is Firebase Analytics, which sends nothing until the player says yes (see `docs/firebase-setup.md`).

The Unity 6.3 project that landed on `master` in pull request 1 has been replaced. The current engine is Flutter for the app shell and Flame for the playfield. There is no second engine tree in this repository.

## Principles

- Domain rules stay out of view widgets.
- Balance numbers live in data, not in controllers.
- No `GameManager` that owns every system.
- No circular imports between layers.
- Singletons are not the default access pattern.
- Interfaces only where a seam is real (analytics, ads, purchases, boosters).
- No backend, accounts, or live services are required to play.
- Names in code are English. Comments in code are English.

## Runtime shape

```text
main
  -> locks portrait and the ink system bars
  -> runs ReefyApp, which owns ReefyServices
Bootstrap (/)
  -> applies the same chrome again
  -> replaces itself with Main Menu
Main Menu (/menu)
  -> Play, Challenges, Shop, Collection, Settings
  -> an optional daily claim that never hides Play
Gameplay (/play)
  -> Flutter HUD reads a RoundSnapshot (score, best, lives, combo, multiplier)
  -> ReefyPlayfield draws the belt from the selected cosmetic
  -> a container press classifies only the lead object on Round
  -> Pause freezes Round and leaves Resume and Menu tappable
  -> zero lives shows score, best, and coins on the same route
  -> Play again calls Round.restart
  -> Menu pops back to Main Menu
```

`lib/shell/shell_chrome.dart` is the portrait and frame-timing note. `ProductInfo.targetFrameRate` is 60. Flutter follows the display refresh rate, so the app does not install a custom ticker and does not add a wakelock plugin.

The reference frame is 1080 by 1920. That pair is a design constant for later art and for tests. Widgets lay out from `MediaQuery` and constraints. The Flame playfield measures its belt and containers from the canvas it is given. Nothing assumes a fixed pixel canvas.

Belt positions in the rules are fractions of `RoundConfig.beltLength` (default 1). The playfield maps that fraction onto the visible belt. Opening speed is 0.25 belt lengths per second. The first later object spawns 1.6 seconds after the one that opens the round. `DifficultyCursor` replaces those numbers when elapsed time crosses a step. Slow motion multiplies belt speed only, and pause stops the clock that ends it. The playfield clamps a single frame to 0.1 seconds so a hitch cannot dump the belt. That clamp is presentation safety. The rules still accept any `dt` a test passes in.

## Layers

| Path | Now | May depend on |
|---|---|---|
| `lib/core` | Product constants and route names. Pure Dart. No Flame, no Flutter. | Nothing in this repo |
| `lib/rules` | Round, combos, difficulty steps, classification, lives, tap guard. Pure Dart. | Nothing in this repo |
| `lib/progression` | Save, coins, challenges, daily rewards, cosmetics, boosters | `lib/core`, `lib/rules` (the round result) |
| `lib/services` | Analytics, ad policy, store catalog, rewards, audio | `lib/core`, `lib/progression`, `lib/rules` |
| `lib/shell` | Bootstrap, menu, HUD, pause, results, meta screens | `lib/core`, `lib/rules`, `lib/progression`, `lib/services`, `lib/game`, Flutter, `material_ui` |
| `lib/game` | `ReefyPlayfield`, layout, and cosmetic drawing | `lib/rules`, `lib/game/presentation.dart`, Flame |
| `test` | Rules, save, services, menu, layout, one playfield press | the libraries above |

`lib/rules` does not import Flutter, Flame, `lib/services`, or `lib/progression`. Tests of score and lives do not need a game widget.

`lib/game` does not import `lib/shell`. Cosmetic colors live in `lib/game/presentation.dart`. The shell resolves a `Presentation` from the selected ids and passes it in. Objects stay data on `Round` and are drawn by one belt layer.

`ReefyPlayfield` owns one `Round`. `pressContainer` asks `TapGuard` whether this pointer is already down, then calls `Round.classify` only while the round is playing. The shell never decides if a color matched. It listens to `ValueNotifier<RoundSnapshot>` for the HUD, pause, and the results panel. The screen disposes that notifier. Play again calls `restart` on the same game instance. The screen writes the best score, grants challenges, and plays a cue. It does not change the points the round already awarded.

The camera viewfinder is anchored at the top left, so belt coordinates match the canvas. Containers are `PositionComponent`s with `TapCallbacks`. Classification runs on pointer down. Pointer up and cancel only release the guard. A flash, a shake, and a floating score do not sit on the hit path and do not delay the next down.

`PlayerProgress` is the save in memory. `SaveRepository` writes `player_save.json` and copies a valid file to `player_save.json.bak` before replacing it. A corrupt primary falls back to that backup. If both are unreadable, the session uses defaults and leaves the bad bytes on disk. Widget tests and `FLUTTER_TEST` use an in-memory store.

`ReefyServices` is created by the app, not by a static singleton. It holds the progress, the analytics logger, the ad session, the store gateway, and the audio director. `RewardService` grants continue, double coins, or an extra daily only after `AdGateway.completeRewarded` returns true. `LocalAdGateway` returns false unless a test sets the flag. `StoreGateway.completesPurchases` is false in normal play, so the catalog cannot be bought by tapping it.

Flutter 3.50 deprecates `package:flutter/material.dart`. The shell uses `package:material_ui/material_ui.dart`, which is what the current app template generates.

## Module map

There is no `GameManager`, `ScoreManager`, or `SpawnController`. The responsibilities are the types below.

| Module | Where it lives |
|---|---|
| Gameplay | `ReefyPlayfield` draws and forwards taps |
| Scoring | `Round` and `ComboTable` |
| Difficulty | `DifficultyStep` on `RoundConfig`, applied by `DifficultyCursor` |
| Economy | `EconomyConfig`, `buyCosmetic`, `Booster` |
| Challenges | `challengeCatalog` and `challengeMet` over `RoundResult` |
| Progression | `PlayerProgress` grants coins, cosmetics, and daily rewards |
| Persistence | `PlayerSave` and `SaveRepository` |
| Monetization | `AdPolicy`, `AdGateway`, `storeCatalog`, `StoreGateway` |
| Analytics | `Analytics`, `DebugAnalytics`, `NoOpAnalytics`, `ConsentedAnalytics`, `AnalyticsSink` (`FirebaseAnalyticsSink`) |

Rules that stay in force:

- Scoring, difficulty, economy, and challenges do not import the shell.
- The shell reads state and forwards input. It does not decide if a sort was correct.
- Analytics and monetization are leaves. Nothing in `lib/rules` names Firebase, an ad SDK, or a purchase SDK.
- Domain types do not import Flame. The playfield may.

## State machine

`RoundTransitions` allows only these jumps on the round itself:

```text
playing -> paused
paused -> playing
playing -> gameOver
gameOver -> playing   (continue once, after a completed rewarded placement)
```

Restart replaces the round. It is not a jump from game over. Pause adds no elapsed time, so the belt, the spawn clock, the slow-motion timer, and life or score changes stay frozen. The pause panel is ordinary Flutter and stays interactive.

The shell routes are separate. Loading replaces itself with the menu. The menu pushes gameplay and the meta screens. Game over and results are one panel on `/play`, not a new route. Menu from that panel or from pause pops to the menu.

## Persistence

Local versioned JSON. No server. No `shared_preferences`, Hive, or sqflite.

```text
PlayerSave
  saveVersion
  coins
  bestScore
  totalGames
  totalPoints
  unlockedCosmetics
  completedChallenges
  selectedTheme
  selectedObjectSkin
  selectedContainer
  selectedBackground
  adsRemoved
  lastDailyRewardDate
  dailyRewardIndex
  musicVolume
  effectsVolume
  hintSeen
  secondChanceCharges
  slowMotionCharges
```

`ProductInfo.saveVersion` is `2`. A version 1 file migrates and keeps the fields it had. Missing keys use defaults. A selected id the player does not own falls back to the classic item. `adsRemoved` is a local presentation flag. `restoreAdsRemoved` is the function a later store restore should call. It is not wired to a store.

## Platform

- Portrait only. Android `android:screenOrientation="portrait"`. iOS `UISupportedInterfaceOrientations` is portrait. The Xcode target is iPhone and iPad (`TARGETED_DEVICE_FAMILY = "1,2"`) with `UIRequiresFullScreen`. On tablets `TabletFrame` scales the phone layouts. Runtime lock is `DeviceOrientation.portraitUp`, so upside-down is off as well.
- Company name `Reefy`, product name `REEFY`, version `1.0.5`.
- Android `applicationId` and iOS bundle id are `com.reefyapp.game`. The Android namespace matches the same id. The Kotlin package is `com.reefyapp.game`.
- The release manifest does not declare `INTERNET` itself. The Firebase plugins merge that permission into the release app, so rankings can connect after the player opts in. The debug and profile manifests still allow the Flutter tool's observatory.
- No ads or IAP SDK. Firebase Analytics is linked behind `ConsentedAnalytics`: it starts only when `FirebaseConfig` has keys for the platform and the player answered yes, and it never reads the advertising identifier. `ReleaseFlags.ads` and `ReleaseFlags.realMoney` are true. The shell shows the euro catalog when the store returns prices, plus interstitials and rewarded-ad buttons. Coin cosmetics stay.

## Dependencies

Direct:

- Flutter SDK — application framework
- `material_ui` — Material widgets required by the Flutter 3.50 template
- `flame` — `GameWidget` hosts `ReefyPlayfield`
- `path_provider` — documents directory for the save file
- `audioplayers` — playback of `assets/audio`. Tests substitute a silent output
- `flutter_test` (SDK) — unit and widget tests
- `flutter_lints` (dev) — the rule set `flutter analyze` includes

Not added: `google_mobile_ads`, `in_app_purchase`, Firebase, Hive, sqflite, shared preferences, wakelock, google fonts.

## Tests

- Product name, tagline, save version, company, and the application id.
- Reference height is greater than reference width, and the constants are 1080 and 1920. Target frame rate is 60.
- Route names are `/` (bootstrap), `/menu`, and `/play`.
- Default round config is +10 points and 3 lives, with a readable crossing time.
- A widget test pumps the main menu and expects REEFY, the tagline, and Play, then opens the round and expects Score, Lives, and Menu.
- Correct classification adds 10 and does not change lives.
- Wrong classification adds 0 and spends one life.
- A third mistake ends the round.
- Only the lead object is classified.
- An object that exits the belt unresolved spends a life.
- A second classification is ignored when there is no lead object.
- One pointer cannot classify twice before it is released.
- Containers stay inside common portrait playfield sizes.
- Combo multipliers, including a milestone added only in config.
- A difficulty step changes the family it names, and a step that names one family does not change the other. The color count stays 3.
- Pause freezes the belt. Invalid status jumps are refused.
- First launch, version migration, a corrupt file with a backup, and a corrupt file with no backup.
- Personal best, round coins, a challenge granted once, the daily date, and a cosmetic that does not change points or lives.
- Second chance and slow motion.
- Ad placement rules, rewards only after completion, catalog prices, and a disconnected store that grants nothing.
- The menu reaches challenges, shop, collection, settings, the hint, and pause.

## What this build still refuses

- `google_mobile_ads`, `in_app_purchase`, and Firebase
- A rewarded completion during normal play, and a fake ad overlay
- Subscriptions
- Special shapes, color-changing objects, and two-condition objects, beyond the unused hook names
- A `GameManager`
- Google Play upload. iOS TestFlight is `docs/ios-release.md`
