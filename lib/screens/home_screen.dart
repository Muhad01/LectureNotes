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
