# PoseMatch Camera

Status: written but **not yet compiled or run**. Expect to fix a few errors on the
first build; send the full error text.

## Run it (Windows, real Android phone)

1. Unzip to a short path **next to** your old project, e.g. `C:\dev\posematch_camera`.
   Do not unzip over your old project.
2. Needs Flutter 3.44 or newer (`flutter --version`; update with `flutter upgrade`).
3. Double-click `setup.bat` (creates the Android files, downloads packages, runs tests).
4. On the phone enable Developer options > USB debugging, connect it, then run
   `flutter run` in this folder. Needs Android 7.0 or newer and internet for the
   first build.

For smooth real-world performance use `flutter run --release`.
Skip the emulator on an 8 GB laptop. If Gradle runs out of memory, set
`org.gradle.jvmargs=-Xmx2G` in `android\gradle.properties`.

Notices that `package:flutter/material.dart` is deprecated (Flutter 3.50+) are
warnings only.

## Firebase (optional)

Without it the app works fully as a guest, with data on the phone.

1. In the Firebase console create a project and add an Android app with package
   name `com.posematch.posematch_camera`.
2. Enable Authentication (Email/Password and Google), Firestore and Storage.
   Storage may require the pay-as-you-go (Blaze) plan; check the console.
3. Copy `firebase.env.example.json` to `firebase.env.json` and fill it from the
   downloaded `google-services.json`:
   `current_key` > API key, `mobilesdk_app_id` > app ID, `project_number` >
   sender ID, `project_id`, `storage_bucket`.
4. Google sign-in also needs your debug SHA-1 in the Firebase app settings
   (`cd android` then `.\gradlew signingReport`).
5. Publish the rules: `firebase deploy --only firestore:rules,storage`.
6. Run: `flutter run --dart-define-from-file=firebase.env.json`

Backup is one-way (phone to cloud) and must be switched on in
Privacy and permissions. Restoring onto a new phone is not built.

## Capture rules

| | AI Smart Capture | Normal Guided |
|---|---|---|
| Match needed (held 1 s) | 80% (adjustable to 85) | 60% (adjustable to 90) |
| Time | 90 s | unlimited |
| Photos | max 12 | unlimited |
| Never matched at 90 s | target adapts 50%, 30 s more, then closest pose | no change |
| Matched before 90 s | session ends at 90 s | continues |

## Not included yet

- Firebase Analytics, Crashlytics and App Check (they need extra Gradle setup).
- iOS, web and macOS builds. Only Android is configured.
- A custom trained model. ML Kit's pretrained 33-landmark model is used.
- Head turn and depth movements (only tilt is measured). One person only.
- Pan-tilt hardware mount (future extension in the proposal).
- App icon and release signing.

## Test on the phone

- [ ] Upload a pose; skeleton lines up on the inspiration screen
- [ ] Live skeleton lines up with your body (front and back camera)
- [ ] "Raise your left arm" refers to your actual left arm
- [ ] Normal mode captures at 60%; Smart mode at 80%
- [ ] Smart mode adapts at 90 s and stops at 12 photos
- [ ] Voice toggle silences guidance
- [ ] Deny camera permission: a clear message appears
- [ ] Airplane mode: capture still works
