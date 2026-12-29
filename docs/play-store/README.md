# Putting REPSI on Google Play

Everything below is ready to copy into Play Console. Package name: `app.repsi.mobile`.

## Steps, in order

1. **Get the file.** Download `Repsi-google-play.aab` from the [latest release](https://github.com/repsi-technologies/repsi-core/releases/latest).
   Upload this one, not the APK: it leaves out the link to pay for a plan, which Play doesn't allow.
2. **Create the app** in Play Console: name `Repsi: Gym & Fitness Studio`, App, Free, default language English (India).
3. **App signing is already set.** Google holds its own signing key for this app, and `app/mobile/android/upload-keystore.jks` (alias `upload`)
   is only the upload key. So people who installed the APK from GitHub must uninstall it before they install from Play, and step 4 needs
   Google's fingerprint as well as ours.
4. **Google sign-in must know the key.** Google is now the first button, so check this before anyone tests. In Play Console open
   Test and release, App integrity, App signing, and copy the **SHA-1** of the app signing key. In Google Cloud Console, Credentials, there must be
   an Android OAuth client for `app.repsi.mobile` with that SHA-1: `FD:73:04:F8:26:2E:EC:FE:B7:5D:27:4D:88:10:B1:0A:2D:7E:64:D7`.
   The APK from GitHub uses a different one, `92:A4:58:6B:FE:71:22:F5:45:AD:CA:EE:B3:75:78:4B:3B:CC:02:AC`. Each needs its own Android
   client, with both IDs in the API's `GOOGLE_MOBILE_CLIENT_IDS`.
5. **Upload to Internal testing first.** Install it from the test link on a real phone. Check Google sign-in, a mobile code, the QR scanner, a recorded
   walk with the screen off, and Health Connect.
6. **Fill in App content** with [`app-content.md`](app-content.md), and **Store listing** with [`listing.md`](listing.md) and the pictures in `graphics/`.
7. **Closed test, if Play asks for it.** Personal developer accounts created after November 2023 need a closed test with at least 12 testers for 14
   days in a row before Production opens. Organisation accounts don't.
8. **Send for review.** Health and location permissions usually make the first review longer.

## For every later version
`versionCode` must go up each time. The release workflow uses its own run number, so always upload the bundle from the GitHub release, not a
bundle built by hand.
