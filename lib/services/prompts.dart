import '../models/lecture.dart';
import '../utils/format.dart';

class Prompts {
  static String transcript({required int part, required int total, required int offsetSec, required String style}) {
    final styleRule = style == 'english'
        ? '- Translate the Urdu parts into natural English so the whole transcript is in English. '
            'Keep technical terms exactly as the instructor said them.'
        : '- Do NOT translate. Write English words in English and Urdu words in Roman Urdu '
            '(Urdu written with English letters, e.g. "is ka matlab yeh hai ke"), exactly as spoken.';
    return '''
You are transcribing part $part of $total of a university lecture recorded in a classroom in Pakistan.
The instructor code-switches between Urdu and English, often in the middle of a sentence.
This part starts at ${fmtDuration(offsetSec)} into the lecture.

Transcribe everything the instructor says, completely and faithfully. Do not summarize and do not skip anything.
$styleRule
- Start a new paragraph whenever the topic shifts, and begin each paragraph with its time in the FULL lecture, like [12:30] (add ${fmtDuration(offsetSec)} to the time inside this clip).
- Keep technical terms, names, numbers, formulas and code exactly as spoken.
- Include audible student questions as "Student: ...".
- Write [unclear] for parts you cannot make out. Never invent words to fill gaps.
- If there is no speech at all, reply with exactly: [no speech]

Output only the transcript.''';
  }

  static String notes(Lecture l, {required String language}) {
    final lang = language == 'mixed'
        ? 'Roman Urdu mixed with English, the way the instructor spoke (keep all technical terms in English)'
        : 'clear English';
    final course = l.course.trim().isEmpty ? '' : '\nCourse: ${l.course}';
    return '''
You are an expert note-taker helping a university student in Pakistan. Below is everything captured from one lecture:
- the transcript of what the instructor said (Urdu/English mixed speech; it may contain speech-recognition mistakes),
- photos of the whiteboard, each labeled with when it was taken,
- the lecture slides or handouts, if any.

Lecture: ${l.title}$course
Length: ${fmtDuration(l.durationSec)}

Write complete, well-organized study notes in $lang, good enough that a student who missed the class could learn the lecture from them. Use Markdown with exactly these sections:

# ${l.title}

## Overview
3-5 sentences: what the lecture covered and why it matters.

## Detailed notes
Follow the order of the lecture. Use a ### subheading for each topic. Explain each concept in full sentences the way the instructor explained it, including their examples, analogies and step-by-step reasoning. Merge in what was written on the board and on the slides at the point where it was discussed, and mark where it came from with (board) or (slide N).

## Key definitions
- **Term**: definition

## Formulas, code and diagrams
Reproduce everything from the board and slides exactly. Put formulas and code in code blocks. Describe diagrams in words.

## What the instructor emphasized
Anything they repeated, stressed, or said is important or will come in an exam or quiz (e.g. "yeh exam mein aayega", "this is important").

## Questions from class
Questions students asked and the answers given. Write "None" if there were none.

## Announcements and tasks
Assignments, quizzes, deadlines, readings, next-class topics. Write "None mentioned" if there were none.

## Quick revision
5-10 short bullet points to revise from before an exam.

Rules:
- Be faithful. Only include what is in the transcript, the board photos or the slides. Use the board and slides to correct obvious speech-recognition mistakes in technical terms.
- Do not add outside material. If a short clarification is truly needed for understanding, mark it "(added note)".
- If part of the transcript is unclear and cannot be recovered from the board or slides, say so briefly instead of guessing.
- If a photo is unreadable, say which one.''';
  }
}
