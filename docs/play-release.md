# Google Play

The Android application id is `com.reefyapp.game`, the same as the iOS bundle id. Release builds are signed with an upload key that is not in the repository. The Play workflow uploads only to the **internal** track. It never promotes to production.

## Secrets

| Secret | What it is |
|---|---|
| `ANDROID_UPLOAD_KEYSTORE` | Base64 of the upload `.jks`, one line. |
| `ANDROID_KEYSTORE_PASSWORD` | Password of that keystore. |
| `ANDROID_KEY_ALIAS` | Key alias. The bootstrap uses `upload`. |
| `ANDROID_KEY_PASSWORD` | Password of that key. |
| `PLAY_SERVICE_ACCOUNT_JSON` | Play Console service-account JSON. Optional. When it is missing, the workflow keeps the `.aab` as an artifact and does not call Play. |
| `GOOGLE_SERVICES_JSON` | Optional base64 of `google-services.json`. The Dart Firebase options in `lib/core/firebase_config.dart` already name the Android app in project `reefy-app`. The native file is only applied when it is present. |
| `ANDROID_BOOTSTRAP_PASSWORD` | Only for the keystore bootstrap, when `SECRETS_ADMIN_TOKEN` is not set. A password you invent. It decrypts the artifact. |
| `SECRETS_ADMIN_TOKEN` | Optional token that can write Actions secrets. When it is set, the bootstrap writes the four `ANDROID_*` secrets and uploads nothing. |

A local release build without `android/key.properties` or those variables is signed with the debug key, so `flutter run --release` still works. Play will refuse that bundle.

`android/key.properties`, if you use one, looks like this. Paths are relative to the `android/` directory.

```properties
storeFile=upload.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

## Upload key, once

The usual path is to create the key on your own machine and store it with `gh`. The bootstrap workflow remains if you would rather not run `keytool` locally.

```bash
read -s ANDROID_KEYSTORE_PASSWORD
echo
read -s ANDROID_KEY_PASSWORD
echo
export ANDROID_KEYSTORE_PASSWORD ANDROID_KEY_PASSWORD
keytool -genkeypair -keystore upload.jks -storetype JKS \
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload \
  -dname "CN=REEFY, OU=Reefy, O=Reefy, C=US" \
  -storepass "$ANDROID_KEYSTORE_PASSWORD" -keypass "$ANDROID_KEY_PASSWORD"
base64 -w0 upload.jks | gh secret set ANDROID_UPLOAD_KEYSTORE --repo AdriPardo/reefy
printf '%s' "$ANDROID_KEYSTORE_PASSWORD" | gh secret set ANDROID_KEYSTORE_PASSWORD --repo AdriPardo/reefy
printf '%s' "$ANDROID_KEY_PASSWORD" | gh secret set ANDROID_KEY_PASSWORD --repo AdriPardo/reefy
printf '%s' upload | gh secret set ANDROID_KEY_ALIAS --repo AdriPardo/reefy
shred -u upload.jks 2>/dev/null || rm -f upload.jks
unset ANDROID_KEYSTORE_PASSWORD ANDROID_KEY_PASSWORD
```

`base64 -w0` is GNU base64. On macOS, use `base64 < upload.jks | tr -d '\n'` instead of `base64 -w0 upload.jks`.

The alias is `upload`. Do not print the passwords or the keystore. `gh secret set` reads the value from stdin.

### Bootstrap, if you do not generate the key yourself

1. Create `ANDROID_BOOTSTRAP_PASSWORD` (a password you keep) **or** `SECRETS_ADMIN_TOKEN` (a token that can write repository secrets).
2. Actions → **Android keystore bootstrap** → **Run workflow**. Once. If `ANDROID_UPLOAD_KEYSTORE` already exists, the job refuses to make another key.
3. When a token was set, the four signing secrets exist and there is no artifact. Stop here.
4. Otherwise download `upload-keystore-encrypted` (`upload-keystore.tar.enc`, kept for one day) and decrypt it. The password is read from the environment:

```bash
read -s ANDROID_BOOTSTRAP_PASSWORD
export ANDROID_BOOTSTRAP_PASSWORD
openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 \
  -in upload-keystore.tar.enc -out upload-keystore.tar \
  -pass env:ANDROID_BOOTSTRAP_PASSWORD
mkdir upload-keystore && tar -C upload-keystore -xf upload-keystore.tar
set -a
source upload-keystore/secrets.env
set +a
base64 -w0 upload-keystore/upload.jks | gh secret set ANDROID_UPLOAD_KEYSTORE --repo AdriPardo/reefy
printf '%s' "$ANDROID_KEYSTORE_PASSWORD" | gh secret set ANDROID_KEYSTORE_PASSWORD --repo AdriPardo/reefy
printf '%s' "$ANDROID_KEY_PASSWORD" | gh secret set ANDROID_KEY_PASSWORD --repo AdriPardo/reefy
printf '%s' "$ANDROID_KEY_ALIAS" | gh secret set ANDROID_KEY_ALIAS --repo AdriPardo/reefy
shred -u upload-keystore/upload.jks upload-keystore/secrets.env 2>/dev/null || rm -f upload-keystore/upload.jks upload-keystore/secrets.env
rm -rf upload-keystore upload-keystore.tar upload-keystore.tar.enc
unset ANDROID_BOOTSTRAP_PASSWORD ANDROID_KEYSTORE_PASSWORD ANDROID_KEY_PASSWORD ANDROID_KEY_ALIAS
```

5. Delete the artifact.

## Play Console, once

Create the app with package name `com.reefyapp.game` if it does not exist yet. The first Play API upload fails until the app exists; download the `reefy-release-aab` artifact and upload it by hand in that case.

Paste the privacy policy URL. Supply does not send it:

`https://reefy-app.pages.dev/privacy/`

## Listing text

Spanish and English titles, short descriptions, and full descriptions live in `android/fastlane/metadata/android/`. The iOS screenshots are 1320×2868, which is about 2.17:1. Play phone screenshots must be at most 2:1, so they are not reused.

Play screenshots (phone 1080×1920, 7-inch 1200×1920 and 10-inch 1600×2560, portrait, six per locale), the 512 icon and the 1024×500 feature graphic live in `android/fastlane/metadata/android/<locale>/images/`. Regenerate the screenshots with `STORE_SCREENSHOTS=1 STORE_SCREENSHOTS_SET=play flutter test test/store_screenshots_test.dart` and the graphics with `python3 tool/make_play_graphics.py`. The `internal` lane uploads them with the listing.

## Version code

`flutter build appbundle --build-number` sets the version code. `ANDROID_BUILD_NUMBER` overrides it. The Play workflow sets that variable in the shell to `GITHUB_RUN_NUMBER + 1000`. GitHub expressions cannot do the addition.
