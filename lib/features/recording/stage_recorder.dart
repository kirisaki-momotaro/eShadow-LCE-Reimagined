import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'mjpeg_avi.dart';
import 'recording_jpeg.dart';

class StageRecorder extends ChangeNotifier {
  static const width = 960;
  static const height = 540;
  static const fps = 30;

  // A null frame means the canvas still shows its previous revision.
  Future<Uint8List?> Function(bool force)? captureStage;
  final _clock = Stopwatch();
  Timer? _timer;
  Directory? _directory;
  MjpegAvi? _writer;
  Future<void>? _pending;
  File? _finished;
  bool _busy = false, _disposed = false;
  Object? error;

  bool get isRecording => _clock.isRunning;
  bool get isSaving => _busy;
  bool get hasUnsavedRecording => _finished != null;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<void> start() async {
    if (_busy || isRecording || hasUnsavedRecording || captureStage == null) {
      throw StateError('The stage is unavailable for recording');
    }
    _busy = true;
    error = null;
    _changed();
    try {
      _directory = await Directory.systemTemp.createTemp('eshadow-recording-');
      _writer = await MjpegAvi.open(_temporaryFile, width, height, fps);
      await _frame(0, force: true);
      if (_disposed) return;
      _clock
        ..reset()
        ..start();
      _schedule(1);
    } catch (e) {
      error = e;
      await _cleanup();
      rethrow;
    } finally {
      _busy = false;
      if (_disposed) await _cleanup();
      _changed();
    }
  }

  File get _temporaryFile => File('${_directory!.path}/stage.avi');

  void _schedule(int nextSlot) {
    final deadline = (nextSlot * 1000000 + fps - 1) ~/ fps;
    _timer = Timer(
      Duration(microseconds: deadline - _clock.elapsedMicroseconds),
      () {
        final current = _clock.elapsedMicroseconds * fps ~/ 1000000;
        final slot = current < nextSlot ? nextSlot : current;
        _pending = _frame(slot)
            .catchError((Object e) {
              error = e;
            })
            .whenComplete(() {
              _pending = null;
              if (!isRecording) return;
              if (error != null) {
                unawaited(stop().then<void>((_) {}, onError: (Object _) {}));
              } else {
                // A slow frame resumes at the nearest wall-clock slot without queuing raw frames.
                _schedule(slot + 1);
              }
            });
      },
    );
  }

  Future<void> _frame(int slot, {bool force = false}) async {
    final capture = captureStage;
    if (capture == null) throw StateError('The stage has closed');
    final pixels = await capture(force);
    if (pixels == null) {
      if (force) throw StateError('The stage has no initial frame');
      await _writer!.holdUntil(slot + 1);
    } else {
      final jpeg = await compute(encodeRecordingJpeg, (pixels, width, height));
      await _writer!.frame(jpeg, slot);
    }
  }

  Future<File?> stop() async {
    if (!isRecording) return _finished;
    _clock.stop();
    _timer?.cancel();
    _busy = true;
    _changed();
    try {
      await _pending;
      if (error == null) {
        final frames = (_clock.elapsedMicroseconds * fps + 999999) ~/ 1000000;
        try {
          await _writer!.holdUntil(frames);
        } catch (e) {
          error = e;
        }
      }
      // A late capture or size-limit failure still leaves the earlier frames playable.
      await _writer!.finish();
      await _writer!.close();
      _writer = null;
      return _finished = _temporaryFile;
    } catch (e) {
      error = e;
      await _cleanup();
      rethrow;
    } finally {
      _busy = false;
      if (_disposed) await _cleanup();
      _changed();
    }
  }

  Future<void> saveTo(String path) async {
    final source = _finished;
    if (_busy || source == null) throw StateError('No finished recording');
    _busy = true;
    error = null;
    _changed();
    Directory? staging;
    try {
      final destination = File(path);
      staging = await destination.parent.createTemp('.eshadow-export-');
      final copy = await source.copy('${staging.path}/stage.avi');
      // Publish only after the entire recording has been copied to the destination volume.
      await copy.rename(destination.path);
      await _cleanup();
    } catch (e) {
      error = e;
      rethrow;
    } finally {
      if (staging != null) await _removeDirectory(staging);
      _busy = false;
      if (_disposed) await _cleanup();
      _changed();
    }
  }

  Future<void> discard() async {
    if (_busy || isRecording) throw StateError('Recording is active');
    _busy = true;
    try {
      await _cleanup();
      error = null;
    } finally {
      _busy = false;
      _changed();
    }
  }

  Future<void> _cleanup() async {
    final writer = _writer;
    _writer = null;
    try {
      await writer?.close();
    } finally {
      _finished = null;
      final directory = _directory;
      _directory = null;
      if (directory != null) await _removeDirectory(directory);
    }
  }

  static Future<void> _removeDirectory(Directory directory) async {
    try {
      await directory.delete(recursive: true);
    } on PathNotFoundException {
      /* Already removed. */
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _clock.stop();
    if (!_busy)
      unawaited((_pending ?? Future<void>.value()).then((_) => _cleanup()));
    super.dispose();
  }
}
