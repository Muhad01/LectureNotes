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
class GeminiClient {
  GeminiClient(this.apiKey);

  final String apiKey;
  final http.Client _http = http.Client();
  static const _base = 'https://generativelanguage.googleapis.com';

  void close() => _http.close();

  static Map<String, dynamic> text(String t) => {'text': t};
  static Map<String, dynamic> file(RemoteFile f) => {
        'file_data': {'mime_type': f.mime, 'file_uri': f.uri}
      };

  /// Resumable upload, streamed from disk so a 100 MB recording never sits in memory.
  Future<RemoteFile> upload(File f, String mime,
      {required String displayName, void Function(double fraction)? onProgress}) async {
    final length = await f.length();
    final start = await _retry(() => _http.post(
          Uri.parse('$_base/upload/v1beta/files'),
          headers: {
            'x-goog-api-key': apiKey,
            'X-Goog-Upload-Protocol': 'resumable',
            'X-Goog-Upload-Command': 'start',
            'X-Goog-Upload-Header-Content-Length': '$length',
            'X-Goog-Upload-Header-Content-Type': mime,
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'file': {'display_name': displayName}
          }),
        ));
    _check(start);
    final uploadUrl = start.headers['x-goog-upload-url'];
    if (uploadUrl == null) throw GeminiException('Upload failed: Google did not return an upload address.');

    final req = http.StreamedRequest('POST', Uri.parse(uploadUrl))
      ..headers.addAll({'X-Goog-Upload-Offset': '0', 'X-Goog-Upload-Command': 'upload, finalize'})
      ..contentLength = length;
    var sent = 0;
    f.openRead().listen(
      (chunk) {
        sent += chunk.length;
        onProgress?.call(sent / length);
        req.sink.add(chunk);
      },
      onDone: req.sink.close,
      onError: (Object e, StackTrace st) => req.sink.addError(e, st),
      cancelOnError: true,
    );
    final resp = await http.Response.fromStream(await _http.send(req));
    _check(resp);

    final info = (jsonDecode(resp.body) as Map<String, dynamic>)['file'] as Map<String, dynamic>;
    final remote = RemoteFile(
      uri: info['uri'] as String,
      name: info['name'] as String,
      mime: mime,
      uploadedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await _waitUntilActive(remote.name, info['state'] as String?);
    return remote;
  }

  /// Audio and PDFs are processed by Google before they can be used.
  Future<void> _waitUntilActive(String name, String? state) async {
    var s = state;
    var tries = 0;
    while (s == 'PROCESSING') {
      if (++tries > 200) throw GeminiException('Google is taking too long to process the file. Try again later.');
      await Future<void>.delayed(const Duration(seconds: 3));
      final r = await _retry(() => _http.get(Uri.parse('$_base/v1beta/$name'), headers: {'x-goog-api-key': apiKey}));
      _check(r);
      s = (jsonDecode(r.body) as Map<String, dynamic>)['state'] as String?;
    }
    if (s == 'FAILED') throw GeminiException('Google could not process one of the files.');
  }

  Future<String> generate(String model, List<Map<String, dynamic>> parts,
      {double temperature = 0.3, int maxOutputTokens = 32768}) async {
    final r = await _retry(() => _http.post(
          Uri.parse('$_base/v1beta/models/$model:generateContent'),
          headers: {'x-goog-api-key': apiKey, 'Content-Type': 'application/json'},
          body: jsonEncode({
            'contents': [
              {'role': 'user', 'parts': parts}
            ],
            'generationConfig': {'temperature': temperature, 'maxOutputTokens': maxOutputTokens},
          }),
        ));
    _check(r);

    final data = jsonDecode(r.body) as Map<String, dynamic>;
    final candidates = data['candidates'] as List?;
    if (candidates == null || candidates.isEmpty) {
      final reason = (data['promptFeedback'] as Map?)?['blockReason'];
      throw GeminiException('Gemini returned no answer${reason != null ? ' (blocked: $reason)' : ''}.');
    }
    final c = candidates.first as Map<String, dynamic>;
    final outParts = ((c['content'] as Map?)?['parts'] as List?) ?? const [];
    final out = outParts
        .whereType<Map>()
        .where((p) => p['thought'] != true)
        .map((p) => p['text'])
        .whereType<String>()
        .join();
    if (out.trim().isEmpty) throw GeminiException('Gemini returned an empty answer (${c['finishReason']}).');
    if (c['finishReason'] == 'MAX_TOKENS') {
      return '$out\n\n_[Cut off here: the answer hit Gemini\'s length limit.]_';
    }
    return out;
  }

  Future<http.Response> _retry(Future<http.Response> Function() call) async {
    const waits = [Duration(seconds: 3), Duration(seconds: 10), Duration(seconds: 30)];
    for (var i = 0;; i++) {
      try {
        final r = await call();
        if ((r.statusCode == 429 || r.statusCode >= 500) && i < waits.length) {
          await Future<void>.delayed(waits[i]);
          continue;
        }
        return r;
      } on SocketException {
        if (i < waits.length) {
          await Future<void>.delayed(waits[i]);
          continue;
        }
        throw GeminiException('No internet connection. Connect to Wi-Fi and try again.');
      } on http.ClientException {
        if (i < waits.length) {
          await Future<void>.delayed(waits[i]);
          continue;
        }
        throw GeminiException('Network error. Check your connection and try again.');
      }
    }
  }

  void _check(http.Response r) {
    if (r.statusCode >= 200 && r.statusCode < 300) return;
    String msg;
    try {
      msg = ((jsonDecode(r.body) as Map)['error'] as Map)['message'] as String;
    } catch (_) {
      msg = r.body.length > 300 ? r.body.substring(0, 300) : r.body;
    }
    if (r.statusCode == 400 && msg.toLowerCase().contains('api key')) {
      msg = 'Your Gemini API key is not valid. Check it in Settings.';
    } else if (r.statusCode == 429) {
      msg = 'Gemini free-tier limit reached. Wait a minute (or until tomorrow if it is the daily limit) '
          'and tap Generate again. Finished parts are saved, so it continues where it stopped.\n\n$msg';
    } else if (r.statusCode == 404) {
      msg = 'Model not found. Check the model name in Settings.\n\n$msg';
    }
    throw GeminiException(msg, r.statusCode);
  }
}
