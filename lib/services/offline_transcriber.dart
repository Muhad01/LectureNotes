import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:whisper_edge/whisper_edge.dart';

import '../models/lecture.dart';
import '../utils/format.dart';
import 'settings.dart';
import 'storage.dart';
import 'wav.dart';

class WhisperModelInfo {
  const WhisperModelInfo(this.file, this.sizeMb, this.label);
  final String file;
  final int sizeMb;
  final String label;
}

/// On-device speech-to-text with whisper.cpp. Works with no internet at all
/// (the model is downloaded once from Settings).
class OfflineTranscriber {
  static const models = {
    'small': WhisperModelInfo('ggml-small-q5_1.bin', 190, 'Small (190 MB) · better for Urdu'),
    'base': WhisperModelInfo('ggml-base-q5_1.bin', 60, 'Base (60 MB) · faster, less accurate'),
  };

  static Future<File> modelFile(String key) async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, 'whisper', models[key]!.file));
  }

  static Future<bool> isDownloaded(String key) async => (await modelFile(key)).exists();

  static Future<void> download(String key, void Function(double fraction) onProgress) async {
    final info = models[key]!;
    final target = await modelFile(key);
    await target.parent.create(recursive: true);
    final part = File('${target.path}.part');
    final client = http.Client();
    try {
      final resp = await client.send(http.Request(
          'GET', Uri.parse('https://huggingface.co/ggerganov/whisper.cpp/resolve/main/${info.file}')));
      if (resp.statusCode != 200) throw Exception('Download failed (HTTP ${resp.statusCode}).');
      final total = resp.contentLength ?? info.sizeMb * 1024 * 1024;
      var got = 0;
      final sink = part.openWrite();
      try {
        await for (final chunk in resp.stream) {
          sink.add(chunk);
          got += chunk.length;
          onProgress((got / total).clamp(0.0, 1.0));
        }
      } finally {
        await sink.close();
      }
      await part.rename(target.path);
    } finally {
      client.close();
    }
  }

  static Future<void> deleteModel(String key) async {
    final f = await modelFile(key);
    if (await f.exists()) await f.delete();
  }

  static Future<String> transcribe(Lecture lecture,
      {required void Function(String message, double fraction) onProgress}) async {
    final mf = await modelFile(AppSettings.whisperModel);
    if (!await mf.exists()) {
      throw Exception('Download the offline speech model in Settings first (needs internet once).');
    }
    final segs = lecture.segments.where((s) => s.durationSec > 0).toList();
    if (segs.isEmpty) throw Exception('This lecture has no recording yet.');

    onProgress('Loading speech model…', 0);
    final transcriber = await WhisperTranscriber.load(mf.path);
    final out = StringBuffer();
    try {
      for (var i = 0; i < segs.length; i++) {
        final seg = segs[i];
        final file = LectureStore.fileOf(lecture, seg.file);
        await repairWav(file);
        final msg = 'Transcribing on phone: part ${i + 1} of ${segs.length}';
        onProgress(msg, i / segs.length);
        final result = await transcriber.transcribeWavFile(
          file.path,
          language: AppSettings.whisperLanguage,
          onProgress: (pct) {
            final f = ((pct as num).toDouble() / 100).clamp(0.0, 1.0);
            onProgress(msg, (i + f) / segs.length);
          },
        );
        final lines = result.segments.map((s) => s.text.toString().trim()).where((t) => t.isNotEmpty).toList();
        out.writeln('[${fmtDuration(seg.startSec)}]');
        if (lines.isEmpty) {
          out.writeln('[no speech]');
        } else {
          // group whisper's short segments into readable paragraphs
          for (var j = 0; j < lines.length; j += 6) {
            out.writeln(lines.sublist(j, j + 6 > lines.length ? lines.length : j + 6).join(' '));
            out.writeln();
          }
        }
        out.writeln();
      }
    } finally {
      transcriber.dispose();
    }
    onProgress('Done', 1);
    return out.toString().trim();
  }
}
