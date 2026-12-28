# Firebase Analytics setup

Rankings, leagues and Google/Apple sign-in use the same project. Their
setup is in [online-setup.md](online-setup.md).

The game ships with Firebase Analytics wired in but inactive. It starts only
when `lib/core/firebase_config.dart` has the keys for the platform **and** the
player taps "Yes, share" on the first-launch card (or turns on the switch in
Settings). Before that, nothing leaves the device.

## 1. Create the project (about 10 minutes)

1. Go to <https://console.firebase.google.com> and click **Create a project**.
   Name it `Reefy`. When it asks about Google Analytics, keep it **on** and
   pick or create an Analytics account. Choose your country for data sharing.
2. In the project, click **Add app → iOS**. Bundle ID: `com.reefyapp.game`.
   Download `GoogleService-Info.plist`. Skip the SDK and code steps.
3. Click **Add app → Android**. Package name: `com.reefyapp.game`.
   Download `google-services.json`. Skip the SDK and code steps.
4. Optional but recommended: **Project settings → Integrations → Google
   Analytics → Data retention**: 2 months, and turn off Google signals.

## 2. Add the keys

Copy these values into `lib/core/firebase_config.dart`:

| Field | iOS (`GoogleService-Info.plist`) | Android (`google-services.json`) |
| --- | --- | --- |
| `apiKey` | `API_KEY` | `client[0].api_key[0].current_key` |
| `appId` | `GOOGLE_APP_ID` | `client[0].client_info.mobilesdk_app_id` |
| `messagingSenderId` | `GCM_SENDER_ID` | `project_info.project_number` |
| `projectId` | `PROJECT_ID` | `project_info.project_id` |

These keys identify the app. They are not secrets, so they can live in the
repository. The native config files themselves are not needed.

## 3. Before the build ships

- App Store Connect → **App Privacy**: declare **Usage Data → Product
  Interaction** and **Identifiers → Device ID**, both *not linked to the user*,
  *not used for tracking*, purpose *Analytics*.
- Google Play → **Data safety**: the same, collected, optional, not shared.
- Publish the updated `docs/privacy/index.html`.

## What is sent

`game_started`, `game_finished` (score, duration,
difficulty step, mistakes, mode, level), `combo_reached`,
`challenge_completed`, `mission_claimed`, `reward_claimed`, `level_up`,
`tutorial_completed`, `booster_bought`, `cosmetic_bought`,
`analytics_allowed`, plus Firebase's automatic `first_open` and
`session_start`. No name, email, or advertising identifier. The iOS build links
`FirebaseAnalyticsCore` (`FIREBASE_ANALYTICS_WITHOUT_ADID=true` in the
Fastfile). AdMob still uses the advertising id for ads, after consent.

## Android native file

`android/app/google-services.json` is not in the repository. After the
Firebase apps exist, paste the keys into `lib/core/firebase_config.dart`.
The game calls `Firebase.initializeApp` with those options, so a release
build does not need the native file.

The Google services Gradle plugin is applied only when
`android/app/google-services.json` is present. To use that file in CI, set
`GOOGLE_SERVICES_JSON` to the base64 of the file downloaded from Firebase
(Add app → Android, package `com.reefyapp.game`). Do not invent the JSON.
The Play workflow writes it before the build when the secret exists.
