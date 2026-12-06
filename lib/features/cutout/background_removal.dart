import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:onnxruntime/onnxruntime.dart';

import '../../desktop_assets.dart';

enum CutoutDependency { model, runtime }

class CutoutDependencyException implements Exception {
  const CutoutDependencyException(this.dependency, this.cause);
  final CutoutDependency dependency;
  final Object cause;

  @override
  String toString() => 'Background removal ${dependency.name}: $cause';
}

const _modelAsset = 'assets/u2netp.onnx';

Future<Uint8List> removeBackground(Uint8List encoded) async {
  final Uint8List model;
  try {
    model = Uint8List.sublistView(await desktopAssets.load(_modelAsset));
  } catch (error) {
    throw CutoutDependencyException(CutoutDependency.model, error);
  }
  return Isolate.run(() => _cutout(encoded, model));
}

const _side = 320;

Uint8List _cutout(Uint8List encoded, Uint8List model) {
  final decoded = img.decodeImage(encoded);
  if (decoded == null) throw const FormatException('Unsupported image');
  final original = img
      .bakeOrientation(decoded)
      .convert(format: img.Format.uint8, numChannels: 4, noAnimation: true);
  final resized = img.copyResize(
    original,
    width: _side,
    height: _side,
    interpolation: img.Interpolation.linear,
  );
  // U²-Net expects planar RGB normalized by the brightest input channel and ImageNet statistics.
  double peak = 1;
  for (final p in resized) {
    peak = math.max(peak, math.max(p.r, math.max(p.g, p.b)).toDouble());
  }
  const plane = _side * _side;
  final data = Float32List(plane * 3);
  for (final p in resized) {
    final i = p.y * _side + p.x;
    data[i] = (p.r / peak - 0.485) / 0.229;
    data[i + plane] = (p.g / peak - 0.456) / 0.224;
    data[i + 2 * plane] = (p.b / peak - 0.406) / 0.225;
  }
  final scores = _predict(model, data);
  final low = scores.expand((row) => row).reduce(math.min);
  final high = scores.expand((row) => row).reduce(math.max);
  final mask = img.Image(width: _side, height: _side, numChannels: 1);
  for (final p in mask) {
    p.r = high > low
        ? (255 * (scores[p.y][p.x] - low) / (high - low)).round()
        : 0;
  }
  final alpha = img.copyResize(
    mask,
    width: original.width,
    height: original.height,
    interpolation: img.Interpolation.linear,
  );
  for (final p in original) {
    p.a = (p.a * alpha.getPixel(p.x, p.y).r / 255).round();
  }
  return img.encodePng(original);
}

List<List<double>> _predict(Uint8List model, Float32List data) {
  try {
    OrtEnv.instance.init();
  } catch (error) {
    throw CutoutDependencyException(CutoutDependency.runtime, error);
  }
  OrtSessionOptions? options;
  OrtSession? session;
  OrtRunOptions? run;
  OrtValueTensor? input;
  OrtValue? output;
  try {
    options = OrtSessionOptions();
    options.setIntraOpNumThreads(2);
    try {
      session = OrtSession.fromBuffer(model, options);
    } catch (error) {
      throw CutoutDependencyException(CutoutDependency.model, error);
    }
    input = OrtValueTensor.createTensorWithDataList(data, [1, 3, _side, _side]);
    run = OrtRunOptions();
    output = session
        .run(
          run,
          {session.inputNames.single: input},
          [session.outputNames.first],
        )
        .single!;
    return (output.value as List<List<List<List<double>>>>).single.single;
  } finally {
    output?.release();
    run?.release();
    input?.release();
    session?.release();
    options?.release();
    OrtEnv.instance.release();
  }
}
