import 'dart:typed_data';

const int _marker = 0xFF;
const int _startOfImage = 0xD8;
const int _startOfScan = 0xDA;
const int _exif = 0xE1;
const int _comment = 0xFE;
const int _orientationTag = 0x0112;

String? photoContentType(Uint8List bytes) {
  bool startsWith(List<int> signature) =>
      bytes.length > signature.length &&
      Iterable<int>.generate(signature.length).every((i) => bytes[i] == signature[i]);
  if (startsWith(const [_marker, _startOfImage, _marker])) {
    return 'image/jpeg';
  }

  return startsWith(const [0x89, 0x50, 0x4E, 0x47]) ? 'image/png' : null;
}

/// Removes what the camera has written about the photo, above all where it was taken. Only the
/// orientation is kept, as the photo would lie on its side without it.
Uint8List withoutMetadata(Uint8List bytes) {
  if (photoContentType(bytes) != 'image/jpeg') {
    return bytes;
  }

  final result = BytesBuilder()..add(const [_marker, _startOfImage]);
  var orientation = 1;
  final kept = BytesBuilder();
  var position = 2;
  while (position + 4 <= bytes.length && bytes[position] == _marker) {
    final type = bytes[position + 1];
    if (type == _startOfScan) {
      break;
    }

    final end = position + 2 + (bytes[position + 2] << 8 | bytes[position + 3]);
    if (end > bytes.length) {
      break;
    }

    final segment = Uint8List.sublistView(bytes, position, end);
    if (type == _exif) {
      orientation = _orientationOf(segment) ?? orientation;
    } else if (type != _comment && type != 0xED) {
      kept.add(segment);
    }
    position = end;
  }
  if (orientation != 1) {
    result.add(_orientationSegment(orientation));
  }

  return (result
        ..add(kept.takeBytes())
        ..add(Uint8List.sublistView(bytes, position)))
      .takeBytes();
}

int? _orientationOf(Uint8List segment) {
  const tiffStart = 10;
  const entrySize = 12;
  if (segment.length < tiffStart + 8 || String.fromCharCodes(segment, 4, 8) != 'Exif') {
    return null;
  }

  final data = ByteData.sublistView(segment, tiffStart);
  final endian = data.getUint8(0) == 0x49 ? Endian.little : Endian.big;
  final directory = data.getUint32(4, endian);
  if (directory + 2 > data.lengthInBytes) {
    return null;
  }

  final count = data.getUint16(directory, endian);
  for (var i = 0; i < count; i++) {
    final entry = directory + 2 + i * entrySize;
    if (entry + entrySize > data.lengthInBytes) {
      return null;
    }
    if (data.getUint16(entry, endian) == _orientationTag) {
      final orientation = data.getUint16(entry + 8, endian);
      return orientation >= 1 && orientation <= 8 ? orientation : null;
    }
  }

  return null;
}

List<int> _orientationSegment(int orientation) => [
      _marker, _exif, 0x00, 0x22, // 34 bytes
      ...'Exif'.codeUnits, 0, 0, //
      0x4D, 0x4D, 0x00, 0x2A, 0, 0, 0, 8, // big endian, directory at 8
      0, 1, // one entry
      0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, orientation, 0, 0, //
      0, 0, 0, 0, // no other directory
    ];
