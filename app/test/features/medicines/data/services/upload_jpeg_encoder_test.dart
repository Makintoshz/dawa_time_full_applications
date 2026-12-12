import 'dart:typed_data';

import 'package:app/src/features/medicines/data/services/upload_jpeg_encoder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

bool _hasExif(Uint8List jpeg) {
  const marker = [0x45, 0x78, 0x69, 0x66, 0, 0];
  for (var i = 0; i + marker.length <= jpeg.length; i++) {
    var match = true;
    for (var j = 0; j < marker.length && match; j++) {
      match = jpeg[i + j] == marker[j];
    }
    if (match) return true;
  }
  return false;
}

void main() {
  test('a 4000×3000 PNG becomes a JPEG with a 1600 px long side', () {
    final png = img.encodePng(img.Image(width: 4000, height: 3000), level: 0);

    final jpeg = encodeUploadJpeg(png);

    expect(jpeg.sublist(0, 2), [0xFF, 0xD8]);
    final decoded = img.decodeJpg(jpeg)!;
    expect((decoded.width, decoded.height), (1600, 1200));
    expect(_hasExif(jpeg), isFalse);
  });

  test('EXIF orientation 6 is baked in upright and every EXIF tag (GPS too) is dropped', () {
    final source = img.Image(width: 400, height: 300);
    img.fill(source, color: img.ColorRgb8(0, 0, 255));
    img.fillRect(
      source,
      x1: 0,
      y1: 0,
      x2: 199,
      y2: 299,
      color: img.ColorRgb8(255, 0, 0),
    );
    source.exif.imageIfd.orientation = 6;
    source.exif.gpsIfd['GPSLatitudeRef'] = img.IfdValueAscii('N');
    final input = img.encodeJpg(source, quality: 95);
    expect(_hasExif(input), isTrue);

    final jpeg = encodeUploadJpeg(input);

    expect(jpeg.sublist(0, 2), [0xFF, 0xD8]);
    expect(_hasExif(jpeg), isFalse);
    final decoded = img.decodeJpg(jpeg)!;
    expect((decoded.width, decoded.height), (300, 400));
    expect(decoded.exif.imageIfd.hasOrientation, isFalse);
    final top = decoded.getPixel(150, 50);
    final bottom = decoded.getPixel(150, 350);
    expect(top.r, greaterThan(200));
    expect(top.b, lessThan(60));
    expect(bottom.b, greaterThan(200));
  });

  test('a small photo keeps its size', () {
    final jpeg = encodeUploadJpeg(
      img.encodePng(img.Image(width: 1600, height: 900)),
    );
    final decoded = img.decodeJpg(jpeg)!;
    expect((decoded.width, decoded.height), (1600, 900));
  });

  test('undecodable bytes throw PhotoUnreadableException', () {
    final heic = Uint8List.fromList([
      0,
      0,
      0,
      0x18,
      ...'ftypheic'.codeUnits,
      0,
      0,
      0,
      0,
      ...'mif1heic'.codeUnits,
    ]);
    expect(
      () => encodeUploadJpeg(heic),
      throwsA(isA<PhotoUnreadableException>()),
    );
    expect(
      () => encodeUploadJpeg(Uint8List(0)),
      throwsA(isA<PhotoUnreadableException>()),
    );
  });
}
