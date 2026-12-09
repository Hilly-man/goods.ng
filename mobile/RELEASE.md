# Releasing the Goods.ng app

## Server addresses

Release builds use the live servers by default (`lib/src/config.dart`):

- API: `https://api.goods.ng/api/v1`
- Website: `https://goods.ng`

Debug builds use your computer (`127.0.0.1`, or `10.0.2.2` from the Android emulator).
Override either with `--dart-define=API_BASE_URL=…` / `--dart-define=WEB_BASE_URL=…`
(for example to test a release build against staging).

## Android: upload key (one-time)

Google Play needs every release signed with *your* upload key. Create it once and keep it safe —
if you lose it you must ask Google to reset it.

```bash
keytool -genkey -v -keystore ~/goodsng-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Then create `mobile/android/key.properties` (it is git-ignored, never commit it):

```properties
storePassword=<the keystore password you chose>
keyPassword=<the key password you chose>
keyAlias=upload
storeFile=/Users/<you>/goodsng-upload.jks
```

Back up the `.jks` file and both passwords somewhere safe (e.g. a password manager).
Without `key.properties`, release builds fall back to the debug key and Gradle prints a warning;
the Play Store rejects those builds.

Plain `http://` is allowed only in debug/profile builds; release builds are HTTPS-only.

## iOS

- Bundle ID: `ng.goods.goodsNgMobile`. Set your Apple Developer team in Xcode
  (Runner → Signing & Capabilities) before archiving.
- `ios/Runner/PrivacyInfo.xcprivacy` declares the data the app collects. Keep it in step with the
  App Store Connect "App Privacy" answers and the Privacy Policy.

## Build

```bash
flutter build appbundle --release   # Android → build/app/outputs/bundle/release/app-release.aab
flutter build ipa --release         # iOS → build/ios/ipa (upload with Transporter or Xcode)
```

Bump `version:` in `pubspec.yaml` (e.g. `1.0.1+2`) for every store upload; the number after `+`
must always increase.

## Store checklist

- Apple Developer Program and Google Play Console accounts.
- Store listing: name, short and full description, screenshots (phone sizes), app icon, category
  (Shopping), support URL, privacy policy URL (`https://goods.ng/privacy`).
- Privacy answers matching `PrivacyInfo.xcprivacy` (Google Play "Data safety" form too).
- Account deletion: in the app under Profile → Your data & account; also give Google Play the web
  URL `https://goods.ng/account#your-data`.
- A demo buyer and seller account for the reviewers.
- Test on real phones: sign-up, phone OTP, listing with camera photos, checkout, chat, verification.

## Sign in with Google

See "Sign in with Google" in `docs/DEPLOYMENT.md`. In short: create iOS and Android OAuth clients in Google Cloud
(Android needs the SHA-1 of `upload-keystore.jks`: `keytool -list -v -keystore ~/upload-keystore.jks`), set
`GOOGLE_REVERSED_CLIENT_ID` in `ios/Flutter/GoogleSignIn.xcconfig`, and build with
`--dart-define=GOOGLE_IOS_CLIENT_ID=...`. Against a development server with no Google keys, the button shows a
labelled TEST screen instead.
