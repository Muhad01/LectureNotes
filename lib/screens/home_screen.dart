import 'package:flutter/material.dart';

import '../models/lecture.dart';
import '../services/settings.dart';
import '../services/storage.dart';
import '../utils/format.dart';
import 'lecture_screen.dart';
import 'record_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Lecture>? _items;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final items = await LectureStore.list();
    if (mounted) setState(() => _items = items);
  }

  Future<void> _newLecture() async {
    final res = await showDialog<(String, String)>(context: context, builder: (_) => const _NewLectureDialog());
    if (res == null || !mounted) return;
    AppSettings.lastCourse = res.$2;
    final l = await LectureStore.create(res.$1, res.$2);
    if (!mounted) return;
    final finished = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => RecordScreen(lecture: l)));
    if (finished == true && mounted) {
      await _open(l);
    } else {
      _refresh();
    }
  }

  Future<void> _open(Lecture l) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LectureScreen(lecture: l)));
    _refresh();
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lectures', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [IconButton(onPressed: _openSettings, icon: const Icon(Icons.settings_outlined), tooltip: 'Settings')],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newLecture,
        icon: const Icon(Icons.mic),
        label: const Text('Record lecture'),
      ),
      body: items == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                children: [
                  if (AppSettings.apiKey.isEmpty)
                    Card(
                      color: scheme.tertiaryContainer,
                      child: ListTile(
                        leading: const Icon(Icons.key_outlined),
                        title: const Text('Add your free Gemini key'),
                        subtitle: const Text('Recording works offline. The key is only needed to write notes later on Wi-Fi.'),
                        onTap: _openSettings,
                      ),
                    ),
                  if (items.isEmpty) const _EmptyState(),
                  for (final l in items) _LectureTile(lecture: l, onTap: () => _open(l)),
                ],
              ),
            ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 80),
      child: Column(children: [
        Icon(Icons.school_outlined, size: 72, color: c.primary),
        const SizedBox(height: 16),
        Text('No lectures yet', style: t.titleLarge),
        const SizedBox(height: 8),
        Text(
          'Tap "Record lecture" in class. No internet needed.\n'
          'Snap the board while recording, add slides any time,\n'
          'then generate full notes when you\'re back on Wi-Fi.',
          textAlign: TextAlign.center,
          style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant),
        ),
      ]),
    );
  }
}

class _LectureTile extends StatelessWidget {
  const _LectureTile({required this.lecture, required this.onTap});
  final Lecture lecture;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = lecture;
    final c = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final meta = [
      if (l.course.isNotEmpty) l.course,
      fmtShortDate(l.created),
      fmtDuration(l.durationSec),
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            CircleAvatar(
              backgroundColor: l.notes != null ? c.primary : c.surfaceContainerHighest,
              foregroundColor: l.notes != null ? c.onPrimary : c.onSurfaceVariant,
              child: Icon(l.notes != null ? Icons.menu_book : Icons.graphic_eq),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.title, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(meta, style: t.bodySmall?.copyWith(color: c.onSurfaceVariant)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  if (l.notes != null) _Chip('Notes ready', c.primaryContainer, c.onPrimaryContainer),
                  if (l.notes == null) _Chip('Notes not generated', c.surfaceContainerHighest, c.onSurfaceVariant),
                  if (l.boardCount > 0) _Chip('${l.boardCount} board', c.secondaryContainer, c.onSecondaryContainer),
                  if (l.slidesCount > 0) _Chip('${l.slidesCount} slides', c.secondaryContainer, c.onSecondaryContainer),
                  if (l.status == 'interrupted') _Chip('Recovered', c.errorContainer, c.onErrorContainer),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.label, this.bg, this.fg);
  final String label;
  final Color bg, fg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
        child: Text(label, style: TextStyle(fontSize: 11.5, color: fg, fontWeight: FontWeight.w600)),
      );
}

class _NewLectureDialog extends StatefulWidget {
  const _NewLectureDialog();

  @override
  State<_NewLectureDialog> createState() => _NewLectureDialogState();
}

class _NewLectureDialogState extends State<_NewLectureDialog> {
  late final _title = TextEditingController(text: 'Lecture · ${fmtShortDate(DateTime.now())}');
  late final _course = TextEditingController(text: AppSettings.lastCourse);

  @override
  void dispose() {
    _title.dispose();
    _course.dispose();
    super.dispose();
  }

  void _submit() => Navigator.of(context).pop((_title.text.trim().isEmpty ? 'Lecture' : _title.text.trim(), _course.text.trim()));

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New lecture'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: _title, autofocus: true, decoration: const InputDecoration(labelText: 'Topic / title')),
        const SizedBox(height: 12),
        TextField(
          controller: _course,
          decoration: const InputDecoration(labelText: 'Course (optional)', hintText: 'e.g. Operating Systems'),
          onSubmitted: (_) => _submit(),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton.icon(onPressed: _submit, icon: const Icon(Icons.mic), label: const Text('Start recording')),
      ],
    );
  }
}
