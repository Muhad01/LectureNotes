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
