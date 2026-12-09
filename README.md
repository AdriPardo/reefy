# REEFY

Eat. Grow. Dodge. One more dive.

REEFY is a portrait endless game for iOS and Android, built with Flutter and
Flame. Drag to guide your fish through the reef. Eat fish smaller than you to
grow, dodge the bigger ones, and keep your belly full. The sea speeds up with
no ceiling, and new things (pearl fish, species, shoals, jellyfish, golden
fish, pufferfish, currents) arrive one at a time. Combos lead to frenzy, where
you can eat anything for a few seconds.

It shares its shell with its sibling game Tangle: levels, daily rewards and
streak, missions, achievements and titles, the coin shop, weekly leagues and
rankings, AdMob ads, in-app purchases, push reminders and the animated splash
with the permission flow.

What is still needed before release (Firebase, AdMob, store apps and repo
secrets): `docs/reefy-launch-setup.md`.

The rules live in `lib/rules` (`round.dart`, `round_config.dart`,
`difficulty.dart`); drawing in `lib/game` (`reefy_playfield.dart`,
`fish_art.dart`).

## Engine change

Phase 0 was first built as a Unity 6.3 LTS project (6000.3.28f1) and merged to `master` in pull request 1. That tree has been replaced. The project is now a Flutter application with the Flame package. Unity folders, the Unity package manifest, and Unity metadata are gone. Do not add them back.

## Status

Phases 0 through 4 are in this build. Phase 5 is policy and seams only: no ad SDK, no purchase SDK, no Firebase. iOS TestFlight uploads run from GitHub Actions. Device QA, screenshots, the store listing, and Google Play are still manual. See `docs/ios-release.md`.

Done:

- Flutter app at the repository root, portrait locked
- Bootstrap, main menu, gameplay, pause, game over / results, challenges, shop, collection, and settings
- Conveyor, three color containers, lead-object taps, score, lives, and game over
- Combos (5 → x2, 10 → x3, 20 → x4, more milestones are config), a difficulty schedule, personal best, and pause
- Versioned local JSON save, coins, about 30 challenges, daily rewards, cosmetics, and two boosters
- Original short tones, separate music and effect volumes, and a one-line first-run hint
- Analytics interface, ad-placement policy, and a store catalog. Nothing calls a vendor SDK
- Ads and the real-money shop are on (`ReleaseFlags.ads` and `ReleaseFlags.realMoney`). Paid products appear only after the App Store or Google Play returns a price. The coin shop stays

Not in this build, on purpose:

- `google_mobile_ads`, `in_app_purchase`, and Firebase
- A rewarded placement that completes during normal play
- Subscriptions, accounts, and a backend

## Install Flutter

Use a current stable Flutter SDK. This foundation was built with **Flutter 3.50.1** (Dart 3.14.0, stable channel). The `pubspec.yaml` SDK constraint is `^3.14.0`.

1. Install Flutter for your OS from [https://docs.flutter.dev/get-started/install](https://docs.flutter.dev/get-started/install). Do not commit the SDK into this repository.
2. Confirm the toolchain:

```bash
flutter --version
flutter doctor
```

3. From the repository root:

```bash
flutter pub get
```

Flame resolves from pub. The lockfile pins Flame **1.38.2**. `material_ui` is the Material library the Flutter 3.50 template uses. `package:flutter/material.dart` is deprecated in that SDK. `flutter_lints` is a dev dependency so `flutter analyze` has a rule set. `path_provider` locates the save file. `audioplayers` plays the original tones in `assets/audio`. `flutter_launcher_icons` is a dev dependency that writes the iOS and Android icons from `assets/branding/app_icon.png`. There is no ads, IAP, or Firebase package.

## Run

Connect a phone or start an emulator, then:

```bash
flutter run
```

The app is portrait only. The iOS target is iPhone and iPad (portrait, full screen). Android `applicationId` and the iOS bundle id are `com.reefyapp.game`. The company name is Reefy. The version is `1.0.5` (`1.0.5+1` in `pubspec.yaml`).

Desktop, web, and a checked-in Flutter SDK are out of scope. Generate those platforms later only if a decision says so.

## Test

```bash
flutter analyze
flutter test
```

Both must pass before a change is treated as done. The environment that landed this foundation ran both clean on Flutter 3.50.1, and also built `flutter build apk --debug` with Android SDK 36. The APK is not committed.

## Manual test

The round is offline. Use a tall phone or a portrait emulator. The layout uses the available width and height. It is not a fixed 1080 by 1920 canvas. Rotate the device: the app stays portrait.

1. `flutter run`. The menu shows REEFY, the tagline, coins, and an optional daily reward. **Play** is never blocked by the reward.
2. Tap **Claim** if it is there. Coins increase. Claiming again the same day does nothing. **Play** is still there.
3. Open **Play**. A one-line hint sits under the HUD until **Got it**.
4. Objects move down the belt. Tap the container that matches the front object. The score increases by 10, then by 10 times the combo multiplier after 5, 10, and 20 correct sorts in a row. The combo appears on the HUD once it is greater than 1. The next tap is not delayed.
5. Tap a wrong container, or let an object leave the belt. A life disappears and the combo returns to 0.
6. Keep playing. Belt speed and the gap between objects change on the schedule in `RoundConfig`, one family at a time. The three colors stay.
7. Tap **Pause**. The belt freezes. **Resume** continues it. **Menu** on the pause panel returns to the menu.
8. After three mistakes, game over shows the score, the best score, and the coins earned. **Play again** starts a new round. **Menu** returns to the menu. Leave the app and come back: the best score and the coins are still there.
9. Open **Challenges**. Finish a round that meets one (for example a combo of 5). The entry shows **Done** and the coins include its reward once.
10. Open **Shop** and buy a cosmetic you can afford (Dots is 15 coins, or claim the daily first). Open **Collection**, select it, then **Play**. The belt or the objects draw the new look. The score and the lives follow the same rules.
11. Open **Settings**. Move **Music** and **Effects** independently. Leave and return: both levels are still set. Settings does not mention ads.

**Slow** spends the starting slow-motion charge and eases the belt for a few seconds. **Second chance** appears after a lost life and restores one life, once per round. The shop lists coin prices only. It does not show euro prices or a store-connection notice. No ad is shown.

## Layout

```text
lib/core          product constants and route names (no Flame, no Flutter)
lib/rules         score, lives, combos, difficulty, classification (no Flutter)
lib/progression   versioned save, coins, challenges, daily rewards, cosmetics, boosters
lib/services      analytics, ad policy, store catalog, audio (no vendor SDK)
lib/shell         bootstrap, menu, HUD, pause, results, meta screens
lib/game          Flame playfield: belt, objects, containers, tap forwarding
assets/audio      original generated tones
assets/branding   source app icon; `dart run flutter_launcher_icons` writes the platform sets
test              rules, save, services, menu, layout, playfield input
android           applicationId com.reefyapp.game, portrait
ios               bundle id com.reefyapp.game, iPhone and iPad, portrait
Documentation
docs              TestFlight, the store listing, privacy and support pages
fastlane          App Store metadata and screenshots
.github           TestFlight upload and metadata upload
```

Read `Documentation/ARCHITECTURE.md` before adding systems. Read `Documentation/GDD.md` for the product rules and `Documentation/ROADMAP.md` for what is still manual.

## Still manual

Device QA, screenshots, the store listing, and Google Play testing. iOS builds upload themselves to TestFlight; the secrets and the trigger are in `docs/ios-release.md`. Do not add an ad or purchase SDK until a store account is ready to configure it. `adsRemoved` in the save is a local flag. The store has to restore it later.
