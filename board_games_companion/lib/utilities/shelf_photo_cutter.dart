import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart';

const int _longSideParts = 3;
const int _shortSideParts = 2;
const int _smallestSideToCut = 1600;
const int _largestPicture = 1600;
const int _quality = 80;

/// Parts overlap, so that every box is complete on at least one of them.
const double _overlap = 0.15;

/// The whole photo followed by enlarged parts of it.
///
/// Small print is lost when a large photo is sent in one piece. Nothing that the camera has
/// written about the photo is kept. Returns nothing when it isn't a photo.
List<Uint8List> cutShelfPhoto(Uint8List bytes) {
  final decoded = _decode(bytes);
  if (decoded == null) {
    return const [];
  }

  final photo = bakeOrientation(decoded);
  final longestSide = max(photo.width, photo.height);
  final overview = _shrink(photo);
  if (longestSide < _smallestSideToCut) {
    return [_encode(overview)];
  }

  final isWide = photo.width >= photo.height;
  final columns = isWide ? _longSideParts : _shortSideParts;
  final rows = isWide ? _shortSideParts : _longSideParts;
  return [
    _encode(overview),
    for (var row = 0; row < rows; row++)
      for (var column = 0; column < columns; column++)
        _encode(_shrink(_part(photo, column, columns, row, rows))),
  ];
}

/// Larger pictures take long to send on a phone, and aren't read any better.
Image _shrink(Image image) => max(image.width, image.height) <= _largestPicture
    ? image
    : image.width >= image.height
        ? copyResize(image, width: _largestPicture, interpolation: Interpolation.average)
        : copyResize(image, height: _largestPicture, interpolation: Interpolation.average);

Image? _decode(Uint8List bytes) {
  try {
    return decodeImage(bytes);
  } on Object {
    // The library fails in many ways on a broken file
    return null;
  }
}

Image _part(Image photo, int column, int columns, int row, int rows) {
  final width = photo.width / columns;
  final height = photo.height / rows;
  final left = max(0, (width * (column - _overlap)).floor());
  final top = max(0, (height * (row - _overlap)).floor());
  final right = min(photo.width, (width * (column + 1 + _overlap)).ceil());
  final bottom = min(photo.height, (height * (row + 1 + _overlap)).ceil());
  return copyCrop(photo, x: left, y: top, width: right - left, height: bottom - top);
}

Uint8List _encode(Image image) {
  // The place where the photo was taken stays on the phone
  image.exif = ExifData();
  return encodeJpg(image, quality: _quality);
}
