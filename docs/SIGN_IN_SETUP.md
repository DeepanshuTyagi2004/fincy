# Sign-in setup (owner-provided config)

The app builds and runs without any of this. A sign-in method whose config is
missing shows "not available on this build" instead of crashing (on iPhone,
check this with a build that has no `GoogleService-Info.plist` before relying
on it: a native Firebase start without the plist may abort).

Do not commit `google-services.json` or `GoogleService-Info.plist`; both are
in `.gitignore`. Keep them in your secret store and copy them in per build.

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
2. Replace `REPLACE_WITH_TRUECALLER_CLIENT_ID` in `AndroidManifest.xml`.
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
