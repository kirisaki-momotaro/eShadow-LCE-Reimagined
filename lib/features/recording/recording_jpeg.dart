import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:image/image.dart' as img;

typedef _NativeJpeg = Int32 Function(
  Pointer<Uint8>,
  Int32,
  Int32,
  Pointer<Uint8>,
  Int32,
);
typedef _Encode = int Function(Pointer<Uint8>, int, int, Pointer<Uint8>, int);

_Encode? _openEncoder() {
  final dir = File(Platform.resolvedExecutable).parent.path;
  final lib = File(
    Platform.isWindows
        ? '$dir/eshadow_jpeg.dll'
        : '$dir/lib/libeshadow_jpeg.so',
  );
  // Flutter widget tests run in flutter_tester, outside the installed desktop bundle.
  if (!lib.existsSync()) return null;
  return DynamicLibrary.open(lib.path)
      .lookupFunction<_NativeJpeg, _Encode>('eshadow_jpeg');
}

final _nativeEncode = _openEncoder();

Uint8List encodeRecordingJpeg((Uint8List, int, int) frame) {
  final (rgba, width, height) = frame;
  if (rgba.length != width * height * 4)
    throw ArgumentError('Invalid RGBA frame size');
  final encode = _nativeEncode;
  if (encode == null) {
    return img.encodeJpg(
      img.Image.fromBytes(
        width: width,
        height: height,
        bytes: rgba.buffer,
        bytesOffset: rgba.offsetInBytes,
        numChannels: 4,
        order: img.ChannelOrder.rgba,
      ),
      quality: 85,
    );
  }
  // The encoder writes to bounded caller-owned storage, including on failure.
  final capacity = rgba.length + 4096;
  final memory = malloc<Uint8>(rgba.length + capacity);
  try {
    memory.asTypedList(rgba.length).setAll(0, rgba);
    final output = memory + rgba.length;
    final size = encode(memory, width, height, output, capacity);
    if (size <= 0) throw StateError('Could not encode the stage frame');
    return Uint8List.fromList(output.asTypedList(size));
  } finally {
    malloc.free(memory);
  }
}
