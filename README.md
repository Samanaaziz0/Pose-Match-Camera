<div align="center">

# 📸 PoseMatch Camera

**Copy any pose. The camera guides you and takes the photo.**

![Flutter](https://img.shields.io/badge/Flutter-3.44%2B-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.12%2B-0175C2?logo=dart&logoColor=white)
![Android](https://img.shields.io/badge/Android-7.0%2B-3DDC84?logo=android&logoColor=white)
![ML Kit](https://img.shields.io/badge/ML%20Kit-Pose%20Detection-4285F4?logo=google&logoColor=white)

</div>

---

## ✨ Overview

PoseMatch Camera is an AI pose-guided camera app. Upload an inspiration photo, stand in front of your phone, and follow the voice and on-screen guidance until your pose matches. The photo is then captured automatically.

## 🚀 Features

- 🖼️ **Inspiration library**: upload, crop, rotate, name and categorise pose photos
- 🦴 **Live skeleton and match score** based on body joint angles
- 🔊 **Voice guidance** such as *"Raise your left arm"* or *"Move a little closer"*
- ⏱️ **Hands-free capture** with countdown
- 🤖 **AI photo** that reshapes your picture towards the target pose (optional)
- 🗂️ **Gallery**, sharing, light and dark themes, and adjustable strictness
- ☁️ **Optional Firebase sign-in and backup**; guest mode keeps data on the phone

## 🎯 Capture Modes

| | AI Smart Capture | Normal Guided Capture |
|---|---|---|
| Time | 40 seconds | Unlimited |
| Photos | 3 quick shots + 1 final photo | Unlimited |
| Match needed | 80% by default | 30% or lower |
| Adaptive pose | Guide adjusts after 25 s if not matched | No |
| Daily limit | 12 AI photos | None |

## 🧠 AI Models

| Model | Purpose |
|---|---|
| Google ML Kit Pose Detection (BlazePose based) | 33 body landmarks on the phone |
| MediaPipe Pose Landmarker | Body landmarks in the AI pipeline |
| Small neural network (TensorFlow Lite) | Judges whether a pose matches |
| Stable Diffusion 1.5 Inpainting | Redraws the person in the new pose |
| ControlNet OpenPose | Follows the target skeleton |
| IP-Adapter | Keeps appearance consistent |
| rembg (U²-Net human segmentation) | Separates the person from the background |

📊 **Dataset:** downloaded from [Mendeley Data](https://data.mendeley.com).

## ⚙️ How It Works

```mermaid
flowchart LR
    A[Inspiration photo] --> B[Pose detection] --> C[Target angles]
    D[Live camera] --> E[Pose detection] --> F[Compare and score]
    C --> F --> G[Voice guidance] --> H[Auto capture] --> I[Optional AI photo]
```

Each joint is scored by its angle error, so the result does not depend on your height or distance from the camera.

## 🛠️ Getting Started

**You need:** Flutter 3.44 or newer and an Android phone (7.0+) with USB debugging enabled.

```bash
git clone https://github.com/Samanaaziz0/Pose-Match-Camera.git
cd Pose-Match-Camera
flutter pub get
flutter run --release
```

On Windows you can also double-click `setup.bat`.

<details>
<summary><b>🔥 Firebase setup (optional)</b></summary>

1. Create a Firebase project and add an Android app with package name `com.posematch.posematch_camera`.
2. Enable Authentication (Email/Password and Google), Firestore and Storage.
3. Copy `firebase.env.example.json` to `firebase.env.json` and fill in your values.
4. For Google sign-in, add your debug SHA-1 in the Firebase app settings.
5. Deploy the rules: `firebase deploy --only firestore:rules,storage`
6. Run: `flutter run --dart-define-from-file=firebase.env.json`

</details>

## 📁 Project Structure

```
lib/
├── core/       # app state, models, theme
├── pose/       # angles, scoring, guidance, session rules
├── screens/    # user interface screens
├── services/   # detection, voice, storage, cloud, AI photo
└── shared/     # skeleton painter and widgets
test/           # unit and widget tests
```

Run the tests with `flutter test`.

## 🔮 Future Improvements

- Depth and head-turn detection
- Group poses
- Faster AI photos with better face preservation
- Cloud restore, iOS support and Urdu voice guidance

## 👩‍💻 Author

**Saman Aziz**, BS Computer Science, KICSIT Kahuta Campus
