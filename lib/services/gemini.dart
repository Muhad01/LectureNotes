import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/lecture.dart';

class GeminiException implements Exception {
  GeminiException(this.message, [this.status]);
  final String message;
  final int? status;
  @override
  String toString() => message;
}

/// Minimal Gemini REST client: Files API upload + generateContent.
