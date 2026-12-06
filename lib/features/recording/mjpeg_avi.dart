import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

// A single MJPEG video stream needs a RIFF header, padded JPEG chunks and a seek index.
class MjpegAvi {
  MjpegAvi._(this._file, this.width, this.height, this.fps);
  final RandomAccessFile _file;
  final int width, height, fps;
  int _frameCount = 0;
  int _movieBytes = 0;
  int _largest = 0;
  Uint8List? _last;

  static Future<MjpegAvi> open(
    File file,
    int width,
    int height,
    int fps,
  ) async {
    final output = await file.open(mode: FileMode.write);
    final avi = MjpegAvi._(output, width, height, fps);
    try {
      await output.writeFrom(avi._header(0));
      return avi;
    } catch (_) {
      await output.close();
      rethrow;
    }
  }

  Future<void> frame(Uint8List jpeg, int slot) async {
    if (slot < _frameCount) return;
    await holdUntil(slot);
    await _append(jpeg);
    _last = jpeg;
  }

  // Repeat the last displayed frame when encoding takes longer than one frame interval.
  Future<void> holdUntil(int frameCount) async {
    final last = _last;
    if (last == null) return;
    while (_frameCount < frameCount) {
      await _append(last);
    }
  }

  Future<void> _append(Uint8List jpeg) async {
    if (_movieBytes + jpeg.length + (_frameCount + 1) * 16 + 512 >=
        0xffffffff) {
      throw const FileSystemException(
        'Recording reached the AVI file size limit',
      );
    }
    final chunk = _chunk('00dc', jpeg);
    await _file.writeFrom(chunk);
    _frameCount++;
    _movieBytes += chunk.length;
    if (_largest < jpeg.length) _largest = jpeg.length;
  }

  Future<void> finish() async {
    final end = _header(0).length + _movieBytes;
    await _file.truncate(end);
    await _file.setPosition(end);
    await _file.flush();
    final input = await File(_file.path).open();
    try {
      await _file.writeFrom([
        ...ascii.encode('idx1'),
        ..._words([_frameCount * 16]),
      ]);
      final block = ByteData(16 * 1024);
      int offset = 4;
      for (int i = 0; i < _frameCount; i++) {
        await input.setPosition(220 + offset);
        final chunk = await input.read(8);
        if (chunk.length != 8)
          throw const FormatException('Incomplete AVI frame');
        final size = ByteData.sublistView(chunk).getUint32(4, Endian.little);
        final at = i % 1024 * 16;
        block.setUint32(at, 0x30306463); // 00dc
        block.setUint32(at + 4, 0x10, Endian.little);
        block.setUint32(at + 8, offset, Endian.little);
        block.setUint32(at + 12, size, Endian.little);
        offset += 8 + size + (size & 1);
        if (at + 16 == block.lengthInBytes || i == _frameCount - 1) {
          await _file.writeFrom(block.buffer.asUint8List(0, at + 16));
        }
      }
    } finally {
      await input.close();
    }
    final length = await _file.position();
    await _file.setPosition(0);
    await _file.writeFrom(_header(length - 8));
    await _file.flush();
  }

  Future<void> close() => _file.close();

  Uint8List _header(int riffSize) {
    final count = _frameCount;
    final avih = _words([
      1000000 ~/ fps,
      _largest * fps,
      0,
      0x10,
      count,
      0,
      1,
      _largest,
      width,
      height,
      0,
      0,
      0,
      0,
    ]);
    final strh = BytesBuilder()
      ..add(ascii.encode('vidsMJPG'))
      ..add(
        _words([
          0,
          0,
          0,
          1,
          fps,
          0,
          count,
          _largest,
          0xffffffff,
          0,
          0,
          width | (height << 16),
        ]),
      );
    final strf = BytesBuilder()
      ..add(_words([40, width, height, 1 | (24 << 16)]))
      ..add(ascii.encode('MJPG'))
      ..add(_words([width * height * 3, 0, 0, 0, 0]));
    final streams = _list('strl', [
      _chunk('strh', strh.takeBytes()),
      _chunk('strf', strf.takeBytes()),
    ]);
    final header = BytesBuilder()
      ..add(ascii.encode('RIFF'))
      ..add(_words([riffSize]))
      ..add(ascii.encode('AVI '))
      ..add(_list('hdrl', [_chunk('avih', avih), streams]))
      ..add(ascii.encode('LIST'))
      ..add(_words([4 + _movieBytes]))
      ..add(ascii.encode('movi'));
    return header.takeBytes();
  }
}

Uint8List _words(List<int> values) {
  final data = ByteData(values.length * 4);
  for (int i = 0; i < values.length; i++) {
    data.setUint32(i * 4, values[i], Endian.little);
  }
  return data.buffer.asUint8List();
}

Uint8List _chunk(String id, Uint8List bytes) =>
    (BytesBuilder(copy: false)
          ..add(ascii.encode(id))
          ..add(_words([bytes.length]))
          ..add(bytes)
          ..add(bytes.length.isOdd ? [0] : const []))
        .takeBytes();

Uint8List _list(String type, List<Uint8List> chunks) {
  final data = BytesBuilder(copy: false)..add(ascii.encode(type));
  for (final chunk in chunks) {
    data.add(chunk);
  }
  return _chunk('LIST', data.takeBytes());
}

// Our stage encoder writes this fixed AVI layout. Read one index entry and JPEG at a time.
class StageAviSource {
  StageAviSource._(
    this.file,
    this._storedFrames,
    this._index,
    this.sourceFps,
    this._playbackFps, [
    this.phase = 0,
  ]);
  final File file;
  final int _storedFrames, _index, sourceFps, _playbackFps;
  final int phase;

  StageAviSource withPhase(int value) {
    if (value != 0 && value != _playbackFps % sourceFps) {
      throw const FormatException('Invalid clip sampling phase');
    }
    return value == phase
        ? this
        : StageAviSource._(
            file,
            _storedFrames,
            _index,
            sourceFps,
            _playbackFps,
            value,
          );
  }

  int storedFrameAt(int frame) => (frame * sourceFps + phase) ~/ _playbackFps;
  int get frameCount => playbackBoundary(_storedFrames);
  // A source frame first appears at the next presentation tick at or after its timestamp.
  int playbackBoundary(int sourceFrame) =>
      (sourceFrame * _playbackFps + sourceFps - 1 - phase) ~/ sourceFps;

  static Future<StageAviSource> inspect(
    File file,
    int width,
    int height,
    int fps, {
    bool allowLegacy20 = false,
  }) async {
    final input = await file.open();
    try {
      final header = await input.read(224);
      if (header.length != 224)
        throw const FormatException('Incomplete AVI header');
      final data = ByteData.sublistView(header);
      int word(int p) => data.getUint32(p, Endian.little);
      bool tag(int p, String id) =>
          data.getUint32(p) ==
          ByteData.sublistView(ascii.encode(id)).getUint32(0);
      final frameCount = word(48);
      final index = 220 + word(216);
      final length = await input.length();
      if (!tag(0, 'RIFF') ||
          word(4) + 8 != length ||
          !tag(8, 'AVI ') ||
          !tag(108, 'vids') ||
          !tag(112, 'MJPG') ||
          word(64) != width ||
          word(68) != height ||
          word(128) != 1 ||
          (word(132) != fps && !(allowLegacy20 && word(132) == 20)) ||
          word(140) != frameCount ||
          frameCount < 1 ||
          !tag(220, 'movi') ||
          index < 224 ||
          index + 8 + frameCount * 16 != length) {
        throw const FormatException('Incompatible stage recording');
      }
      await input.setPosition(index);
      final idx = ByteData.sublistView(await input.read(8));
      if (idx.getUint32(0) != 0x69647831 ||
          idx.getUint32(4, Endian.little) != frameCount * 16) {
        throw const FormatException('Invalid AVI seek index');
      }
      return StageAviSource._(file, frameCount, index, word(132), fps);
    } finally {
      await input.close();
    }
  }

  Future<Uint8List> readFrame(RandomAccessFile input, int frame) async {
    RangeError.checkValidIndex(frame, this, 'frame', frameCount);
    final storedFrame = storedFrameAt(frame);
    await input.setPosition(_index + 8 + storedFrame * 16);
    final raw = await input.read(16);
    if (raw.length != 16)
      throw const FormatException('Incomplete AVI seek index');
    final entry = ByteData.sublistView(raw);
    final pos = 220 + entry.getUint32(8, Endian.little);
    final size = entry.getUint32(12, Endian.little);
    if (entry.getUint32(0) != 0x30306463 ||
        pos < 224 ||
        size < 4 ||
        size > 4 * 1024 * 1024 ||
        pos + 8 + size > _index) {
      throw const FormatException('Invalid AVI frame reference');
    }
    await input.setPosition(pos);
    final chunk = await input.read(8 + size);
    if (chunk.length != 8 + size ||
        ByteData.sublistView(chunk).getUint32(0) != 0x30306463 ||
        ByteData.sublistView(chunk).getUint32(4, Endian.little) != size ||
        chunk[8] != 0xff ||
        chunk[9] != 0xd8 ||
        chunk[chunk.length - 2] != 0xff ||
        chunk.last != 0xd9) {
      throw const FormatException('Incomplete AVI frame');
    }
    return Uint8List.sublistView(chunk, 8);
  }
}
