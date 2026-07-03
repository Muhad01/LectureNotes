/// A file that has been uploaded to the Gemini Files API.
/// Gemini deletes uploads after 48 hours, so we reuse one only while it is fresh.
class RemoteFile {
  RemoteFile({required this.uri, required this.name, required this.mime, required this.uploadedAt});

  final String uri;
  final String name;
  final String mime;
  final int uploadedAt;

  bool get isFresh =>
      DateTime.now().millisecondsSinceEpoch - uploadedAt < const Duration(hours: 46).inMilliseconds;

  Map<String, dynamic> toJson() => {'uri': uri, 'name': name, 'mime': mime, 'uploadedAt': uploadedAt};

  static RemoteFile? fromJson(Object? j) {
    if (j is! Map) return null;
    return RemoteFile(
      uri: j['uri'] as String,
      name: j['name'] as String,
      mime: j['mime'] as String,
      uploadedAt: j['uploadedAt'] as int,
    );
  }
}

/// One chunk of the recording. Long lectures are split into ~10 minute WAV files
/// so a crash loses at most one chunk, and each chunk can be transcribed separately.
class AudioSegment {
  AudioSegment({required this.file, required this.startSec, required this.durationSec, this.transcript, this.remote});

  final String file;
  final int startSec;
  int durationSec;
  String? transcript;
  RemoteFile? remote;

  Map<String, dynamic> toJson() => {
        'file': file,
        'startSec': startSec,
        'durationSec': durationSec,
        'transcript': transcript,
        'remote': remote?.toJson(),
      };

  factory AudioSegment.fromJson(Map<String, dynamic> j) => AudioSegment(
        file: j['file'] as String,
        startSec: j['startSec'] as int,
        durationSec: j['durationSec'] as int,
        transcript: j['transcript'] as String?,
        remote: RemoteFile.fromJson(j['remote']),
      );
}

/// A board photo or a slides/handout file.
class Attachment {
  Attachment({required this.file, required this.kind, required this.mime, required this.addedAt, this.atSec, this.remote});

  final String file;

  /// 'board' (photo of the board or notes) or 'slides' (PDF or slide image).
  final String kind;
  final String mime;
  final int addedAt;

  /// Seconds into the lecture when the photo was taken (null if added afterwards).
  final int? atSec;
  RemoteFile? remote;

  bool get isImage => mime.startsWith('image/');

  Map<String, dynamic> toJson() => {
        'file': file,
        'kind': kind,
        'mime': mime,
        'addedAt': addedAt,
        'atSec': atSec,
        'remote': remote?.toJson(),
      };

  factory Attachment.fromJson(Map<String, dynamic> j) => Attachment(
        file: j['file'] as String,
        kind: j['kind'] as String,
        mime: j['mime'] as String,
        addedAt: j['addedAt'] as int,
        atSec: j['atSec'] as int?,
        remote: RemoteFile.fromJson(j['remote']),
      );
}
