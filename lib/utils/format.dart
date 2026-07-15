String _two(int n) => n.toString().padLeft(2, '0');

/// 75 -> "01:15", 3725 -> "1:02:05"
String fmtDuration(int totalSec) {
  final h = totalSec ~/ 3600;
  final m = (totalSec % 3600) ~/ 60;
  final s = totalSec % 60;
  return h > 0 ? '$h:${_two(m)}:${_two(s)}' : '${_two(m)}:${_two(s)}';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String fmtDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}, ${_two(d.hour)}:${_two(d.minute)}';

String fmtShortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

/// Rough size of a 16 kHz mono 16-bit WAV.
String fmtAudioSize(int seconds) {
  final mb = seconds * 32000 / 1e6;
  return mb < 1 ? '<1 MB' : '${mb.round()} MB';
}
