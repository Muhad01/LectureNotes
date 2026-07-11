import 'package:flutter/material.dart';

import '../models/lecture.dart';
import '../services/recorder.dart';
import '../services/storage.dart';
import '../utils/format.dart';
import '../widgets/attachments.dart';
import 'camera_screen.dart';

class RecordScreen extends StatefulWidget {
  const RecordScreen({super.key, required this.lecture});
  final Lecture lecture;

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends State<RecordScreen> {
  late final LectureRecorder _rec = LectureRecorder(widget.lecture);
  bool _starting = true;
  bool _finishing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _rec.addListener(_onChange);
    _begin();
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  Future<void> _begin() async {
    try {
      final ok = await _rec.start();
      if (!ok) _error = 'Microphone permission is needed to record. Allow it in Android Settings → Apps → Lecture Notes.';
    } catch (e) {
      _error = 'Could not start recording: $e';
    }
    if (mounted) setState(() => _starting = false);
  }

  @override
  void dispose() {
    _rec.removeListener(_onChange);
    if (_rec.recording) {
      _rec.stop().whenComplete(_rec.dispose);
    } else {
      _rec.dispose();
    }
    super.dispose();
  }

  Future<void> _boardPhoto() async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => BoardCameraScreen(
        onCaptured: (path) => LectureStore.importFile(widget.lecture, path, kind: 'board', atSec: _rec.elapsed),
      ),
    ));
    if (mounted) setState(() {});
  }

  Future<void> _slides() async {
    final n = await pickSlides(widget.lecture);
    if (!mounted || n == 0) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Added $n slide file${n == 1 ? '' : 's'}')));
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    await _rec.stop();
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Future<bool> _confirmStop() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Stop recording?'),
        content: const Text('The lecture so far will be saved. You can continue recording it later.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep recording')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Stop & save')),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final l = widget.lecture;
    final status = _error ?? _rec.error ?? (_starting ? 'Starting…' : _rec.paused ? 'Paused' : 'Recording · no internet needed');

    return PopScope(
      canPop: !_rec.recording,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmStop()) await _finish();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
        body: SafeArea(
          child: Column(children: [
            const Spacer(),
            Text(fmtDuration(_rec.elapsed),
                style: t.displayLarge?.copyWith(fontWeight: FontWeight.w300, fontFeatures: const [FontFeature.tabularFigures()])),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (_rec.recording && !_rec.paused) Icon(Icons.circle, size: 10, color: c.error),
              const SizedBox(width: 8),
              Flexible(
                child: Text(status,
                    textAlign: TextAlign.center,
                    style: t.bodyMedium?.copyWith(color: (_error ?? _rec.error) != null ? c.error : c.onSurfaceVariant)),
              ),
            ]),
            const SizedBox(height: 24),
            _LevelBar(level: _rec.paused ? 0 : _rec.level),
            const SizedBox(height: 8),
            Text('Lock the phone if you like: recording continues.',
                style: t.bodySmall?.copyWith(color: c.onSurfaceVariant)),
            const Spacer(),
            if (l.attachments.isNotEmpty)
              SizedBox(
                height: 84,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: l.attachments.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => AttachmentThumb(lecture: l, attachment: l.attachments[l.attachments.length - 1 - i]),
                ),
              ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.end, children: [
                _RoundAction(icon: Icons.photo_camera_outlined, label: 'Board photo', onTap: _rec.recording ? _boardPhoto : null),
                _RoundAction(
                  icon: _rec.paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  label: _rec.paused ? 'Resume' : 'Pause',
                  big: true,
                  onTap: !_rec.recording ? null : (_rec.paused ? _rec.resume : _rec.pause),
                ),
                _RoundAction(
                  icon: Icons.stop_rounded,
                  label: 'Finish',
                  danger: true,
                  onTap: _finishing || _starting ? null : _finish,
                ),
              ]),
            ),
            const SizedBox(height: 12),
            TextButton.icon(onPressed: _slides, icon: const Icon(Icons.slideshow_outlined), label: const Text('Add slides (PDF / images)')),
            const SizedBox(height: 12),
          ]),
        ),
      ),
    );
  }
}

class _LevelBar extends StatelessWidget {
  const _LevelBar({required this.level});
  final double level;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    const bars = 24;
    return SizedBox(
      height: 40,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(bars, (i) {
          final center = (i - bars / 2).abs() / (bars / 2);
          final h = 6 + 34 * level * (1 - center * 0.7);
          return AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            margin: const EdgeInsets.symmetric(horizontal: 2),
            width: 5,
            height: h,
            decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.35 + 0.65 * level), borderRadius: BorderRadius.circular(3)),
          );
        }),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({required this.icon, required this.label, required this.onTap, this.big = false, this.danger = false});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool big, danger;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final size = big ? 84.0 : 64.0;
    final bg = danger ? c.errorContainer : (big ? c.primary : c.secondaryContainer);
    final fg = danger ? c.onErrorContainer : (big ? c.onPrimary : c.onSecondaryContainer);
    return Opacity(
      opacity: onTap == null ? 0.4 : 1,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Material(
          color: bg,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: size, height: size, child: Icon(icon, color: fg, size: big ? 44 : 28)),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: Theme.of(context).textTheme.labelMedium),
      ]),
    );
  }
}
