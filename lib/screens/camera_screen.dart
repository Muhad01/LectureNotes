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

class _BoardCameraScreenState extends State<BoardCameraScreen> with WidgetsBindingObserver {
  CameraController? _c;
  String? _error;
  bool _busy = false;
  int _count = 0;
  String? _lastPath;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  Future<void> _init() async {
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) throw CameraException('none', 'No camera found on this phone.');
      final back = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cams.first);
      final c = CameraController(back, ResolutionPreset.veryHigh, enableAudio: false);
      await c.initialize();
      try {
        await c.setFlashMode(FlashMode.off);
      } catch (_) {}
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _c = c;
        _error = null;
      });
    } on CameraException catch (e) {
      if (mounted) {
        setState(() => _error = e.code == 'CameraAccessDenied'
            ? 'Camera permission denied. Allow it in Android Settings → Apps → Lecture Notes.'
            : (e.description ?? e.code));
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _c;
    if (state == AppLifecycleState.inactive && c != null) {
      _c = null;
      c.dispose();
    } else if (state == AppLifecycleState.resumed && _c == null) {
      _init();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c?.dispose();
    super.dispose();
  }

  Future<void> _shoot() async {
    final c = _c;
    if (c == null || _busy || !c.value.isInitialized) return;
    setState(() => _busy = true);
    try {
      final x = await c.takePicture();
      await widget.onCaptured(x.path);
      if (mounted) {
        setState(() {
          _count++;
          _lastPath = x.path;
        });
      }
    } on CameraException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not take photo: ${e.description ?? e.code}')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(_count == 0 ? 'Board photo' : '$_count saved'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done', style: TextStyle(color: Colors.white, fontSize: 16)),
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: Center(
            child: _error != null
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_error!, style: const TextStyle(color: Colors.white), textAlign: TextAlign.center),
                  )
                : c == null
                    ? const CircularProgressIndicator()
                    : CameraPreview(c),
          ),
        ),
        Container(
          color: Colors.black,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            SizedBox(
              width: 56,
              height: 56,
              child: _lastPath == null
                  ? null
                  : ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.file(File(_lastPath!), fit: BoxFit.cover)),
            ),
            GestureDetector(
              onTap: _shoot,
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4)),
                padding: const EdgeInsets.all(5),
                child: DecoratedBox(
                  decoration: BoxDecoration(shape: BoxShape.circle, color: _busy ? Colors.white38 : Colors.white),
                ),
              ),
            ),
            const SizedBox(width: 56, child: Icon(Icons.mic, color: Colors.redAccent)),
          ]),
        ),
      ]),
    );
  }
}
