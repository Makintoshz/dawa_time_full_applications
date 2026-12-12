import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

const int maxUploadPhotoSide = 1600;

class PhotoUnreadableException implements Exception {
  const PhotoUnreadableException();
}

Uint8List encodeUploadJpeg(Uint8List input) {
  img.Image? decoded;
  try {
    decoded = img.decodeImage(input);
  } catch (_) {
    decoded = null;
  }
  if (decoded == null) throw const PhotoUnreadableException();

  var image = img.bakeOrientation(decoded);
  final longSide = math.max(image.width, image.height);
  if (longSide > maxUploadPhotoSide) {
    image = image.width >= image.height
        ? img.copyResize(
            image,
            width: maxUploadPhotoSide,
            interpolation: img.Interpolation.average,
          )
        : img.copyResize(
            image,
            height: maxUploadPhotoSide,
            interpolation: img.Interpolation.average,
          );
  }
  image.exif = img.ExifData();
  return img.encodeJpg(image, quality: 85);
}
