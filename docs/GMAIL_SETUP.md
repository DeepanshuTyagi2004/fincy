# Fincy: Gmail setup (owner steps)

Gmail linking runs on the phone: `google_sign_in` 7.x asks for the
`https://www.googleapis.com/auth/gmail.readonly` scope and the app calls the
Gmail REST API with a short-lived access token. There is no Fincy server in
this path and no client secret in the app (`DECISIONS.md` #103). The code is
built; it needs the Google Cloud project below before "Link Gmail" works.

Which bank senders and email wordings the app reads: `research/2026-12-09-bank-email-formats.md`.

Do not commit client IDs or `GoogleService-Info.plist` as files; see
`SIGN_IN_SETUP.md` for how the other Google config is supplied.

## 1. Google Cloud project

1. Open the Google Cloud console and create a project for Fincy (or reuse the
   Firebase project's Cloud project, so the Android client below sits next to
   the sign-in client).
2. **APIs and services > Library**: enable the **Gmail API**.
3. **Google Auth Platform (OAuth consent screen)**: user type External, app
   name, support email, the privacy policy link (`site/privacy.html` as
   published) and the authorised domain.
4. **Data access (scopes)**: add `.../auth/gmail.readonly`. It is a restricted
   scope.
5. **Publishing status: Testing.** While in Testing only listed test users can
   link, and Google expires each grant after 7 days (the user links again;
   the app shows "Reconnect Gmail").
6. **Audience > Test users**: add the Gmail addresses of everyone who will test
   (up to 100).

Verification of the restricted scope (brand verification and the security
assessment) is a separate, slower process that runs in parallel and is needed
before anyone outside the test list can link. It is an owner action and is not
covered here; the Limited Use statement is already in `site/privacy.html`.

## 2. Android OAuth client

**Credentials > Create credentials > OAuth client ID > Android.**

- Package name: `com.fincy.fincy`
- SHA-1 certificate fingerprint: create one client entry per signing key. Add
  the **debug** key (`keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android`)
  and the **release / upload** key. If Play App Signing is on, add the **app
  signing key** SHA-1 from Play Console > Setup > App signing too.

The Android build needs no code change for this client: the plugin finds it by
package name and SHA-1. Google Sign-In also needs the web client ID that
Firebase creates (see `SIGN_IN_SETUP.md`); keep that in place.

## 3. iOS OAuth client (missing today)

The iOS project has no Google configuration yet. Steps:

1. **Credentials > Create credentials > OAuth client ID > iOS**, with the
   bundle ID of the Runner target (`mobile/ios/Runner.xcodeproj`).
2. Add to `mobile/ios/Runner/Info.plist`:
   - `GIDClientID`: the iOS client ID Google shows (it ends in
     `.apps.googleusercontent.com`).
   - A `CFBundleURLTypes` entry whose `CFBundleURLSchemes` holds the
     **reversed client ID** (`com.googleusercontent.apps.<digits-and-hash>`,
     the client ID written backwards, shown in the downloaded plist as
     `REVERSED_CLIENT_ID`).
3. If Firebase's `GoogleService-Info.plist` is already supplied in builds
   (`SIGN_IN_SETUP.md`), it holds the same values (`CLIENT_ID`,
   `REVERSED_CLIENT_ID`); `GIDClientID` and the URL scheme must still be in
   `Info.plist` for the plugin.

Do not guess or copy IDs from another project: each one belongs to the owner's
Google Cloud project.

## 4. Check on a device

1. Install a build signed with a key whose SHA-1 you registered.
2. Sign in to Fincy with a test user, reach onboarding "Read bank emails on
   this phone" (or Settings > Your data > Email) and tap **Link Gmail**.
3. Google shows the account picker, then the "View your email messages and
   settings" consent. Approve it.
4. Settings > Your data > Email shows the address and "Last synced" after the
   first read. Revoke at <https://myaccount.google.com/permissions> and open
   the app again: the page shows "Reconnect Gmail".

## Troubleshooting

- `clientConfigurationError` or error 10 / 12500 on Android: package name or
  SHA-1 does not match a registered client.
- "Access blocked: app has not completed verification": the account is not on
  the test-user list.
- iOS sign-in screen never returns: the reversed-client-ID URL scheme is
  missing from `Info.plist`.
