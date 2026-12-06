# Sign-in setup (owner-provided config)

The app builds and runs without any of this. A sign-in method whose config is
missing shows "not available on this build" instead of crashing.

## Firebase (phone OTP, Google, Apple)

1. Create a Firebase project; enable Phone, Google and Apple sign-in.
2. Android: add the app (`com.fincy.fincy`) with its SHA-1 and SHA-256, download
   `google-services.json` to `mobile/android/app/`. The Gradle plugin applies
   itself once the file exists. Never commit the file if it holds restricted keys.
3. iOS: download `GoogleService-Info.plist` into `mobile/ios/Runner/` and add it
   to the Runner target. Add its `REVERSED_CLIENT_ID` as a URL scheme in
   `Info.plist` (Google sign-in). Add the "Sign in with Apple" capability.
4. Backend: set the Firebase project id the backend verifies ID tokens against.
5. Check Firebase's OTP limits match `SECURITY.md` section 6 (6 digits, 5 attempts).

## Truecaller (Android one-tap)

1. Register at the Truecaller SDK console, create an OAuth client for the app's
   package and signing certificate.
2. Replace `REPLACE_WITH_TRUECALLER_CLIENT_ID` in `AndroidManifest.xml`.
3. Backend: set the same client id for the code exchange.

## Notifications on iPhone

`permission_handler` needs `PERMISSION_NOTIFICATIONS=1` in the iOS build
settings (Podfile `GCC_PREPROCESSOR_DEFINITIONS`) once CocoaPods is used.
