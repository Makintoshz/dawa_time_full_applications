import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/utils/logger.dart';
import '../../domain/services/photo_picker.dart';
import 'upload_jpeg_encoder.dart';

typedef PickPhotoBytes = Future<Uint8List?> Function(PhotoSource source);

typedef EncodeUploadJpeg = Future<Uint8List> Function(Uint8List input);

final class ImagePickerPhotoPicker implements PhotoPicker {
  ImagePickerPhotoPicker({PickPhotoBytes? pick, EncodeUploadJpeg? encode})
    : _pick = pick ?? _pickWithImagePicker,
      _encode = encode ?? _encodeInBackground;

  static const String cameraAccessDenied = 'camera_access_denied';

  final PickPhotoBytes _pick;
  final EncodeUploadJpeg _encode;

  @override
  Future<PhotoPickResult> pick(PhotoSource source) async {
    final Uint8List? bytes;
    try {
      bytes = await _pick(source);
    } on PlatformException catch (e) {
      if (e.code == cameraAccessDenied) return const PhotoCameraDenied();
      AppLogger.warning('photo pick failed: ${e.code}', e);
      return const PhotoPickCancelled();
    }
    if (bytes == null) return const PhotoPickCancelled();
    try {
      return PhotoPicked(await _encode(bytes));
    } on PhotoUnreadableException {
      return const PhotoUnreadable();
    } catch (e) {
      AppLogger.warning('photo encode failed', e);
      return const PhotoUnreadable();
    }
  }

  static Future<Uint8List?> _pickWithImagePicker(PhotoSource source) async {
    final file = await ImagePicker().pickImage(
      source: source == PhotoSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      maxWidth: maxUploadPhotoSide.toDouble(),
      maxHeight: maxUploadPhotoSide.toDouble(),
      imageQuality: 90,
      requestFullMetadata: false,
    );
    return file?.readAsBytes();
  }

  static Future<Uint8List> _encodeInBackground(Uint8List input) =>
      compute(encodeUploadJpeg, input);
}
