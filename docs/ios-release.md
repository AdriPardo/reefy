# iOS TestFlight

GitHub Actions archives REEFY and uploads it to TestFlight. Release signing is manual. CI imports one Apple Distribution certificate from secrets and downloads or creates the App Store profile with the App Store Connect API key. It does not create Apple Development certificates.

The workflow is `.github/workflows/ios-testflight.yml`. It runs on `macos-latest` with Flutter **3.50.1**, on every push to `master` and when someone starts it by hand.

| Constant | Value |
|---|---|
| Bundle id | `com.reefyapp.game` |
| Team ID | `2Q5F3SY9XM` |
| App Store Connect app Apple ID | pending — create the app, then set `APP_STORE_APP_ID` if you want Fastlane to use the numeric id |
| Signing | Manual on CI. One Apple Distribution certificate plus the App Store profile `REEFY App Store`. The Xcode project stays Automatic for a local Mac |

The marketing version stays the version in `pubspec.yaml` (`1.0.0`). The build number is the greater of the latest TestFlight build plus one and the GitHub Actions run number, so a re-run cannot reuse a build that is already on TestFlight.

## Secrets

Create an API key, then add three repository secrets (Settings → Secrets and variables → Actions). Do not commit the `.p8`.

| Secret | Format |
|---|---|
| `APP_STORE_CONNECT_KEY_ID` | The key id, about 10 letters and digits. Example shape: `AB12CD34EF`. |
| `APP_STORE_CONNECT_ISSUER_ID` | The issuer UUID shown at the top of the Integrations → App Store Connect API page. |
| `APP_STORE_CONNECT_API_KEY` | The `.p8` file contents **or** the base64 of that file. Both are accepted. |

PEM form, including the begin and end lines. Real line breaks are fine. A single line with the two characters `\` and `n` between lines is also fine:

```text
-----BEGIN PRIVATE KEY-----
MIGT...
-----END PRIVATE KEY-----
```

Base64 form is the standard encoding of that same file, one line, with no `data:` prefix and no surrounding quotes. The workflow rejects anything that is not a PEM after those two readings.

The key role must be **Admin**. Creating the one distribution certificate and the App Store profile needs Admin. Only an Account Holder or an Admin can create the key. Download the `.p8` once; Apple does not offer it again.

Two more secrets, created once. Do not commit either value.

| Secret | Format |
|---|---|
| `IOS_DISTRIBUTION_P12_PASSWORD` | A long password you invent. It unlocks the `.p12` and the encrypted artifact. |
| `IOS_DISTRIBUTION_P12` | Base64 of that `.p12`, one line, no `data:` prefix. The bootstrap section below produces the file. |

## Before the first green run

1. In App Store Connect, create the app with bundle id `com.reefyapp.game` if it does not exist yet.
2. In Certificates, Identifiers & Profiles, the explicit App ID `com.reefyapp.game` must exist for team `2Q5F3SY9XM`. The first archive creates the distribution profile if the identifier is already there.
3. App Store Connect → Business → Agreements, Tax, and Banking: the Paid Applications agreement is active. TestFlight refuses uploads without it, including for a free app.
4. Accept any pending Apple Developer Program license on the account. A pending license makes `xcodebuild` stop.
5. Add the three API secrets, then follow **Distribution certificate** once. Until the `.p12` secrets exist, TestFlight stops before the archive.

## Distribution certificate

Run this once. A second run is refused when `IOS_DISTRIBUTION_P12` is already set, so the account does not collect extra distribution certificates.

1. Create the secret `IOS_DISTRIBUTION_P12_PASSWORD` with a long password you keep. Do not put that password in an issue, a pull request, or a shell command that is saved in history.
2. Actions → **iOS signing bootstrap** → **Run workflow**. It uses the API key to create one Apple Distribution certificate. The log does not print the key or the password.
3. Download the artifact `distribution-p12-encrypted`. It is `distribution.p12.enc`, kept for one day. The file is useless without the password.
4. On your Mac, decrypt it and store the certificate as a secret. The password is read from the environment, not from the command arguments:

```bash
read -s IOS_DISTRIBUTION_P12_PASSWORD
export IOS_DISTRIBUTION_P12_PASSWORD
openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 \
  -in distribution.p12.enc -out distribution.p12 \
  -pass env:IOS_DISTRIBUTION_P12_PASSWORD
base64 -i distribution.p12 | gh secret set IOS_DISTRIBUTION_P12 --repo AdriPardo/reefy
rm -P distribution.p12 distribution.p12.enc
unset IOS_DISTRIBUTION_P12_PASSWORD
```

5. Delete the artifact in the Actions run.
6. Run **iOS TestFlight** again.

Each later archive imports that same certificate into a temporary keychain and asks Apple only for the App Store profile named `REEFY App Store`. `fastlane match` is not used: it would need a second private git repository and a token that can push to it. The profile does not have to be stored. Only the distribution private key does, and Apple will not issue that key again.

The Xcode project on a local Mac stays on automatic signing. CI switches the Release configuration to manual after `flutter build ios --config-only`, and that change is not committed.

`ITSAppUsesNonExemptEncryption` is already `false` in `ios/Runner/Info.plist`. The upload sends the same answer, so the export-compliance question does not wait for a manual reply.

## Trigger

- Push to `master`.
- Actions → **iOS TestFlight** → **Run workflow**.

A run that is already archiving is left alone. A second run waits, then picks a higher build number.

The upload uses `skip_waiting_for_build_processing`, so the job finishes when Apple has the IPA. Processing on Apple's side takes longer. The build shows up in TestFlight after that, often within half an hour.

## Install a build

Internal testing does not need a separate beta review.

1. Wait for the processing email, or open the app in App Store Connect → TestFlight.
2. The **App Store Connect Users** group receives every internal build. The Account Holder can install it with the TestFlight app on an iPhone signed in with that Apple ID.
3. To add another person: Users and Access → invite them with any role (Developer, Marketing, Customer Support, App Manager, or Admin). After they accept, they are internal testers and can install the build. They do not need a certificate or Xcode.

External testers and a public link need Beta App Review. This workflow does not submit the build for that review.

## Store listing

The listing lives in `fastlane/metadata` (Spanish `es-ES` is the copy to treat as primary, plus `en-US`). It does not submit the app for review.

| Item | Value |
|---|---|
| Name | REEFY: Come, crece, esquiva / REEFY: Eat, Grow, Dodge |
| Subtitle | `Nada, come peces y crece` / `Swim, eat small fish, grow big` |
| Category | Games (`GAMES`), subcategories Puzzle (`GAMES_PUZZLE`) and Casual (`GAMES_CASUAL`) |
| Age rating | `fastlane/metadata/rating.json` answers none to every content question, which is 4+ |
| Copyright | 2026 Adrián Pardo Moreno |
| Price | Free, set by hand in App Store Connect. The lane does not send a price or a country list |
| Screenshots | `fastlane/screenshots/<locale>/`, 6.9-inch iPhone 1320×2868 (`iphone69_*`) and 13-inch iPad 2064×2752 (`ipad13_*`) |

The store name is "REEFY: Eat, Grow, Dodge" (en-US) and "REEFY: Come, crece, esquiva" (es-ES), in `name.txt` and in `STORE_NAMES` in `ios/fastlane/Fastfile`. The name on the home screen stays REEFY.

The six shots are the menu, a dive with fish to eat and dodge, the splash, achievements, the coin shop, and daily plus weekly missions. None of them show an ad or a real-money purchase. The es-ES set uses the Spanish UI and the en-US set the English UI. Apple scales the 6.9-inch set to smaller iPhones. The 13-inch iPad set is captured on a 1032×1376 screen, where `TabletFrame` scales the phone layouts up.

Privacy, support and account deletion pages are in `docs/` and are served by Cloudflare Pages once the `reefy-app` project exists (see `docs/reefy-launch-setup.md`). If that name is taken, change the host in every listing file.

- Privacy: `https://reefy-app.pages.dev/privacy/`
- Support: `https://reefy-app.pages.dev/support/`
- Account deletion: `https://reefy-app.pages.dev/delete-account/`

The metadata lane does not upload the review contact or notes. Fill the contact in App Store Connect and paste these notes:

```text
No demo account is required. REEFY is a portrait game that works offline. Rankings and leagues are optional; joining uses an anonymous account or Sign in with Google/Apple. The game shows AdMob ads (rewarded videos the player chooses, and occasional interstitials between dives) and sells coins, bundles and "Remove ads".

How to review: open the app, tap Play and drag anywhere to swim. Eat fish smaller than yours (no red halo) to grow, avoid bigger ones and jellyfish. If the hunger ring empties or a big fish bites you, you lose a life.

No se necesita cuenta de demostración. REEFY es un juego vertical que funciona sin conexión. Los rankings y las ligas son opcionales; para entrar se usa una cuenta anónima o Google/Apple. El juego muestra anuncios de AdMob y vende monedas, packs y «Quitar anuncios».

Para revisar: abre la app, toca Jugar y desliza para nadar. Come peces más pequeños (sin halo rojo) para crecer y esquiva los grandes y las medusas. Si el anillo de hambre se vacía o te muerde un pez grande, pierdes una vida.
```

Regenerate screenshots from the repo root:

```bash
STORE_SCREENSHOTS=1 flutter test test/store_screenshots_test.dart
```

`flutter test` without that variable does not rewrite the images.

## Upload metadata

Workflow: `.github/workflows/ios-metadata.yml`. It runs only when you start it (Actions → **iOS metadata** → **Run workflow**). It calls `fastlane metadata`, which runs deliver with `skip_binary_upload`, `submit_for_review: false`, and `automatic_release: false`. If `ios/fastlane/submit_build.txt` exists and holds a build number, the lane instead waits for that build to finish processing, selects it, and sends the version to App Review (`submit_for_review: true`, release stays manual). Delete the file after a submission so later runs do not resubmit.

Inputs:

Inputs are prefilled, so Run workflow is enough:

- `privacy_policy_url` — `https://reefy-app.pages.dev/privacy/`
- `support_url` — `https://reefy-app.pages.dev/support/`

Same three API secrets as TestFlight. The key still needs the **Admin** role.

In App Store Connect, set the primary language to Spanish (Spain) if it is not already.

## App Privacy questionnaire

`ios/Runner/PrivacyInfo.xcprivacy` lists what the app and its SDKs collect: user id, email and name (only after Google/Apple sign-in), gameplay content and product interaction (rankings, opt-in analytics), plus AdMob's own manifest. Answer App Store Connect → App Privacy to match it and `docs/privacy/index.html`. Tracking is declared only through AdMob after the ATT prompt.

## Production checklist

Already done in the project:

- Export compliance: `ITSAppUsesNonExemptEncryption` is false
- Age rating answers are all "none" except advertising, which is on because the game shows ads
- Screenshots and listing copy for es-ES and en-US
- Automatic signing for team `2Q5F3SY9XM`, bundle id `com.reefyapp.game`
- The TestFlight workflow waits until the App Store Connect secrets exist

Still yours: the steps in `docs/reefy-launch-setup.md` (App Store Connect app, IAPs, secrets, price and countries, review contact). Bump `pubspec.yaml` and `MARKETING_VERSION` in `ios/fastlane/Fastfile` together when the visible version changes.
