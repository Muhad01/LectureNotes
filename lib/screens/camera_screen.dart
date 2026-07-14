import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

/// In-app camera for board photos. Using our own camera (instead of the phone's
/// camera app) keeps this app in front, so the recording never gets interrupted.
class BoardCameraScreen extends StatefulWidget {
  const BoardCameraScreen({super.key, required this.onCaptured});

  /// Called for each photo; the screen stays open so you can take several.
  final Future<void> Function(String path) onCaptured;

  @override
  State<BoardCameraScreen> createState() => _BoardCameraScreenState();
}
