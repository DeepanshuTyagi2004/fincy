# Sign-in setup (owner-provided config)

The app builds and runs without any of this. A sign-in method whose config is
missing shows "not available on this build" instead of crashing (on iPhone,
check this with a build that has no `GoogleService-Info.plist` before relying
on it: a native Firebase start without the plist may abort).

Do not commit `google-services.json` or `GoogleService-Info.plist` as files;
both are in `.gitignore`. Store them encrypted in `mobile/.env` (dev) or
`mobile/.env.production` as base64 (DECISIONS #79); `mobile/tool/with_env.sh`
writes the files before each build:

```sh
cd mobile
npx dotenvx set GOOGLE_SERVICES_JSON_B64 "$(base64 < google-services.json | tr -d '\n')" -f .env
npx dotenvx set GOOGLE_SERVICE_INFO_PLIST_B64 "$(base64 < GoogleService-Info.plist | tr -d '\n')" -f .env
tool/with_env.sh dev run          # or: production build appbundle
```

Backend keys go the same way: `cd backend && npx dotenvx set FIREBASE_PROJECT_ID
my-project -f .env.production` (also `TRUECALLER_CLIENT_ID`, `GOOGLE_PLAY_*`,
`APPLE_*`, `GOOGLE_RTDN_*`, and `FIREBASE_SERVICE_ACCOUNT_JSON` for Firebase
user deletion). Production also needs real `DATABASE_URL`, `TRUST_PROXY_HOPS`,
`JWT_*`, `ENTITLEMENT_*`, `REGISTRY_*` (generate keys as in `.env.example`).
Never commit `.env.keys`; deployments get `DOTENV_PRIVATE_KEY_PRODUCTION`.
The dev env uses `http://10.0.2.2:3000` (Android emulator); for the iOS
simulator set `FINCY_API_URL` to `http://localhost:3000`.

## Firebase (phone OTP, Google, Apple)

1. Create a Firebase project; enable Phone, Google and Apple sign-in.
2. Android: add the app (`com.fincy.fincy`) with its debug and release SHA-1 and
   SHA-256, and download `google-services.json` to `mobile/android/app/`. The
   Gradle plugin applies itself once the file exists. Phone auth needs Play
   Integrity (link the Play app and enable the API) or reCAPTCHA as the app
   check; without it verification fails on release builds.
3. iOS: download `GoogleService-Info.plist` into `mobile/ios/Runner/` and add it
   to the Runner target. In `Info.plist` add its `REVERSED_CLIENT_ID` as a URL
   scheme and `GIDClientID` (Google sign-in). Add the "Sign in with Apple"
   capability and the push (APNs) key for phone auth.
4. Backend: set the Firebase project id the backend verifies ID tokens against.
5. Check Firebase's OTP limits match `SECURITY.md` section 6 (6 digits, 5 attempts).

## Truecaller (Android one-tap)

1. Register at the Truecaller SDK console and create an OAuth client for the
   package and the signing certificate.
2. Put the client id in `AndroidManifest.xml` (`com.truecaller.android.sdk.ClientId`; set 2026-12-07 for the debug app).
3. Backend: set the same client id for the code exchange.
4. Before release: complete the privacy-policy and Play compliance steps in
   `GOOGLE_PLAY_COMPLIANCE.md` section 3.1 (`DECISIONS.md` #64).
5. The SDK README asks for a transparent `getBackgroundMode()` in `MainActivity`;
   it is not applied. Check the consent sheet on a device.

## Notifications on iPhone

`permission_handler` needs `PERMISSION_NOTIFICATIONS=1` in the iOS build
settings. The iOS plugins here use CocoaPods and there is no `ios/Podfile` yet,
so run `flutter build ios` once to create it, then add to its `post_install`:
`config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'] ||= ['$(inherited)',
'PERMISSION_NOTIFICATIONS=1']`. Without it the prompt never shows.
