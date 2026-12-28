import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart';

const int _longSideParts = 3;
const int _shortSideParts = 2;
const int _smallestSideToCut = 1600;
const int _largestOverview = 1600;
const int _quality = 82;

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
  final overview = longestSide <= _largestOverview
      ? photo
      : photo.width >= photo.height
          ? copyResize(photo, width: _largestOverview, interpolation: Interpolation.average)
          : copyResize(photo, height: _largestOverview, interpolation: Interpolation.average);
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
        _encode(_part(photo, column, columns, row, rows)),
  ];
}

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
