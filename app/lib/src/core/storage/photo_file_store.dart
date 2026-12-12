import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

typedef PhotoDirectoryResolver = Future<Directory> Function();

abstract interface class PhotoFileStore {
  Future<String?> pathFor(String photoId);

  Future<void> write(String photoId, Uint8List bytes);

  Future<void> deleteAllExcept(Set<String> keep);

  static bool isValidId(String photoId) => _validId.hasMatch(photoId);

  static final RegExp _validId = RegExp(r'^[0-9A-Za-z]{26}$');
}

final class LocalPhotoFileStore implements PhotoFileStore {
  LocalPhotoFileStore({required this._baseDirectory});

  static const String folder = 'photos';
  static const String extension = '.jpg';
  static const String _tmpExtension = '.tmp';

  final PhotoDirectoryResolver _baseDirectory;

  Future<Directory> _dir() async =>
      Directory(p.join((await _baseDirectory()).path, folder));

  File _file(Directory dir, String photoId) =>
      File(p.join(dir.path, '$photoId$extension'));

  @override
  Future<String?> pathFor(String photoId) async {
    if (!PhotoFileStore.isValidId(photoId)) return null;
    final file = _file(await _dir(), photoId);
    return await file.exists() ? file.path : null;
  }

  @override
  Future<void> write(String photoId, Uint8List bytes) async {
    if (!PhotoFileStore.isValidId(photoId)) {
      throw ArgumentError.value(photoId.length, 'photoId', 'invalid id');
    }
    final dir = await _dir();
    await dir.create(recursive: true);
    final target = _file(dir, photoId);
    final tmp = File('${target.path}$_tmpExtension');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(target.path);
  }

  @override
  Future<void> deleteAllExcept(Set<String> keep) async {
    final dir = await _dir();
    if (!await dir.exists()) return;
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      final id = name.endsWith(extension)
          ? name.substring(0, name.length - extension.length)
          : null;
      if (id != null && keep.contains(id)) continue;
      await entity.delete();
    }
  }
}
