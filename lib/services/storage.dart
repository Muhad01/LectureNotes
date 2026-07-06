import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/lecture.dart';
import 'wav.dart';

/// Everything lives on the phone: one folder per lecture with lecture.json,
/// the audio chunks, and copies of every photo / slide file.
class LectureStore {
  static late String _root;
  static Future<void> _chain = Future.value();

  static Future<void> init() async {
    final docs = await getApplicationDocumentsDirectory();
    _root = p.join(docs.path, 'lectures');
    await Directory(_root).create(recursive: true);
  }

  static Directory dirOf(String id) => Directory(p.join(_root, id));
  static File fileOf(Lecture l, String rel) => File(p.join(_root, l.id, rel));

  static Future<List<Lecture>> list() async {
    final out = <Lecture>[];
    await for (final e in Directory(_root).list()) {
      if (e is! Directory) continue;
      final f = File(p.join(e.path, 'lecture.json'));
      if (!await f.exists()) continue;
      try {
        out.add(Lecture.fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>));
      } catch (_) {
        // skip a damaged lecture rather than breaking the whole list
      }
    }
    out.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return out;
  }

  static Future<Lecture> create(String title, String course) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final l = Lecture(id: 'L$now', title: title, course: course, createdAt: now);
    await dirOf(l.id).create(recursive: true);
    await save(l);
    return l;
  }

  /// Saves are queued so two quick saves never write the same temp file at once.
  static Future<void> save(Lecture l) {
    final next = _chain.then((_) => _write(l));
    _chain = next.catchError((Object _) {});
    return next;
  }

  static Future<void> _write(Lecture l) async {
    final f = File(p.join(_root, l.id, 'lecture.json'));
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(const JsonEncoder.withIndent('  ').convert(l.toJson()), flush: true);
    await tmp.rename(f.path);
  }

  static Future<void> delete(Lecture l) async {
    final d = dirOf(l.id);
    if (await d.exists()) await d.delete(recursive: true);
  }

  static Future<Attachment> importFile(Lecture l, String src, {required String kind, int? atSec}) async {
    final ext = p.extension(src).toLowerCase();
    final now = DateTime.now().millisecondsSinceEpoch;
    final name = '${kind}_$now$ext';
    await File(src).copy(fileOf(l, name).path);
    final a = Attachment(file: name, kind: kind, mime: mimeFor(ext), addedAt: now, atSec: atSec);
    l.attachments.add(a);
    await save(l);
    return a;
  }

  static Future<void> removeAttachment(Lecture l, Attachment a) async {
    l.attachments.remove(a);
    final f = fileOf(l, a.file);
    if (await f.exists()) await f.delete();
    await save(l);
  }

  static String mimeFor(String ext) => switch (ext) {
        '.pdf' => 'application/pdf',
        '.png' => 'image/png',
        '.webp' => 'image/webp',
        '.heic' => 'image/heic',
        '.heif' => 'image/heif',
        _ => 'image/jpeg',
      };

  /// Called at app start. A lecture still marked "recording" means the app was killed
  /// mid-lecture: fix the WAV headers and recompute durations so nothing is lost.
  static Future<void> recoverInterrupted() async {
    for (final l in await list()) {
      if (l.status != 'recording') continue;
      for (final s in [...l.segments]) {
        final bytes = await repairWav(fileOf(l, s.file));
        s.durationSec = bytes ~/ 32000; // 16 kHz * 16-bit * mono
        if (s.durationSec == 0) l.segments.remove(s);
      }
      l.status = 'interrupted';
      await save(l);
    }
  }
}
