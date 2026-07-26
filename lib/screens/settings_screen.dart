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
}
