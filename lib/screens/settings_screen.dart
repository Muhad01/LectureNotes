import 'package:flutter/material.dart';

import '../services/offline_transcriber.dart';
import '../services/settings.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final _key = TextEditingController(text: AppSettings.apiKey);
  late final _notesModel = TextEditingController(text: AppSettings.notesModel);
  late final _transcriptModel = TextEditingController(text: AppSettings.transcriptModel);
  bool _showKey = false;
  final Map<String, bool> _downloaded = {};
  String? _downloading;
  double _dlProgress = 0;

  @override
  void initState() {
    super.initState();
    _checkModels();
  }

  Future<void> _checkModels() async {
    for (final k in OfflineTranscriber.models.keys) {
      _downloaded[k] = await OfflineTranscriber.isDownloaded(k);
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    AppSettings.apiKey = _key.text;
    AppSettings.notesModel = _notesModel.text;
    AppSettings.transcriptModel = _transcriptModel.text;
    _key.dispose();
    _notesModel.dispose();
    _transcriptModel.dispose();
    super.dispose();
  }

  Future<void> _download(String k) async {
    setState(() {
      _downloading = k;
      _dlProgress = 0;
    });
    try {
      await OfflineTranscriber.download(k, (f) {
        if (mounted) setState(() => _dlProgress = f);
      });
      AppSettings.whisperModel = k;
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Download failed: $e')));
    } finally {
      _downloading = null;
      await _checkModels();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = Theme.of(context).colorScheme;
    Widget section(String s) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
          child: Text(s, style: t.titleSmall?.copyWith(color: c.primary, fontWeight: FontWeight.w700)),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 48), children: [
        section('Gemini (writes the notes, needs internet)'),
        TextField(
          controller: _key,
          obscureText: !_showKey,
          onChanged: (v) => AppSettings.apiKey = v,
          decoration: InputDecoration(
            labelText: 'Gemini API key',
            helperText: 'Free: open aistudio.google.com/apikey → Create API key → paste here',
            helperMaxLines: 2,
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
              icon: Icon(_showKey ? Icons.visibility_off : Icons.visibility),
              onPressed: () => setState(() => _showKey = !_showKey),
            ),
          ),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          // ignore: deprecated_member_use
          value: AppSettings.transcriptStyle,
          decoration: const InputDecoration(labelText: 'Transcript', border: OutlineInputBorder()),
          items: const [
            DropdownMenuItem(value: 'asSpoken', child: Text('As spoken (Roman Urdu + English)')),
            DropdownMenuItem(value: 'english', child: Text('Translate everything to English')),
          ],
          onChanged: (v) => AppSettings.transcriptStyle = v ?? 'asSpoken',
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          // ignore: deprecated_member_use
          value: AppSettings.notesLanguage,
          decoration: const InputDecoration(labelText: 'Notes language', border: OutlineInputBorder()),
          items: const [
            DropdownMenuItem(value: 'english', child: Text('English')),
            DropdownMenuItem(value: 'mixed', child: Text('Roman Urdu + English')),
          ],
          onChanged: (v) => AppSettings.notesLanguage = v ?? 'english',
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Advanced: model names'),
          children: [
            TextField(
              controller: _notesModel,
              onChanged: (v) => AppSettings.notesModel = v,
              decoration: const InputDecoration(labelText: 'Notes model', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _transcriptModel,
              onChanged: (v) => AppSettings.transcriptModel = v,
              decoration: const InputDecoration(
                labelText: 'Transcript model',
                helperText: 'Default gemini-flash-latest. Leave empty to reset.',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
        section('Offline transcription (on the phone)'),
        Text(
          'Turns speech into text with no internet. Download a model once on Wi-Fi. '
          'It is slower than real time on most phones and weaker on Urdu than Gemini, so it is a backup.',
          style: t.bodySmall?.copyWith(color: c.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        for (final e in OfflineTranscriber.models.entries)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
              child: Column(children: [
                Row(children: [
                  // ignore: deprecated_member_use
                  Radio<String>(
                    value: e.key,
                    // ignore: deprecated_member_use
                    groupValue: AppSettings.whisperModel,
                    // ignore: deprecated_member_use
                    onChanged: (_downloaded[e.key] ?? false) ? (v) => setState(() => AppSettings.whisperModel = v!) : null,
                  ),
                  Expanded(child: Text(e.value.label)),
                  if (_downloading == e.key)
                    const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  else if (_downloaded[e.key] ?? false)
                    TextButton(
                      onPressed: () async {
                        await OfflineTranscriber.deleteModel(e.key);
                        _checkModels();
                      },
                      child: const Text('Delete'),
                    )
                  else
                    TextButton(onPressed: _downloading == null ? () => _download(e.key) : null, child: const Text('Download')),
                ]),
                if (_downloading == e.key)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 0, 8),
                    child: LinearProgressIndicator(value: _dlProgress),
                  ),
              ]),
            ),
          ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          // ignore: deprecated_member_use
          value: AppSettings.whisperLanguage,
          decoration: const InputDecoration(labelText: 'Offline language', border: OutlineInputBorder()),
          items: const [
            DropdownMenuItem(value: 'auto', child: Text('Auto-detect (best for mixed)')),
            DropdownMenuItem(value: 'ur', child: Text('Urdu')),
            DropdownMenuItem(value: 'en', child: Text('English')),
          ],
          onChanged: (v) => AppSettings.whisperLanguage = v ?? 'auto',
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: AppSettings.useOfflineTranscript,
          onChanged: (v) => setState(() => AppSettings.useOfflineTranscript = v),
          title: const Text('Save mobile data'),
          subtitle: const Text('Make notes from the offline transcript instead of uploading the audio. '
              'Uses far less data, but the notes are only as good as the offline transcript.'),
        ),
      ]),
    );
  }
}
