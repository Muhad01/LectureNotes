# Lecture Notes

An Android app for Urdu-English lectures. Record in class with no internet, snap the board,
add the slides, and later turn it all into full study notes.

## How it works

**In class (fully offline)**
- **Record.** The app saves 16 kHz WAV audio in 10-minute chunks, so a crash loses at most one chunk. It keeps recording with the screen locked.
- **Board photo.** This opens an in-app camera, so the recording never pauses. Each photo is tagged with the moment it was taken, e.g. 23:10.
- **Add slides.** PDFs or images, during or after the lecture.

**Later, on Wi-Fi**
1. **Generate notes.** The audio goes to Gemini, which writes a transcript of the Urdu-English mixed speech (Roman Urdu + English, or all English).
2. The transcript, board photos and slides are combined into structured notes: overview, detailed notes in lecture order, definitions, formulas, what the teacher emphasized, class questions, assignments and deadlines, and a quick-revision list.
3. **Share** the notes as a Markdown file, or copy them.

**Backup option:** *Transcribe offline* runs Whisper on the phone itself, with no internet at all.

Everything is saved on the phone. If the internet drops or you hit the free limit, tap Generate again.
It continues from the last finished part.

## Setup (one time, about 15 minutes)

You need:
- **Flutter 3.32 or newer**
- **Android Studio**, with the **NDK** and **CMake** installed (SDK Manager → SDK Tools). The offline Whisper engine is compiled with them.
- An Android phone running Android 7+ with **USB debugging** on

Then, in this folder:

```bash
# Windows
powershell -ExecutionPolicy Bypass -File setup.ps1
# macOS / Linux
bash setup.sh

flutter run --release          # installs on the connected phone
# or
flutter build apk --release    # APK in build/app/outputs/flutter-apk/
```

The setup script creates the Android project and adds the microphone and camera permissions.
It also adds the background-recording service and sets `minSdk = 24`.

### Gemini API key (free)
1. Open https://aistudio.google.com/apikey and click **Create API key**.
2. In the app, go to **Settings** and paste the key.

Things to know about the free tier:
- It has per-minute and per-day limits. A one-hour lecture is about 6 audio parts plus one notes call.
- Google may use free-tier inputs to improve its products. If that matters for a lecture, use a paid key, or turn on *Save mobile data* so only the offline transcript is sent.

### Offline model
Go to **Settings → Offline transcription → Download**, once, on Wi-Fi.
- **Small (190 MB)** is clearly better for Urdu. Use it unless your phone struggles.
- Expect it to take about as long as the lecture itself, or longer, on mid-range phones.

## Tips for good results
- **Phone placement matters most.** Sit near the front, with the phone flat on the desk and the mic facing the teacher. Do a 1-minute test recording first.
- **Board photos:** take them straight-on, and fill the frame with the board.
- **PowerPoint:** export it to PDF first. Gemini reads PDFs, not .pptx files.
- **Ask your instructor** before recording, if your university requires it.

## Settings
| Setting | Options |
|---|---|
| Transcript | As spoken (Roman Urdu + English) · translate everything to English |
| Notes language | English · Roman Urdu + English |
| Models | `gemini-flash-latest` by default (always Google's newest Flash). Changeable under *Advanced*. |
| Save mobile data | Notes are made from the offline transcript, so no audio upload |

## Project layout
```
lib/
  main.dart                      app + theme
  models/lecture.dart            lecture, audio chunks, attachments (saved as JSON)
  services/
    recorder.dart                offline recording, 10-min chunks, pause/resume
    storage.dart                 per-lecture folders, crash recovery
    wav.dart                     repairs WAV headers after a crash
    gemini.dart                  Gemini Files API upload + generateContent (REST)
    prompts.dart                 transcript + notes prompts  <- tweak these
    notes_pipeline.dart          upload -> transcribe -> notes, resumable
    offline_transcriber.dart     on-device whisper.cpp (whisper_edge)
    settings.dart
  screens/                       home, record, camera, lecture (Notes/Transcript/Files), settings
  widgets/attachments.dart
android_overlay/                 manifest + Kotlin foreground service (copied by setup)
```

## If the build fails
- **Package version errors on `flutter pub get`:** bump the version in `pubspec.yaml` that it complains about.
- **NDK version error:** Gradle prints the version it wants. Install it in Android Studio, or set `ndkVersion` in `android/app/build.gradle.kts`.
- **Gemini "model not found":** put a current model name in *Settings → Advanced*, for example one listed at https://ai.google.dev/gemini-api/docs/models.
