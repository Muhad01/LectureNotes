import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/lecture.dart';
import '../utils/format.dart';
import 'gemini.dart';
import 'prompts.dart';
import 'settings.dart';
import 'storage.dart';
import 'wav.dart';

typedef ProgressFn = void Function(String message, double? fraction);

/// Online step (needs internet): audio -> transcript -> notes with board photos + slides.
/// Every finished piece is saved, so if Wi-Fi drops or the free limit is hit,
/// tapping Generate again continues where it stopped instead of starting over.
class NotesPipeline {
  NotesPipeline(this.lecture, this.onProgress);

  final Lecture lecture;
  final ProgressFn onProgress;

  Future<void> run({bool redoTranscript = false}) async {
    final key = AppSettings.apiKey;
    if (key.isEmpty) throw GeminiException('Add your free Gemini API key in Settings first.');
    if (lecture.durationSec == 0) throw GeminiException('This lecture has no recording yet.');

    final g = GeminiClient(key);
    try {
      if (redoTranscript) {
        for (final s in lecture.segments) {
          s.transcript = null;
        }
        lecture.transcript = null;
      }
      final transcript = await _transcript(g);
      await _notes(g, transcript);
    } on SocketException {
      throw GeminiException('No internet connection. Connect to Wi-Fi and try again.');
    } on http.ClientException {
      throw GeminiException('Network error. Check your connection and try again.');
    } finally {
      g.close();
    }
  }

  Future<String> _transcript(GeminiClient g) async {
    final offline = lecture.offlineTranscript?.trim() ?? '';
    if (AppSettings.useOfflineTranscript && offline.isNotEmpty) {
      lecture.transcript = offline;
      lecture.transcriptSource = 'offline';
      await LectureStore.save(lecture);
      return offline;
    }

    final segs = lecture.segments.where((s) => s.durationSec > 0).toList();
    final n = segs.length;
    for (var i = 0; i < n; i++) {
      final seg = segs[i];
      if (seg.transcript != null) continue; // already done in an earlier run

      if (!(seg.remote?.isFresh ?? false)) {
        final f = LectureStore.fileOf(lecture, seg.file);
        await repairWav(f);
        onProgress('Uploading recording (part ${i + 1} of $n)', 0);
        seg.remote = await g.upload(f, 'audio/wav',
            displayName: '${lecture.id}_${seg.file}',
            onProgress: (x) => onProgress('Uploading recording (part ${i + 1} of $n)', x));
        await LectureStore.save(lecture);
      }

      onProgress('Transcribing part ${i + 1} of $n (Urdu + English)', null);
      final text = await g.generate(
        AppSettings.transcriptModel,
        [
          GeminiClient.file(seg.remote!),
          GeminiClient.text(Prompts.transcript(
              part: i + 1, total: n, offsetSec: seg.startSec, style: AppSettings.transcriptStyle)),
        ],
        temperature: 0.1,
      );
      seg.transcript = text.trim();
      await LectureStore.save(lecture);
    }

    lecture.transcript = segs.map((s) => s.transcript ?? '').join('\n\n').trim();
    lecture.transcriptSource = 'gemini';
    await LectureStore.save(lecture);
    return lecture.transcript!;
  }

  Future<void> _notes(GeminiClient g, String transcript) async {
    final atts = lecture.attachments;
    for (var i = 0; i < atts.length; i++) {
      final a = atts[i];
      if (a.remote?.isFresh ?? false) continue;
      final label = 'Uploading photos & slides (${i + 1} of ${atts.length})';
      onProgress(label, 0);
      a.remote = await g.upload(LectureStore.fileOf(lecture, a.file), a.mime,
          displayName: '${lecture.id}_${a.file}', onProgress: (x) => onProgress(label, x));
      await LectureStore.save(lecture);
    }

    final parts = <Map<String, dynamic>>[
      GeminiClient.text(Prompts.notes(lecture, language: AppSettings.notesLanguage)),
    ];
    var board = 0, slides = 0;
    final sorted = [...atts]..sort((a, b) => (a.atSec ?? 1 << 30).compareTo(b.atSec ?? 1 << 30));
    for (final a in sorted) {
      final label = a.kind == 'slides'
          ? 'Slides / handout file ${++slides}:'
          : 'Board photo ${++board}${a.atSec != null ? ' (taken ${fmtDuration(a.atSec!)} into the lecture)' : ' (added after the lecture)'}:';
      parts
        ..add(GeminiClient.text(label))
        ..add(GeminiClient.file(a.remote!));
    }
    parts.add(GeminiClient.text('=== TRANSCRIPT ===\n$transcript'));

    onProgress('Writing your notes…', null);
    lecture.notes = (await g.generate(AppSettings.notesModel, parts)).trim();
    lecture.notesAt = DateTime.now().millisecondsSinceEpoch;
    await LectureStore.save(lecture);
  }
}
