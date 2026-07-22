import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../models/lecture.dart';
import '../services/notes_pipeline.dart';
import '../services/offline_transcriber.dart';
import '../services/settings.dart';
import '../services/storage.dart';
import '../utils/format.dart';
import '../widgets/attachments.dart';
import 'camera_screen.dart';
import 'record_screen.dart';
import 'settings_screen.dart';

class LectureScreen extends StatefulWidget {
  const LectureScreen({super.key, required this.lecture});
  final Lecture lecture;

  @override
  State<LectureScreen> createState() => _LectureScreenState();
}

class _LectureScreenState extends State<LectureScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);
  Lecture get l => widget.lecture;

  bool _busy = false;
  String _stage = '';
  double? _fraction;
  String? _error;
  bool _showOffline = false;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _progress(String msg, double? f) {
    if (!mounted) return;
    setState(() {
      _stage = msg;
      _fraction = f;
    });
  }

  Future<void> _generate({bool redoTranscript = false}) async {
    if (_busy) return;
    if (AppSettings.apiKey.isEmpty) {
      await _needKey();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _stage = 'Starting…';
      _fraction = null;
    });
    _tabs.animateTo(0);
    await WakelockPlus.enable();
    try {
      await NotesPipeline(l, _progress).run(redoTranscript: redoTranscript);
    } catch (e) {
      _error = e.toString();
    } finally {
      await WakelockPlus.disable();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _offlineTranscribe() async {
    if (_busy) return;
    if (!await OfflineTranscriber.isDownloaded(AppSettings.whisperModel)) {
      if (!mounted) return;
      final go = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Download the speech model first'),
          content: const Text('Offline transcription needs a one-time download (60–190 MB) in Settings, '
              'using Wi-Fi. After that it works with no internet.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Later')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Open Settings')),
          ],
        ),
      );
      if (go == true && mounted) {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
      }
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    _tabs.animateTo(1);
    await WakelockPlus.enable();
    try {
      l.offlineTranscript = await OfflineTranscriber.transcribe(l, onProgress: _progress);
      await LectureStore.save(l);
      _showOffline = true;
    } catch (e) {
      _error = e.toString();
    } finally {
      await WakelockPlus.disable();
      if (mounted) setState(() => _busy = false);
    }
  }
}
