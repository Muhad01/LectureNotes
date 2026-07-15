import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/lecture.dart';
import '../services/storage.dart';
import '../utils/format.dart';

/// Pick slide files (PDF or images). PowerPoint isn't readable by Gemini, so export it as PDF first.
Future<int> pickSlides(Lecture l) async {
  final res = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg', 'webp'],
    allowMultiple: true,
  );
  if (res == null) return 0;
  var n = 0;
  for (final f in res.files) {
    final path = f.path;
    if (path == null) continue;
    await LectureStore.importFile(l, path, kind: 'slides');
    n++;
  }
  return n;
}

/// Pick photos already in the gallery (e.g. a friend's board pictures).
Future<int> pickGalleryPhotos(Lecture l) async {
  final xs = await ImagePicker().pickMultiImage(imageQuality: 85, maxWidth: 2400);
  for (final x in xs) {
    await LectureStore.importFile(l, x.path, kind: 'board');
  }
  return xs.length;
}

class AttachmentThumb extends StatelessWidget {
  const AttachmentThumb({super.key, required this.lecture, required this.attachment, this.size = 84, this.onLongPress});

  final Lecture lecture;
  final Attachment attachment;
  final double size;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final a = attachment;
    final label = a.kind == 'slides' ? 'Slides' : (a.atSec != null ? fmtDuration(a.atSec!) : 'Photo');
    return GestureDetector(
      onLongPress: onLongPress,
      onTap: a.isImage
          ? () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => Scaffold(
                  backgroundColor: Colors.black,
                  appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: Text(label)),
                  body: InteractiveViewer(
                    maxScale: 6,
                    child: Center(child: Image.file(LectureStore.fileOf(lecture, a.file))),
                  ),
                ),
              ))
          : null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(fit: StackFit.expand, children: [
            if (a.isImage)
              Image.file(
                File(LectureStore.fileOf(lecture, a.file).path),
                fit: BoxFit.cover,
                cacheWidth: (size * 3).round(),
                errorBuilder: (_, __, ___) => ColoredBox(color: c.surfaceContainerHighest),
              )
            else
              ColoredBox(
                color: c.secondaryContainer,
                child: Icon(Icons.picture_as_pdf_outlined, size: size * 0.4, color: c.onSecondaryContainer),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 3),
                color: Colors.black54,
                child: Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 11)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
