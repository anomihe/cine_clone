# CINEQO AI mobile

Flutter app for iOS and Android (package `com.cineqo.ai`). The backend is set in `lib/config.dart` (`AppConfig.apiBaseUrl`).

## Screens

- **Sign in:** log in, create account, forgot password, reset password (paste the code or link from the email).
- **Create:** chat about an idea, generate a scene-by-scene script, edit it (autosaves), pick shape and length, generate the video, watch progress scene by scene, play it, save or share it.
- **Past chats:** reopen an earlier conversation.
- **Library:** every script and its videos, with search and filters.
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

Release builds need `android/key.properties` (see `key.properties.example`).

## Android APK delivery

GitHub Actions runs `flutter build apk --release` on every push to `main`. You can also run **Build and email Android APK** from the repository's **Actions** tab. The workflow publishes `app-release.apk` to the separate public `Rick-Development/cineqo-android-builds` repository and emails a direct download link to `rickdeprogrammer@gmail.com`. The link works without signing in, and anyone with access to the public releases page can download the APK.

The workflow signs the release-mode APK with the runner's Android debug key for sideloading. Each fresh runner can generate a different key, so installing a later build may require uninstalling the earlier one. The Play Store bundle still requires the upload key.

Initialize the public release repository with a README so it has a default branch. Keep the Flutter source in the private repository. Create a fine-grained GitHub token scoped to the public release repository with **Contents: Read and write**. Add it as `APK_RELEASE_TOKEN` under **Settings → Secrets and variables → Actions** in the private source repository.

The `MAIL_PASSWORD` secret supplies the SMTP password. The workflow sends from `no-reply@cineqo.org` using `mail.cineqo.org:587` with STARTTLS.

If publishing or email delivery fails after the build succeeds, download the APK from **Artifacts** on the workflow run page with GitHub repository access.

## Checks

```bash
flutter analyze
flutter test
```

## Where things live

- `lib/api/`: HTTP client (unwraps `{ success, data }` replies), models, endpoints
- `lib/state/`: sign-in session (token in secure storage) and the create flow
- `lib/screens/`: screens
- `lib/brand.dart`: product name, tagline, domain, URL scheme
- `lib/theme.dart`: colours, fonts, shapes
- `assets/brand/`: mark and app icon sources, drawn by `tool/brand/generate_brand_assets.ps1`
- `store/`: Google Play hi-res icon and feature graphic

## Renaming the app

The name is a placeholder. To change it:

1. `lib/brand.dart`: `name`, `tagline`, `domain`, `urlScheme`, `storagePrefix`, `videoFallbackName`.
2. Display name: `android:label` in `android/app/src/main/AndroidManifest.xml`; `CFBundleDisplayName` and `CFBundleName` in `ios/Runner/Info.plist`; `web/index.html`, `web/manifest.json`, `web/delete-account/index.html`.
3. Wallet return scheme (must equal `AppBrand.urlScheme`): `android:scheme` in `AndroidManifest.xml`, `CFBundleURLSchemes` in `Info.plist`.
4. Store graphics: `powershell -ExecutionPolicy Bypass -File tool/brand/generate_brand_assets.ps1 -Name "NewName" -Tagline "..."`, then `dart run flutter_launcher_icons`.
5. Package ID (only before the first Play upload; it can never change after): `applicationId` and `namespace` in `android/app/build.gradle.kts`, the `MainActivity.kt` folder and `package` line, `PRODUCT_BUNDLE_IDENTIFIER` in `ios/Runner.xcodeproj/project.pbxproj`.
