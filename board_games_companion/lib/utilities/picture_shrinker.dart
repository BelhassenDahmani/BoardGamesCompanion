import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

const int _pictureSize = 256;
const int _pictureQuality = 85;
const int _maxDecodedWidth = 1024;

/// Makes a small square JPEG in base64 for the server, without where and when it was taken.
/// Null when it isn't a picture.
Future<String?> shrinkPicture(Uint8List bytes) async =>
    await compute(shrinkPictureNow, bytes) ?? await _shrinkWithPhone(bytes);

/// The phone reads formats that Dart doesn't know, such as the HEIC of many cameras.
Future<String?> _shrinkWithPhone(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: _maxDecodedWidth,
      allowUpscaling: false,
    );
    final frame = await codec.getNextFrame();
    final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    frame.image.dispose();
    codec.dispose();
    return png == null ? null : await compute(shrinkPictureNow, png.buffer.asUint8List());
  } catch (_) {
    return null;
  }
}

@visibleForTesting
String? shrinkPictureNow(Uint8List bytes) {
  try {
    final picture = img.decodeImage(bytes);
    if (picture == null) {
      return null;
    }

    final square = img.copyResizeCropSquare(
      img.bakeOrientation(picture),
      size: _pictureSize,
      interpolation: img.Interpolation.average,
    );
    // Transparent logos would turn black
    final background = img.Image(width: _pictureSize, height: _pictureSize)
      ..clear(img.ColorRgb8(255, 255, 255));
    final flat = img.compositeImage(background, square)..exif = img.ExifData();
    return base64Encode(img.encodeJpg(flat, quality: _pictureQuality));
  } catch (_) {
    // Broken files fail in many ways
    return null;
  }
}
