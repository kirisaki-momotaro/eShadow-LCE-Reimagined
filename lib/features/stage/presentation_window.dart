import 'package:flutter/services.dart';

const _channel = MethodChannel('eshadow/presentation');

Future<void> setPresentationFullscreen(bool enabled) =>
    _channel.invokeMethod<void>('setFullscreen', enabled);
