import 'package:app/src/features/medicines/data/services/image_picker_photo_picker.dart';
import 'package:app/src/features/medicines/data/services/upload_jpeg_encoder.dart';
import 'package:app/src/features/medicines/domain/services/photo_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  final raw = Uint8List.fromList([1, 2, 3]);
  final jpeg = Uint8List.fromList([0xFF, 0xD8, 9]);

  test('passes the source and answers the re-encoded JPEG', () async {
    final sources = <PhotoSource>[];
    final inputs = <Uint8List>[];
    final picker = ImagePickerPhotoPicker(
      pick: (source) async {
        sources.add(source);
        return raw;
      },
      encode: (input) async {
        inputs.add(input);
        return jpeg;
      },
    );

    expect(await picker.pick(PhotoSource.gallery), PhotoPicked(jpeg));
    expect(sources, [PhotoSource.gallery]);
    expect(inputs.single, same(raw));
  });

  test('a real PNG goes through encodeUploadJpeg by default rules', () async {
    final png = img.encodePng(img.Image(width: 2000, height: 1000));
    final picker = ImagePickerPhotoPicker(
      pick: (_) async => png,
      encode: (input) async => encodeUploadJpeg(input),
    );

    final result = await picker.pick(PhotoSource.camera);

    final bytes = (result as PhotoPicked).jpeg;
    expect(bytes.sublist(0, 2), [0xFF, 0xD8]);
    expect(img.decodeJpg(bytes)!.width, 1600);
  });

  test('cancel → cancelled; camera_access_denied → denied; other errors → cancelled', () async {
    Future<PhotoPickResult> pickWith(
      Future<Uint8List?> Function(PhotoSource) pick,
    ) => ImagePickerPhotoPicker(
      pick: pick,
      encode: (_) async => jpeg,
    ).pick(PhotoSource.camera);

    expect(await pickWith((_) async => null), const PhotoPickCancelled());
    expect(
      await pickWith(
        (_) async => throw PlatformException(code: 'camera_access_denied'),
      ),
      const PhotoCameraDenied(),
    );
    expect(
      await pickWith(
        (_) async => throw PlatformException(code: 'invalid_image'),
      ),
      const PhotoPickCancelled(),
    );
  });

  test('undecodable bytes → unreadable', () async {
    final picker = ImagePickerPhotoPicker(
      pick: (_) async => raw,
      encode: (_) async => throw const PhotoUnreadableException(),
    );
    expect(await picker.pick(PhotoSource.gallery), const PhotoUnreadable());
  });
}
