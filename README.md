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

## Build and test

Flutter 3.50.1 (Dart 3.14), Flame 1.38.2.

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

CI (`.github/workflows/ci.yml`) runs analyze and tests on every pull request
and push to `master`, and attaches an installable test APK (`reefy-test-apk`)
to the run. The Google Play and TestFlight workflows start on their own once
the store secrets exist (see `docs/reefy-launch-setup.md`).

Release builds show no ads until the real AdMob units are in
`lib/core/ad_config.dart`; debug builds use Google's test units. Online
features stay off until `lib/core/firebase_config.dart` has keys.

## Store assets

- Screenshots: `STORE_SCREENSHOTS=1 flutter test test/store_screenshots_test.dart`
  writes the App Store sets (`fastlane/screenshots`) and the Play phone,
  7" and 10" sets (`android/fastlane/metadata/android/<locale>/images`).
- Play icon and feature graphic: `python3 tool/make_play_graphics.py`.
- App icon: `assets/branding/app_icon.png`, then `dart run flutter_launcher_icons`.
- Web pages for the listings (privacy, support, account deletion): `docs/`.

## Layout

```text
lib/core          product constants, ad and Firebase config
lib/rules         dive rules: eating, growth, hunger, difficulty (no Flutter)
lib/progression   save, coins, missions, achievements, cosmetics, leagues
lib/services      ads, purchases, analytics, notifications, audio
lib/online        rankings, leagues and accounts (Firebase)
lib/shell         splash, menu, HUD, panels and meta screens
lib/game          Flame playfield: reef, fish, player, effects
backend           Firebase functions and rules
docs              store pages and release guides
```
