import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

/// If the app was killed mid-recording, the WAV header still says "0 bytes of audio".
/// This rewrites the RIFF and data sizes from the real file length so the audio is usable.
/// Returns the number of audio data bytes (0 if the file is missing or not a WAV).
Future<int> repairWav(File file) async {
  if (!await file.exists()) return 0;
  final raf = await file.open(mode: FileMode.append); // read + write
  try {
    final len = await raf.length();
    if (len < 44) return 0;
    await raf.setPosition(0);
    final head = Uint8List.fromList(await raf.read(min(len, 1024)));
    final bd = ByteData.sublistView(head);
    String id(int at) => String.fromCharCodes(head.sublist(at, at + 4));
    if (id(0) != 'RIFF' || id(8) != 'WAVE') return 0;

    var pos = 12;
    while (pos + 8 <= head.length) {
      final chunkId = id(pos);
      final size = bd.getUint32(pos + 4, Endian.little);
      if (chunkId == 'data') {
        final dataStart = pos + 8;
        final realData = len - dataStart;
        if (size != realData) {
          final fix = ByteData(4)..setUint32(0, realData, Endian.little);
          await raf.setPosition(pos + 4);
          await raf.writeFrom(fix.buffer.asUint8List());
          final riff = ByteData(4)..setUint32(0, len - 8, Endian.little);
          await raf.setPosition(4);
          await raf.writeFrom(riff.buffer.asUint8List());
        }
        return realData;
      }
      pos += 8 + size + (size.isOdd ? 1 : 0);
    }
    return 0;
  } finally {
    await raf.close();
  }
}
