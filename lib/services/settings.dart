import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  static late SharedPreferences _p;

  static Future<void> init() async => _p = await SharedPreferences.getInstance();

  /// Free key from https://aistudio.google.com/apikey
  static String get apiKey => _p.getString('apiKey') ?? '';
  static set apiKey(String v) => _p.setString('apiKey', v.trim());

  /// "gemini-flash-latest" always points at Google's newest Flash model.
  static const defaultModel = 'gemini-flash-latest';
  static String get notesModel => _p.getString('notesModel') ?? defaultModel;
  static set notesModel(String v) => _p.setString('notesModel', v.trim().isEmpty ? defaultModel : v.trim());
  static String get transcriptModel => _p.getString('transcriptModel') ?? defaultModel;
  static set transcriptModel(String v) =>
      _p.setString('transcriptModel', v.trim().isEmpty ? defaultModel : v.trim());

  /// 'asSpoken' = Roman Urdu + English exactly as said, 'english' = translate Urdu to English.
  static String get transcriptStyle => _p.getString('transcriptStyle') ?? 'asSpoken';
  static set transcriptStyle(String v) => _p.setString('transcriptStyle', v);

  /// 'english' or 'mixed' (Roman Urdu + English).
  static String get notesLanguage => _p.getString('notesLanguage') ?? 'english';
  static set notesLanguage(String v) => _p.setString('notesLanguage', v);

  /// Offline Whisper model: 'small' (better Urdu) or 'base' (faster).
  static String get whisperModel => _p.getString('whisperModel') ?? 'small';
  static set whisperModel(String v) => _p.setString('whisperModel', v);

  /// 'auto', 'ur' or 'en'
  static String get whisperLanguage => _p.getString('whisperLanguage') ?? 'auto';
  static set whisperLanguage(String v) => _p.setString('whisperLanguage', v);

  /// Build notes from the offline transcript instead of uploading audio (saves mobile data).
  static bool get useOfflineTranscript => _p.getBool('useOfflineTranscript') ?? false;
  static set useOfflineTranscript(bool v) => _p.setBool('useOfflineTranscript', v);

  static String get lastCourse => _p.getString('lastCourse') ?? '';
  static set lastCourse(String v) => _p.setString('lastCourse', v);
}
