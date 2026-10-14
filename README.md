# Televoris mobile

Flutter app for iOS and Android. It talks to the live Televoris API (`https://api.televoris.com/api/v1`), the same backend as televoris.com.

## Screens

- **Sign in:** log in, create account, forgot password, reset password (paste the code or link from the email).
- **Create:** chat about an idea, generate a scene-by-scene script, edit it (autosaves), pick shape and length, generate the video, watch progress scene by scene, play it, save or share it.
- **Past chats:** reopen an earlier conversation.
- **History:** every script and its videos, with search and filters.
- **Account:** plan and video usage, buy or renew a plan (send SOL, paste the transaction hash), payment history, creative preferences, appearance (system, light or dark), log out.

Admin is not part of the mobile app; it stays on the website.

## Run it

```bash
flutter pub get
flutter run                      # on a connected phone or emulator
```

Use another API with `--dart-define=API_BASE_URL=https://example.com`.

## Build

```bash
flutter build apk --release      # Android test build: build/app/outputs/flutter-apk/app-release.apk
flutter build appbundle          # Google Play upload
flutter build ipa                # iOS, needs a Mac with Xcode
```

The release build is signed with the debug key until a Play upload key is set up in `android/app/build.gradle.kts`.

## Checks

```bash
flutter analyze
flutter test
```

## Where things live

- `lib/api/`: HTTP client (unwraps `{ success, data }` replies), models, endpoints
- `lib/state/`: sign-in session (token in secure storage) and the create flow
- `lib/screens/`: screens
- `assets/brand/`: logo and app icon source (`dart run flutter_launcher_icons` regenerates icons)
