import 'dart:typed_data';

import 'package:equatable/equatable.dart';

enum PhotoSource { camera, gallery }

sealed class PhotoPickResult extends Equatable {
  const PhotoPickResult();

  @override
  List<Object?> get props => const [];
}

final class PhotoPicked extends PhotoPickResult {
  const PhotoPicked(this.jpeg);

  final Uint8List jpeg;

  @override
  List<Object?> get props => [jpeg];
}

final class PhotoPickCancelled extends PhotoPickResult {
  const PhotoPickCancelled();
}

final class PhotoCameraDenied extends PhotoPickResult {
  const PhotoCameraDenied();
}

final class PhotoUnreadable extends PhotoPickResult {
  const PhotoUnreadable();
}

abstract interface class PhotoPicker {
  Future<PhotoPickResult> pick(PhotoSource source);
}
