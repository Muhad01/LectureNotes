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
