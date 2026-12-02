// STAGE 3: full-screen camera using the official `camera` package.
// Returns the photo as bytes (Uint8List) with Navigator.pop,
// or null if the user closes it.
import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import 'theme.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  /// Opens the camera and returns the photo bytes (or null).
  static Future<Uint8List?> takePhoto(BuildContext context) => Navigator.of(
    context,
  ).push<Uint8List>(MaterialPageRoute(builder: (_) => const CameraScreen()));

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  List<CameraDescription> _cameras = [];
  CameraController? _controller;
  int _index = 0; // which camera (back / front)
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start(0);
  }

  Future<void> _cameraWork = Future<void>.value();
  int _generation = 0;
  bool _initializing = false;

  // Wait for the previous controller to close before opening another one.
  void _start(int index) {
    final generation = ++_generation;
    final old = _controller;
    setState(() {
      _error = null;
      _controller = null;
      _initializing = true;
    });

    _cameraWork = _cameraWork.then((_) async {
      CameraController? pending;
      try {
        await old?.dispose();
        if (!mounted || generation != _generation) return;
        if (_cameras.isEmpty) {
          _cameras = await availableCameras();
          if (!mounted || generation != _generation) return;
          if (_cameras.isEmpty) {
            setState(() => _error = 'No camera found on this device.');
            return;
          }
          final back = _cameras.indexWhere(
            (camera) => camera.lensDirection == CameraLensDirection.back,
          );
          if (back >= 0) index = back;
        }

        final controller = CameraController(
          _cameras[index],
          ResolutionPreset.high,
          enableAudio: false,
          imageFormatGroup: ImageFormatGroup.jpeg,
        );
        pending = controller;
        await controller.initialize();
        if (!mounted || generation != _generation) return;
        setState(() {
          _index = index;
          _controller = controller;
        });
        pending = null;
      } on CameraException catch (error) {
        if (!mounted || generation != _generation) return;
        setState(() {
          _error = error.code.startsWith('CameraAccess')
              ? 'Camera access is unavailable. Check permissions in Settings.'
              : 'Camera error: ${error.description ?? error.code}';
        });
      } finally {
        await pending?.dispose();
        if (mounted && generation == _generation) {
          setState(() => _initializing = false);
        }
      }
    });
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null || _busy) return;
    setState(() => _busy = true);
    try {
      final photo = await controller.takePicture();
      final bytes = await photo.readAsBytes();
      try {
        await File(photo.path).delete();
      } on FileSystemException {
        // The plugin may have removed its temporary file already.
      }
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context, bytes);
      }
    } on CameraException catch (error) {
      if (mounted) {
        setState(
          () => _error =
              'Could not take photo: ${error.description ?? error.code}',
        );
      }
    } on FileSystemException {
      if (mounted)
        setState(() => _error = 'Could not read the captured photo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _release() {
    ++_generation;
    final controller = _controller;
    _controller = null;
    _initializing = false;
    _cameraWork = _cameraWork.then((_) async {
      await controller?.dispose();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        (state == AppLifecycleState.inactive && _controller != null)) {
      setState(_release);
    } else if (state == AppLifecycleState.resumed &&
        _controller == null &&
        !_initializing &&
        _error == null) {
      _start(_index);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 14, bottom: 12),
              child: Eyebrow('Frame your whole fit', color: Colors.white70),
            ),
            Expanded(
              child: Center(
                child: _error != null
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                              ),
                              onPressed: _initializing
                                  ? null
                                  : () => _start(_index),
                              child: const Text('Retry camera'),
                            ),
                          ],
                        ),
                      )
                    : (c == null || !c.value.isInitialized)
                    ? const CircularProgressIndicator()
                    : Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: CameraPreview(c),
                        ),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    tooltip: 'Close',
                    iconSize: 32,
                    color: Colors.white,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                  // Shutter button
                  GestureDetector(
                    onTap: _capture,
                    child: Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                      ),
                      padding: const EdgeInsets.all(5),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _busy ? Colors.white38 : Colors.white,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Switch camera',
                    iconSize: 32,
                    color: Colors.white,
                    icon: const Icon(Icons.cameraswitch),
                    onPressed: _cameras.length < 2 || _busy || _initializing
                        ? null
                        : () => _start((_index + 1) % _cameras.length),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
