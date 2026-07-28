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
