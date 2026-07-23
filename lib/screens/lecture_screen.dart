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

  Future<void> _needKey() async {
    final go = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Gemini key needed'),
        content: const Text('Notes are written by Google Gemini, which is free with your own API key. '
            'Get one at aistudio.google.com/apikey and paste it in Settings.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Open Settings')),
        ],
      ),
    );
    if (go == true && mounted) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
      if (mounted) setState(() {});
    }
  }

  Future<void> _share() async {
    final notes = l.notes;
    if (notes == null) return;
    final dir = await getTemporaryDirectory();
    final safe = l.title.replaceAll(RegExp(r'[^\w\- ]'), '').trim();
    final f = File(p.join(dir.path, '${safe.isEmpty ? 'notes' : safe}.md'));
    await f.writeAsString(notes);
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], subject: l.title));
  }

  Future<void> _copy(String text, String what) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$what copied')));
  }

  Future<void> _rename() async {
    final title = TextEditingController(text: l.title);
    final course = TextEditingController(text: l.course);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Edit lecture'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: title, decoration: const InputDecoration(labelText: 'Topic / title')),
          const SizedBox(height: 12),
          TextField(controller: course, decoration: const InputDecoration(labelText: 'Course')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true) {
      l.title = title.text.trim().isEmpty ? l.title : title.text.trim();
      l.course = course.text.trim();
      await LectureStore.save(l);
      if (mounted) setState(() {});
    }
    title.dispose();
    course.dispose();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete this lecture?'),
        content: const Text('The recording, photos, slides and notes will be removed from this phone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await LectureStore.delete(l);
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> _continueRecording() async {
    await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => RecordScreen(lecture: l)));
    if (mounted) setState(() {});
  }

  Future<void> _boardPhotos() async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => BoardCameraScreen(onCaptured: (path) => LectureStore.importFile(l, path, kind: 'board')),
    ));
    if (mounted) setState(() {});
  }

  Future<void> _added(Future<int> f) async {
    final n = await f;
    if (mounted && n > 0) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(l.notes != null ? 'Added $n. Tap Regenerate to include them in the notes.' : 'Added $n file${n == 1 ? '' : 's'}'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (l.notes != null) IconButton(onPressed: _share, icon: const Icon(Icons.ios_share), tooltip: 'Share notes'),
          PopupMenuButton<String>(
            onSelected: (v) => switch (v) {
              'regen' => _generate(),
              'redo' => _generate(redoTranscript: true),
              'offline' => _offlineTranscribe(),
              'continue' => _continueRecording(),
              'copy' => _copy(l.notes ?? '', 'Notes'),
              'rename' => _rename(),
              'delete' => _delete(),
              _ => null,
            },
            itemBuilder: (_) => [
              if (l.notes != null) const PopupMenuItem(value: 'regen', child: Text('Regenerate notes')),
              if (l.notes != null) const PopupMenuItem(value: 'copy', child: Text('Copy notes')),
              const PopupMenuItem(value: 'redo', child: Text('Redo transcript + notes')),
              const PopupMenuItem(value: 'offline', child: Text('Transcribe offline (on phone)')),
              const PopupMenuItem(value: 'continue', child: Text('Continue recording')),
              const PopupMenuItem(value: 'rename', child: Text('Edit title / course')),
              const PopupMenuItem(value: 'delete', child: Text('Delete lecture')),
            ],
          ),
        ],
        bottom: TabBar(controller: _tabs, tabs: const [Tab(text: 'Notes'), Tab(text: 'Transcript'), Tab(text: 'Files')]),
      ),
      body: Column(children: [
        if (_busy) _ProgressCard(stage: _stage, fraction: _fraction),
        if (_error != null && !_busy) _ErrorCard(message: _error!, onRetry: _generate, onClose: () => setState(() => _error = null)),
        Expanded(
          child: TabBarView(controller: _tabs, children: [_notesTab(), _transcriptTab(), _filesTab()]),
        ),
      ]),
    );
  }

  Widget _notesTab() {
    final notes = l.notes;
    if (notes != null) {
      return Markdown(
        data: notes,
        selectable: true,
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 48),
        styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
          h1: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          h2: Theme.of(context).textTheme.titleLarge?.copyWith(color: Theme.of(context).colorScheme.primary),
          p: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.5),
          listBullet: Theme.of(context).textTheme.bodyLarge,
        ),
      );
    }
    final t = Theme.of(context).textTheme;
    final c = Theme.of(context).colorScheme;
    final willUseOffline = AppSettings.useOfflineTranscript && (l.offlineTranscript?.isNotEmpty ?? false);
    return ListView(padding: const EdgeInsets.all(24), children: [
      Icon(Icons.auto_stories_outlined, size: 64, color: c.primary),
      const SizedBox(height: 16),
      Text('Turn this lecture into notes', textAlign: TextAlign.center, style: t.titleLarge),
      const SizedBox(height: 8),
      Text(
        'Connect to Wi-Fi, then tap Generate. '
        '${willUseOffline ? 'Your offline transcript' : 'The recording (${fmtAudioSize(l.durationSec)})'}, '
        '${l.boardCount} board photo${l.boardCount == 1 ? '' : 's'} and ${l.slidesCount} slide file${l.slidesCount == 1 ? '' : 's'} '
        'will be sent to Gemini.',
        textAlign: TextAlign.center,
        style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant),
      ),
      const SizedBox(height: 24),
      FilledButton.icon(
        onPressed: _busy || l.durationSec == 0 ? null : _generate,
        icon: const Icon(Icons.auto_awesome),
        label: const Text('Generate notes'),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
      ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        onPressed: _busy ? null : () => _added(pickSlides(l)),
        icon: const Icon(Icons.slideshow_outlined),
        label: const Text('Add slides first'),
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      ),
      if (l.status == 'interrupted') ...[
        const SizedBox(height: 20),
        Text('This recording was interrupted (the app was closed). Everything up to that point was recovered.',
            textAlign: TextAlign.center, style: t.bodySmall?.copyWith(color: c.onSurfaceVariant)),
      ],
    ]);
  }
}
