import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:record/record.dart';

import '../models/lecture.dart';
import 'storage.dart';

/// Records the lecture fully offline as 16 kHz mono WAV (what Whisper and Gemini both like).
/// The audio is split into 10-minute files; an Android foreground service keeps it
/// recording with the screen locked or while you're in another app.
class LectureRecorder extends ChangeNotifier {
  LectureRecorder(this.lecture) : elapsed = lecture.durationSec;

  final Lecture lecture;
  static const segmentSeconds = 600;
  static const _service = MethodChannel('lecture_notes/recording');
  static const _config = RecordConfig(
    encoder: AudioEncoder.wav,
    sampleRate: 16000,
    numChannels: 1,
    autoGain: true, // helps when the teacher is far from the phone
  );

  final AudioRecorder _rec = AudioRecorder();
  Timer? _ticker;
  StreamSubscription<Amplitude>? _amp;
  bool _rotating = false;

  bool recording = false;
  bool paused = false;
  int elapsed;
  int _segElapsed = 0;
  double level = 0;
  String? error;

  Future<bool> start() async {
    if (!await _rec.hasPermission()) return false;
    try {
      await _service.invokeMethod('start', {'title': lecture.title});
    } catch (_) {
      // service not available (e.g. setup step skipped): still records while the app is open
    }
    await _startSegment();
    recording = true;
    paused = false;
    lecture.status = 'recording';
    await LectureStore.save(lecture);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    _amp = _rec.onAmplitudeChanged(const Duration(milliseconds: 150)).listen((a) {
      level = ((a.current + 50) / 50).clamp(0.0, 1.0);
      notifyListeners();
    });
    notifyListeners();
    return true;
  }

  Future<void> _startSegment() async {
    final name = 'audio_${lecture.segments.length.toString().padLeft(3, '0')}.wav';
    lecture.segments.add(AudioSegment(file: name, startSec: elapsed, durationSec: 0));
    _segElapsed = 0;
    await _rec.start(_config, path: LectureStore.fileOf(lecture, name).path);
  }

  Future<void> _tick() async {
    if (!recording || paused || _rotating) return;
    elapsed++;
    _segElapsed++;
    lecture.segments.last.durationSec = _segElapsed;
    if (_segElapsed % 15 == 0) unawaited(LectureStore.save(lecture));
    notifyListeners();

    if (_segElapsed >= segmentSeconds) {
      _rotating = true;
      try {
        await _rec.stop();
        await _startSegment();
        await LectureStore.save(lecture);
      } catch (e) {
        error = 'Recording stopped unexpectedly: $e';
        recording = false;
        _ticker?.cancel();
        notifyListeners();
      } finally {
        _rotating = false;
      }
    }
  }

  Future<void> pause() async {
    if (!recording || paused) return;
    await _rec.pause();
    paused = true;
    notifyListeners();
  }

  Future<void> resume() async {
    if (!recording || !paused) return;
    await _rec.resume();
    paused = false;
    notifyListeners();
  }

  Future<void> stop() async {
    _ticker?.cancel();
    await _amp?.cancel();
    _amp = null;
    while (_rotating) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    recording = false;
    try {
      await _rec.stop();
    } catch (_) {}
    try {
      await _service.invokeMethod('stop');
    } catch (_) {}

    for (final s in [...lecture.segments]) {
      if (s.durationSec == 0) {
        lecture.segments.remove(s);
        final f = LectureStore.fileOf(lecture, s.file);
        if (await f.exists()) await f.delete();
      }
    }
    lecture.status = 'recorded';
    await LectureStore.save(lecture);
    level = 0;
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _amp?.cancel();
    _rec.dispose();
    super.dispose();
  }
}
