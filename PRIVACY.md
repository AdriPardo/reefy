# Privacy Policy — REEFY

Last updated: 28 December 2026.

REEFY (bundle id `com.reefyapp.game`) can be played offline. Rankings, leagues, optional Google or Apple sign-in, ads, analytics and notifications use the network when you choose them. The public policy is `docs/privacy/index.html`, meant to be hosted at `https://reefy-app.pages.dev/privacy/`.

## Data we collect

The game does not send gameplay, device identifiers or contact details until you opt in.

- **Rankings and leagues (optional).** Joining creates an anonymous Firebase account and sends a user id, a public player name, and each round's stats (score, length, fish eaten, combos, mistakes, jellyfish dodged). Other players see the public name next to the score.
- **Google or Apple sign-in (optional).** Firebase Auth stores the account email (Apple may hide it) and the name the provider sends. The email is not shown to other players. A cloud copy of progress is kept so it survives a new phone.
- **Anonymous stats (optional).** If you say yes, Google Analytics for Firebase receives usage events. Name, email and the advertising identifier are not sent.
- **Ads.** Google AdMob may receive IP address, device model, language, a device or advertising identifier, and ad interactions, after the consent flow (UMP, then ATT on iPhone).
- **Notifications (optional).** Local reminders stay on the phone. If you allow them, Firebase Cloud Messaging creates an install identifier; league players also store that identifier and language on the account.

You can leave the leagues, turn analytics or notifications off, and delete the online account in Settings → Account, or from `https://reefy-app.pages.dev/delete-account/`.

## Data stored on your device

The game writes a save file on your device so it can remember coins, scores, challenges, cosmetic choices, and sound settings. That file stays on the device unless you sign in and a cloud copy is uploaded. Deleting the app deletes the local file.

## Ads

REEFY shows Google AdMob ads: rewarded videos you choose to watch (one more life, double coins) and an occasional full-screen ad between rounds. In the EEA, UK and Switzerland the game asks for consent with Google's form first (change it in Settings → Ad privacy). On iPhone the game asks for tracking permission; if you decline, Apple's advertising identifier is not used.

Until the real AdMob units are in the project, a store build shows no ads. Debug builds use Google's test units.

## Network

You can play with no network connection. Then no ads are shown, and rounds played offline do not count for the rankings.

## Notifications

The game asks whether you want reminders (streak, league close, new missions, league result). If you say no, nothing is sent. If you say yes, reminders are scheduled on the phone, and Firebase Cloud Messaging creates an install identifier. If you play in the leagues, that identifier and your language are stored on your account for the weekly result. Turning notifications off in the game removes the identifier. You can also turn them off in the phone's settings.

## In-app purchases

You can buy coins, bundles and "Remove ads". The App Store or Google Play handles the payment; we never see your card, name or email. The store tells the game only which product you bought and a transaction id, kept in your save so a purchase is never granted twice. If you allowed anonymous stats, the product you bought is sent too.

## Children

The game is not directed at children under 13 and does not knowingly collect data from them.

## Changes

This policy is updated before any version that changes what data is shared ships.

## Contact

Use the support link on the App Store or Google Play product page, or `https://reefy-app.pages.dev/support/`.
